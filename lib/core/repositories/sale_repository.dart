import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/sale_model.dart';
import '../models/inventory_movement_model.dart';
import '../constants/app_constants.dart';

class SaleRepository {
  final DatabaseHelper _db = DatabaseHelper();
  final _uuid = const Uuid();

  /// Record a sale atomically: insert sale + items + inventory movements.
  Future<SaleModel> recordSale({
    required String locationType,
    String? locationId,
    required String saleType,
    String? customerId,
    required double amountPaid,
    required String servedBy,
    required List<SaleItemModel> items,
  }) async {
    final saleId = _uuid.v4();
    final now = DateTime.now();
    final totalAmount = items.fold(0.0, (sum, i) => sum + i.subtotal);
    final balance = totalAmount - amountPaid;
    final isCredit = saleType == AppConstants.saleCredit;

    final sale = SaleModel(
      id: saleId,
      locationType: locationType,
      locationId: locationId,
      saleType: saleType,
      customerId: customerId,
      totalAmount: totalAmount,
      amountPaid: amountPaid,
      balance: balance,
      isCredit: isCredit,
      servedBy: servedBy,
      createdAt: now,
    );

    await _db.transaction((txn) async {
      // Guard against overselling using live stock in the same transaction.
      for (final item in items) {
        final available = await _availableStockForVariantTxn(
          txn: txn,
          productVariantId: item.productVariantId,
          locationType: locationType,
          locationId: locationId,
        );
        if (item.quantity > available) {
          final label = (item.variantLabel ?? item.productVariantId).trim();
          throw Exception(
            'Quantity above stock for $label. Requested ${item.quantity}, available $available.',
          );
        }
      }

      // Insert sale
      await txn.insert('sales', sale.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

      for (final item in items) {
        final itemWithId = SaleItemModel(
          id: _uuid.v4(),
          saleId: saleId,
          productVariantId: item.productVariantId,
          quantity: item.quantity,
          unitPrice: item.unitPrice,
          subtotal: item.subtotal,
        );
        // Insert sale item
        await txn.insert('sale_items', itemWithId.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

        // Deduct from inventory (negative quantity = out)
        final movement = InventoryMovementModel(
          id: _uuid.v4(),
          productVariantId: item.productVariantId,
          locationType: locationType,
          locationId: locationId,
          movementType: isCredit ? AppConstants.movementCreditSale : AppConstants.movementSale,
          quantity: -item.quantity,
          referenceId: saleId,
          referenceType: 'sale',
          createdBy: servedBy,
          createdAt: now,
        );
        await txn.insert('inventory_movements', movement.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }

      // If credit sale, update credit account
      if (isCredit && customerId != null && balance > 0) {
        await _upsertCreditAccount(txn, customerId, totalAmount, amountPaid, balance, saleId, servedBy, now);
      }
    });

    sale.items = items;
    return sale;
  }

  Future<double> _availableStockForVariantTxn({
    required Transaction txn,
    required String productVariantId,
    required String locationType,
    required String? locationId,
  }) async {
    final rows = await txn.rawQuery(
      '''
      SELECT COALESCE(SUM(quantity), 0) AS stock_qty
      FROM inventory_movements
      WHERE product_variant_id = ?
        AND location_type = ?
        AND (location_id = ? OR (location_id IS NULL AND ? IS NULL))
      ''',
      [productVariantId, locationType, locationId, locationId],
    );
    return (rows.first['stock_qty'] as num?)?.toDouble() ?? 0;
  }

  Future<void> _upsertCreditAccount(
    Transaction txn,
    String customerId,
    double totalAmount,
    double amountPaid,
    double balance,
    String saleId,
    String userId,
    DateTime now,
  ) async {
    final existing = await txn.query('credit_accounts', where: 'customer_id = ?', whereArgs: [customerId]);
    final nowStr = now.toIso8601String();

    if (existing.isEmpty) {
      await txn.insert('credit_accounts', {
        'id': _uuid.v4(),
        'customer_id': customerId,
        'total_credit': totalAmount,
        'total_paid': amountPaid,
        'balance': balance,
        'last_payment_at': amountPaid > 0 ? nowStr : null,
        'created_at': nowStr,
        'updated_at': nowStr,
        'last_updated_at': nowStr,
        'is_synced': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      final acc = existing.first;
      final newTotalCredit = (acc['total_credit'] as num) + totalAmount;
      final newTotalPaid = (acc['total_paid'] as num) + amountPaid;
      await txn.update('credit_accounts', {
        'total_credit': newTotalCredit,
        'total_paid': newTotalPaid,
        'balance': newTotalCredit - newTotalPaid,
        'last_payment_at': amountPaid > 0 ? nowStr : acc['last_payment_at'],
        'updated_at': nowStr,
        'last_updated_at': nowStr,
        'is_synced': 0,
      }, where: 'customer_id = ?', whereArgs: [customerId]);
    }
  }

  Future<List<SaleModel>> getSales({
    String? locationType,
    String? locationId,
    DateTime? from,
    DateTime? to,
    int limit = AppConstants.pageSize,
    int offset = 0,
  }) async {
    debugPrint(
      'SaleRepository.getSales locationType=$locationType locationId=$locationId '
      'from=${from?.toIso8601String()} to=${to?.toIso8601String()} limit=$limit offset=$offset',
    );

    final conditions = <String>[];
    final args = <dynamic>[];

    if (locationType != null) {
      conditions.add('location_type = ?');
      args.add(locationType);
    }
    if (locationId != null) {
      conditions.add('location_id = ?');
      args.add(locationId);
    }
    if (from != null) {
      conditions.add('created_at >= ?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      conditions.add('created_at <= ?');
      args.add(to.toIso8601String());
    }

    final rows = await _db.query(
      'sales',
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );
    debugPrint('SaleRepository.getSales -> ${rows.length} rows');
    return rows.map(SaleModel.fromMap).toList();
  }

  Future<List<SaleItemModel>> getSaleItems(String saleId) async {
    final rows = await _db.rawQuery('''
      SELECT si.*, pv.label
      FROM sale_items si
      JOIN product_variants pv ON si.product_variant_id = pv.id
      WHERE si.sale_id = ?
    ''', [saleId]);
    return rows.map(SaleItemModel.fromMap).toList();
  }

  Future<double> getTotalSalesAmount({
    String? locationType,
    String? locationId,
    DateTime? from,
    DateTime? to,
  }) async {
    final conditions = <String>['1=1'];
    final args = <dynamic>[];
    if (locationType != null) { conditions.add('location_type = ?'); args.add(locationType); }
    if (locationId != null) { conditions.add('location_id = ?'); args.add(locationId); }
    if (from != null) { conditions.add('created_at >= ?'); args.add(from.toIso8601String()); }
    if (to != null) { conditions.add('created_at <= ?'); args.add(to.toIso8601String()); }

    final result = await _db.rawQuery(
      'SELECT COALESCE(SUM(total_amount),0) as total FROM sales WHERE ${conditions.join(' AND ')}',
      args,
    );
    return (result.first['total'] as num).toDouble();
  }
}