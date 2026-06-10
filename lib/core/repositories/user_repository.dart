import '../database/database_helper.dart';
import '../models/user_model.dart';

class UserRepository {
  final DatabaseHelper _db = DatabaseHelper();

  Future<List<UserModel>> getAllUsers({bool activeOnly = true}) async {
    final rows = await _db.query(
      'users',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'first_name ASC',
    );
    return rows.map(UserModel.fromMap).toList();
  }

  Future<List<UserModel>> getUsersByOutlet(String outletId) async {
    final rows = await _db.query(
      'users',
      where: 'outlet_id = ? AND is_active = 1',
      whereArgs: [outletId],
    );
    return rows.map(UserModel.fromMap).toList();
  }

  Future<List<UserModel>> getUsersByRoles(List<String> roles, {bool activeOnly = true}) async {
    if (roles.isEmpty) return [];
    final placeholders = List.filled(roles.length, '?').join(', ');
    final where = '${activeOnly ? 'is_active = 1 AND ' : ''}role IN ($placeholders)';
    final rows = await _db.query(
      'users',
      where: where,
      whereArgs: roles,
      orderBy: 'first_name ASC',
    );
    return rows.map(UserModel.fromMap).toList();
  }

  Future<UserModel?> getUserById(String id) async {
    final rows = await _db.query('users', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return UserModel.fromMap(rows.first);
  }

  Future<UserModel?> getUserByPhone(String phone) async {
    final rows = await _db.query('users', where: 'phone = ?', whereArgs: [phone]);
    if (rows.isEmpty) return null;
    return UserModel.fromMap(rows.first);
  }

  Future<UserModel> createUser(UserModel user) async {
    final withId = user.copyWith();
    await _db.insert('users', withId.toMap());
    return withId;
  }

  Future<void> updateUser(UserModel user) async {
    await _db.update('users', user.toMap(), 'id = ?', [user.id]);
  }

  Future<void> assignUserToOutlet({
    required UserModel user,
    required String outletId,
    String? role,
  }) async {
    await updateUser(user.copyWith(outletId: outletId, role: role ?? user.role));
  }

  Future<void> deactivateUser(String id) async {
    await _db.update('users', {
      'is_active': 0,
      'updated_at': DateTime.now().toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    }, 'id = ?', [id]);
  }
}