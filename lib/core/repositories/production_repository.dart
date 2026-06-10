import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../database/database_helper.dart';
import '../models/production_model.dart';
import '../models/inventory_movement_model.dart';
import '../constants/app_constants.dart';

class ProductionRepository {
  final DatabaseHelper _db = DatabaseHelper();
  final _uuid = const Uuid();

  String _pad2(int n) => n.toString().padLeft(2, '0');

  Future<String> _nextReadableBatchNumber(DateTime now) async {
    final start = DateTime(now.year, now.month, now.day).toIso8601String();
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999, 999).toIso8601String();
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM production_batches WHERE created_at >= ? AND created_at <= ?',
      [start, end],
    );
    final count = (rows.first['c'] as num?)?.toInt() ?? 0;
    final seq = (count + 1).toString().padLeft(3, '0');
    return 'BATCH-${now.year}-${_pad2(now.month)}-${_pad2(now.day)}-$seq';
  }

  Future<ProductionBatchModel> recordBatch({
    required double rawMaterialUsedKg,
    required String recordedBy,
    String? notes,
    required List<ProductionBatchItemModel> items,
  }) async {
    final batchId = _uuid.v4();
    final now = DateTime.now();
    final batchNumber = await _nextReadableBatchNumber(now);

    double totalFlour = 0;
    double totalBran = 0;

    final batch = ProductionBatchModel(
      id: batchId,
      batchNumber: batchNumber,
      rawMaterialUsedKg: rawMaterialUsedKg,
      notes: notes,
      recordedBy: recordedBy,
      createdAt: now,
    );

    await _db.transaction((txn) async {
      await txn.insert('production_batches', batch.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

      for (final item in items) {
        await txn.insert('production_batch_items', {
          'id': _uuid.v4(),
          'batch_id': batchId,
          'product_variant_id': item.productVariantId,
          'quantity': item.quantity,
          'last_updated_at': now.toIso8601String(),
          'is_synced': 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);

        // Stock IN at factory
        await txn.insert('inventory_movements', InventoryMovementModel(
          id: _uuid.v4(),
          productVariantId: item.productVariantId,
          locationType: AppConstants.locationFactory,
          locationId: null,
          movementType: AppConstants.movementProduction,
          quantity: item.quantity,
          referenceId: batchId,
          referenceType: 'production_batch',
          createdBy: recordedBy,
          createdAt: now,
        ).toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

        // Accumulate totals (simplified — caller sets product labels)
        if (item.productVariantId.startsWith('var_flour')) {
          totalFlour += item.quantity;
        } else {
          totalBran += item.quantity;
        }
      }

      // Update batch totals
      await txn.update('production_batches', {
        'total_flour_kg': totalFlour,
        'total_bran_kg': totalBran,
        'last_updated_at': now.toIso8601String(),
      }, where: 'id = ?', whereArgs: [batchId]);
    });

    batch.items = items;
    return batch;
  }

  Future<List<ProductionBatchModel>> getBatches({
    DateTime? from,
    DateTime? to,
    int limit = AppConstants.pageSize,
    int offset = 0,
  }) async {
    final conditions = <String>['1=1'];
    final args = <dynamic>[];
    if (from != null) { conditions.add('created_at >= ?'); args.add(from.toIso8601String()); }
    if (to != null) { conditions.add('created_at <= ?'); args.add(to.toIso8601String()); }
    args.addAll([limit, offset]);

    final rows = await _db.rawQuery(
      'SELECT * FROM production_batches WHERE ${conditions.join(' AND ')} ORDER BY created_at DESC LIMIT ? OFFSET ?',
      args,
    );
    return rows.map(ProductionBatchModel.fromMap).toList();
  }

  Future<List<ProductionBatchItemModel>> getBatchItems(String batchId) async {
    final rows = await _db.rawQuery('''
      SELECT pbi.*, pv.label
      FROM production_batch_items pbi
      JOIN product_variants pv ON pbi.product_variant_id = pv.id
      WHERE pbi.batch_id = ?
    ''', [batchId]);
    return rows.map(ProductionBatchItemModel.fromMap).toList();
  }
}