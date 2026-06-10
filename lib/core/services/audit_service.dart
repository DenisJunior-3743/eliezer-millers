import 'dart:convert';

import 'package:uuid/uuid.dart';
import '../database/database_helper.dart';

class AuditService {
  final DatabaseHelper _db = DatabaseHelper();
  final _uuid = const Uuid();

  Future<void> log({
    required String userId,
    required String action,
    required String module,
    required String description,
    Map<String, dynamic>? metadata,
  }) async {
    await _db.insert('audit_logs', {
      'id': _uuid.v4(),
      'user_id': userId,
      'action': action,
      'module': module,
      'description': description,
      'metadata': metadata != null ? _encode(metadata) : null,
      'created_at': DateTime.now().toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    });
  }

  String _encode(Map<String, dynamic> data) {
    return jsonEncode(data);
  }
}