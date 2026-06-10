import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/database/database_helper.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _db = DatabaseHelper();
  final _notificationService = NotificationService();
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final notifs = await _db.query('notifications_store', orderBy: 'created_at DESC', limit: 100);
    if (mounted) setState(() { _notifications = notifs; _loading = false; });
  }

  Future<void> _markAllRead() async {
    await _notificationService.markAllRead();
    await _load();
  }

  Future<void> _openNotification(Map<String, dynamic> n) async {
    final id = (n['id'] ?? '').toString();
    final wasUnread = (n['is_read'] as int? ?? 0) == 0;
    if (id.isNotEmpty && wasUnread) {
      await _notificationService.markRead(id);
      n['is_read'] = 1;
      if (mounted) setState(() {});
    }

    if (!mounted) return;

    final route = _routeForNotification(n);
    final openRelated = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text((n['title'] ?? 'Notification').toString()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text((n['body'] ?? '').toString()),
            const SizedBox(height: 12),
            Text(
              DateFormat('dd MMM yyyy, HH:mm').format(DateTime.parse(n['created_at'])),
              style: const TextStyle(fontSize: 11, color: AppColors.grey500),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Close')),
          if (route != null)
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Open Related')),
        ],
      ),
    );

    if (openRelated == true && route != null && mounted) {
      context.push(route);
    }
  }

  String? _routeForNotification(Map<String, dynamic> n) {
    final type = (n['type'] ?? '').toString();
    switch (type) {
      case 'supply_dispatched':
        return '/outlet/confirm-supply';
      case 'admin_supply_dispatched':
      case 'supply_confirmed':
        return '/factory/supply/history';
      case 'admin_production_recorded':
      case 'admin_raw_material_recorded':
      case 'admin_credit_sale_recorded':
        return '/reports';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Notifications',
      showBack: true,
      extraActions: [
        IconButton(
          tooltip: 'Mark all as read',
          onPressed: _notifications.isEmpty ? null : _markAllRead,
          icon: const Icon(Icons.mark_email_read_outlined),
        ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.notifications_off_outlined, size: 80, color: AppColors.grey300),
                      SizedBox(height: 16),
                      Text('No notifications yet', style: TextStyle(color: AppColors.grey500, fontSize: 16)),
                    ],
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _notifications.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final n = _notifications[i];
                    final isRead = (n['is_read'] as int) == 1;
                    return ListTile(
                      onTap: () => _openNotification(n),
                      leading: CircleAvatar(
                        backgroundColor: isRead ? AppColors.grey200 : AppColors.primarySurface,
                        child: Icon(Icons.notifications, color: isRead ? AppColors.grey500 : AppColors.primary, size: 20),
                      ),
                      title: Text(n['title'] ?? '', style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.bold)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(n['body'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                          Text(
                            DateFormat('dd MMM yyyy, HH:mm').format(DateTime.parse(n['created_at'])),
                            style: const TextStyle(fontSize: 10, color: AppColors.grey500),
                          ),
                        ],
                      ),
                      trailing: isRead
                          ? null
                          : const Icon(Icons.circle, color: AppColors.primary, size: 10),
                    );
                  },
                ),
    );
  }
}