import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/database/database_helper.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});
  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  final _db = DatabaseHelper();
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final logs = await _db.rawQuery('''
      SELECT al.*, u.first_name || ' ' || u.last_name as user_name
      FROM audit_logs al
      LEFT JOIN users u ON al.user_id = u.id
      ORDER BY al.created_at DESC
      LIMIT 200
    ''');
    if (mounted) setState(() { _logs = logs; _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Audit Logs',
      showBack: true,
      onRefresh: _load,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _logs.isEmpty
              ? const Center(child: Text('No audit logs yet.', style: TextStyle(color: AppColors.grey500)))
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _logs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final log = _logs[i];
                    return ListTile(
                      dense: true,
                      leading: const CircleAvatar(
                        radius: 18,
                        backgroundColor: AppColors.primarySurface,
                        child: Icon(Icons.security, color: AppColors.primary, size: 16),
                      ),
                      title: Text(log['description'] ?? '', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                      subtitle: Text(
                        '${log['user_name'] ?? 'Unknown'} • ${log['module']} • ${DateFormat('dd MMM HH:mm').format(DateTime.parse(log['created_at']))}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    );
                  },
                ),
    );
  }
}