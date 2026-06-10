import 'package:uuid/uuid.dart';
import '../database/database_helper.dart';
import '../models/outlet_model.dart';

class OutletRepository {
  final DatabaseHelper _db = DatabaseHelper();
  final _uuid = const Uuid();

  Future<List<OutletModel>> getAllOutlets({bool activeOnly = true}) async {
    final rows = await _db.query(
      'outlets',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'name ASC',
    );
    return rows.map(OutletModel.fromMap).toList();
  }

  Future<OutletModel?> getOutletById(String id) async {
    final rows = await _db.query('outlets', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return OutletModel.fromMap(rows.first);
  }

  Future<OutletModel> createOutlet({required String name, required String location}) async {
    final outlet = OutletModel(
      id: _uuid.v4(),
      name: name,
      location: location,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await _db.insert('outlets', outlet.toMap());
    return outlet;
  }

  Future<void> updateOutlet(OutletModel outlet) async {
    await _db.update('outlets', outlet.toMap(), 'id = ?', [outlet.id]);
  }
}