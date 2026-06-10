import 'package:uuid/uuid.dart';
import '../database/database_helper.dart';
import '../models/raw_material_model.dart';
import '../constants/app_constants.dart';

class RawMaterialRepository {
  final DatabaseHelper _db = DatabaseHelper();
  final _uuid = const Uuid();

  Future<RawMaterialModel> recordStock({
    String? supplierName,
    String? vehiclePlate,
    required double quantityKg,
    String? notes,
    required String recordedBy,
  }) async {
    final model = RawMaterialModel(
      id: _uuid.v4(),
      supplierName: supplierName,
      vehiclePlate: vehiclePlate,
      quantityKg: quantityKg,
      notes: notes,
      recordedBy: recordedBy,
      createdAt: DateTime.now(),
    );
    await _db.insert('raw_material_stock', model.toMap());
    return model;
  }

  Future<List<RawMaterialModel>> getStock({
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
      'SELECT * FROM raw_material_stock WHERE ${conditions.join(' AND ')} ORDER BY created_at DESC LIMIT ? OFFSET ?',
      args,
    );
    return rows.map(RawMaterialModel.fromMap).toList();
  }

  Future<double> getTotalRawMaterialKg({DateTime? from, DateTime? to}) async {
    final conditions = <String>['1=1'];
    final args = <dynamic>[];
    if (from != null) { conditions.add('created_at >= ?'); args.add(from.toIso8601String()); }
    if (to != null) { conditions.add('created_at <= ?'); args.add(to.toIso8601String()); }
    final result = await _db.rawQuery(
      'SELECT COALESCE(SUM(quantity_kg),0) as total FROM raw_material_stock WHERE ${conditions.join(' AND ')}',
      args,
    );
    return (result.first['total'] as num).toDouble();
  }
}