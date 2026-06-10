import 'package:uuid/uuid.dart';
import '../database/database_helper.dart';
import '../models/inventory_movement_model.dart';
import '../constants/app_constants.dart';

class InventoryRepository {
  final DatabaseHelper _db = DatabaseHelper();
  final _uuid = const Uuid();

  /// Calculate current stock for a variant at a location.
  Future<double> getStock({
    required String productVariantId,
    required String locationType,
    String? locationId,
  }) async {
    final result = await _db.rawQuery('''
      SELECT COALESCE(SUM(quantity), 0.0) as stock
      FROM inventory_movements
      WHERE product_variant_id = ?
        AND location_type = ?
        AND (location_id = ? OR (location_id IS NULL AND ? IS NULL))
    ''', [productVariantId, locationType, locationId, locationId]);

    return (result.first['stock'] as num).toDouble();
  }

  /// Get stock for all variants at a location.
  Future<Map<String, double>> getStockSnapshot({
    required String locationType,
    String? locationId,
  }) async {
    final result = await _db.rawQuery('''
      SELECT product_variant_id, COALESCE(SUM(quantity), 0.0) as stock
      FROM inventory_movements
      WHERE location_type = ?
        AND (location_id = ? OR (location_id IS NULL AND ? IS NULL))
      GROUP BY product_variant_id
    ''', [locationType, locationId, locationId]);

    return {for (final row in result) row['product_variant_id'] as String: (row['stock'] as num).toDouble()};
  }

  /// Record a movement (used internally by other repositories).
  Future<void> recordMovement(InventoryMovementModel movement, {dynamic txn}) async {
    final map = movement.toMap();
    if (txn != null) {
      await txn.insert('inventory_movements', map);
    } else {
      await _db.insert('inventory_movements', map);
    }
  }

  /// Get movement history for a location.
  Future<List<InventoryMovementModel>> getMovements({
    required String locationType,
    String? locationId,
    String? productVariantId,
    String? movementType,
    DateTime? from,
    DateTime? to,
    int limit = AppConstants.pageSize,
    int offset = 0,
  }) async {
    final conditions = <String>['location_type = ?'];
    final args = <dynamic>[locationType];

    if (locationId != null) {
      conditions.add('location_id = ?');
      args.add(locationId);
    }
    if (productVariantId != null) {
      conditions.add('product_variant_id = ?');
      args.add(productVariantId);
    }
    if (movementType != null) {
      conditions.add('movement_type = ?');
      args.add(movementType);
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
      'inventory_movements',
      where: conditions.join(' AND '),
      whereArgs: args,
      orderBy: 'created_at DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(InventoryMovementModel.fromMap).toList();
  }

  String newId() => _uuid.v4();
}