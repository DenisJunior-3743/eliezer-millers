import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../models/supply_model.dart';
import '../models/inventory_movement_model.dart';
import '../constants/app_constants.dart';

class SupplyRepository {
  final DatabaseHelper _db = DatabaseHelper();
  final _uuid = const Uuid();

  /// Create and dispatch a supply atomically.
  Future<SupplyModel> createSupply({
    required String outletId,
    required String dispatchedBy,
    String? notes,
    required List<SupplyItemModel> items,
  }) async {
    final supplyId = _uuid.v4();
    final now = DateTime.now();

    final supply = SupplyModel(
      id: supplyId,
      outletId: outletId,
      dispatchedBy: dispatchedBy,
      status: AppConstants.supplyDispatched,
      dispatchNotes: notes,
      dispatchedAt: now,
      createdAt: now,
    );

    await _db.transaction((txn) async {
      await txn.insert('supplies', supply.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

      for (final item in items) {
        final itemWithId = SupplyItemModel(
          id: _uuid.v4(),
          supplyId: supplyId,
          productVariantId: item.productVariantId,
          quantity: item.quantity,
        );
        // Insert supply item
        await txn.insert('supply_items', itemWithId.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

        // Factory stock OUT
        await txn.insert('inventory_movements', InventoryMovementModel(
          id: _uuid.v4(),
          productVariantId: item.productVariantId,
          locationType: AppConstants.locationFactory,
          locationId: null,
          movementType: AppConstants.movementSupplyOut,
          quantity: -item.quantity,
          referenceId: supplyId,
          referenceType: 'supply',
          createdBy: dispatchedBy,
          createdAt: now,
        ).toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });

    supply.items = items;
    return supply;
  }

  /// Outlet confirms delivery — moves stock IN atomically.
  Future<void> confirmSupply({
    required String supplyId,
    required String confirmedBy,
    String? notes,
  }) async {
    final now = DateTime.now();

    // Load supply + items
    final supplyRows = await _db.query('supplies', where: 'id = ?', whereArgs: [supplyId]);
    if (supplyRows.isEmpty) throw Exception('Supply not found');
    final supply = SupplyModel.fromMap(supplyRows.first);

    final itemRows = await _db.query('supply_items', where: 'supply_id = ?', whereArgs: [supplyId]);
    final items = itemRows.map(SupplyItemModel.fromMap).toList();

    await _db.transaction((txn) async {
      // Update supply status
      await txn.update('supplies', {
        'status': AppConstants.supplyConfirmed,
        'confirmed_by': confirmedBy,
        'confirm_notes': notes,
        'confirmed_at': now.toIso8601String(),
        'last_updated_at': now.toIso8601String(),
        'is_synced': 0,
      }, where: 'id = ?', whereArgs: [supplyId]);

      // Outlet stock IN
      for (final item in items) {
        await txn.insert('inventory_movements', InventoryMovementModel(
          id: _uuid.v4(),
          productVariantId: item.productVariantId,
          locationType: AppConstants.locationOutlet,
          locationId: supply.outletId,
          movementType: AppConstants.movementSupplyIn,
          quantity: item.quantity,
          referenceId: supplyId,
          referenceType: 'supply',
          createdBy: confirmedBy,
          createdAt: now,
        ).toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<List<SupplyModel>> getSupplies({
    String? outletId,
    String? status,
    int limit = AppConstants.pageSize,
    int offset = 0,
  }) async {
    debugPrint(
      'SupplyRepository.getSupplies outletId=$outletId status=$status limit=$limit offset=$offset',
    );

    final rows = await _db.rawQuery('''
      SELECT s.*, o.name as outlet_name
      FROM supplies s
      JOIN outlets o ON s.outlet_id = o.id
      ${outletId != null ? 'WHERE s.outlet_id = ?' : ''}
      ${status != null ? '${outletId != null ? 'AND' : 'WHERE'} s.status = ?' : ''}
      ORDER BY s.created_at DESC
      LIMIT ? OFFSET ?
    ''', [
      if (outletId != null) outletId,
      if (status != null) status,
      limit,
      offset,
    ]);
    debugPrint('SupplyRepository.getSupplies -> ${rows.length} rows');
    return rows.map(SupplyModel.fromMap).toList();
  }

  Future<List<SupplyItemModel>> getSupplyItems(String supplyId) async {
    final rows = await _db.rawQuery('''
      SELECT si.*, pv.label
      FROM supply_items si
      JOIN product_variants pv ON si.product_variant_id = pv.id
      WHERE si.supply_id = ?
    ''', [supplyId]);
    return rows.map(SupplyItemModel.fromMap).toList();
  }
}