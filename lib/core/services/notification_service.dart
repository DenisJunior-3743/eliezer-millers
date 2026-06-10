import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:uuid/uuid.dart';
import '../database/database_helper.dart';
import '../constants/app_constants.dart';
import '../services/firestore_service.dart';
import '../models/user_model.dart';

/// Reusable channel definition — must match the id used in [_showLocalNotification].
const _kAndroidChannel = AndroidNotificationChannel(
  'eliezer_channel',
  'Eliezer Alerts',
  description: 'Operational alerts for Eliezer Maize Millers',
  importance: Importance.high,
  playSound: true,
  enableVibration: true,
);

class NotificationService {
  NotificationService._internal();
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotif = FlutterLocalNotificationsPlugin();
  final DatabaseHelper _db = DatabaseHelper();
  final FirestoreService _firestoreService = FirestoreService();
  final _uuid = const Uuid();
  final StreamController<void> _changes = StreamController<void>.broadcast();

  bool _handlersRegistered = false;
  String? _initializedUserKey;
  // Cached topics so token-refresh can resubscribe identically.
  final Set<String> _subscribedTopics = {};
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _firestoreNotificationsSub;

  Future<void> initialize(UserModel user) async {
    final userKey = '${user.id}:${user.role}:${user.outletId ?? ''}';
    if (_initializedUserKey == userKey) return;

    // Request permission (alert + badge + sound)
    await _fcm.requestPermission(alert: true, badge: true, sound: true);

    // Init local notifications plugin
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _localNotif.initialize(
      const InitializationSettings(android: android, iOS: ios),
    );

    // Ensure the Android notification channel exists before any show() call.
    // On Android < 8 this is a no-op.
    await _localNotif
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_kAndroidChannel);

    // Build the set of topics this user should be on.
    final topics = <String>{user.role};
    if (user.isManagerOrAdmin) topics.add(AppConstants.topicAdmin);
    if (user.outletId != null) topics.add('${AppConstants.fcmTopicPrefix}${user.outletId}');

    // Subscribe to all topics.
    for (final topic in topics) {
      await _fcm.subscribeToTopic(topic);
      debugPrint('[FCM] subscribed to topic: $topic');
    }
    _subscribedTopics
      ..clear()
      ..addAll(topics);

    await _startFirestoreNotificationListener(topics.toList());

    if (!_handlersRegistered) {
      // Foreground messages
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      // User taps a notification received while app was background/terminated
      FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);
      _handlersRegistered = true;
    }

    // When Android rotates the FCM registration token, topic subscriptions
    // are wiped server-side — we must resubscribe immediately.
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = _fcm.onTokenRefresh.listen((newToken) async {
      debugPrint('[FCM] token rotated — resubscribing ${_subscribedTopics.length} topics');
      for (final topic in _subscribedTopics) {
        await _fcm.subscribeToTopic(topic);
      }
    });

    // Handle app launched from a terminated state by tapping a notification.
    final initialMessage = await _fcm.getInitialMessage();
    if (initialMessage != null) {
      await _saveNotification(initialMessage);
    }

    _initializedUserKey = userKey;
    _emitChanged();
  }

  /// Call on logout — unsubscribe all topics so this device stops receiving
  /// notifications for the signed-out user.
  Future<void> dispose() async {
    for (final topic in _subscribedTopics) {
      await _fcm.unsubscribeFromTopic(topic);
      debugPrint('[FCM] unsubscribed from topic: $topic');
    }
    _subscribedTopics.clear();
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    await _firestoreNotificationsSub?.cancel();
    _firestoreNotificationsSub = null;
    _initializedUserKey = null;
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final inserted = await _saveNotification(message);
    if (inserted) {
      await _showLocalNotification(message);
    }
  }

  Future<void> _handleMessageOpenedApp(RemoteMessage message) async {
    await _saveNotification(message);
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    await _showLocalNotificationContent(
      title: message.notification?.title ?? 'Eliezer Millers',
      body: message.notification?.body ?? '',
      notificationId: message.hashCode,
    );
  }

  Future<bool> _saveNotification(RemoteMessage message) async {
    final eventKey = (message.data['event_key'] ?? message.messageId ?? '').toString().trim();

    return _saveNotificationRecord(
      title: message.notification?.title ?? '',
      body: message.notification?.body ?? '',
      type: message.data['type']?.toString(),
      referenceId: message.data['reference_id']?.toString(),
      eventKey: eventKey.isEmpty ? _uuid.v4() : eventKey,
      payload: message.data,
      createdAt: DateTime.now().toIso8601String(),
    );
  }

  Future<void> _startFirestoreNotificationListener(List<String> topics) async {
    await _firestoreNotificationsSub?.cancel();
    if (topics.isEmpty) {
      _firestoreNotificationsSub = null;
      return;
    }

    var primed = false;
    _firestoreNotificationsSub = _firestoreService.watchNotificationsForTopics(topics).listen((snapshot) async {
      final shouldAlert = primed;
      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final data = change.doc.data();
        if (data == null) continue;
        final inserted = await _saveCloudNotification(data);
        if (shouldAlert && inserted) {
          final title = data['title']?.toString().trim().isNotEmpty == true
              ? data['title'].toString()
              : 'Eliezer Millers';
          final body = data['body']?.toString() ?? '';
          await _showLocalNotificationContent(
            title: title,
            body: body,
            notificationId: (data['event_key'] ?? data['id'] ?? '').toString().hashCode,
          );
        }
      }
      primed = true;
    }, onError: (Object error, StackTrace stackTrace) async {
      if (error is FirebaseException && error.code == 'permission-denied') {
        debugPrint('Firestore notifications disabled by permission rules; continuing without live cloud notifications.');
        await _firestoreNotificationsSub?.cancel();
        _firestoreNotificationsSub = null;
        return;
      }
      debugPrint('Firestore notifications listener error: $error');
    });
  }

  Future<bool> _saveCloudNotification(Map<String, dynamic> data) async {
    final title = data['title']?.toString() ?? '';
    final body = data['body']?.toString() ?? '';
    final type = data['type']?.toString();
    final referenceId = data['reference_id']?.toString();
    final eventKey = (data['event_key'] ?? data['id'] ?? '').toString().trim();
    final createdAt = data['created_at']?.toString() ?? DateTime.now().toIso8601String();
    final payload = Map<String, dynamic>.from(data['payload'] as Map? ?? <String, dynamic>{});

    return _saveNotificationRecord(
      title: title,
      body: body,
      type: type,
      referenceId: referenceId,
      eventKey: eventKey.isEmpty ? _uuid.v4() : eventKey,
      payload: payload,
      createdAt: createdAt,
    );
  }

  Future<bool> _saveNotificationRecord({
    required String title,
    required String body,
    required String eventKey,
    required String createdAt,
    String? type,
    String? referenceId,
    Map<String, dynamic>? payload,
  }) async {
    if (eventKey.isNotEmpty) {
      final existing = await _db.query(
        'notifications_store',
        where: 'event_key = ?',
        whereArgs: [eventKey],
        limit: 1,
      );
      if (existing.isNotEmpty) return false;
    }

    await _db.insert('notifications_store', {
      'id': _uuid.v4(),
      'title': title,
      'body': body,
      'type': type,
      'reference_id': referenceId,
      'event_key': eventKey,
      'payload_json': jsonEncode(payload ?? <String, dynamic>{}),
      'is_read': 0,
      'created_at': createdAt,
    });
    _emitChanged();
    return true;
  }

  Future<void> _showLocalNotificationContent({
    required String title,
    required String body,
    required int notificationId,
  }) async {
    const android = AndroidNotificationDetails(
      'eliezer_channel',
      'Eliezer Alerts',
      channelDescription: 'Operational alerts for Eliezer Maize Millers',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );
    await _localNotif.show(
      notificationId,
      title,
      body,
      const NotificationDetails(android: android),
    );
  }

  Future<void> sendSupplyAlert({
    required String outletId,
    required String supplyId,
    required String outletName,
  }) async {
    // In production, call your backend/Cloud Function to send FCM.
    // Here we just log — implement server-side Cloud Function for real dispatch.
  }

  Future<int> getUnreadCount() async {
    final result = await _db.rawQuery(
      'SELECT COUNT(*) as count FROM notifications_store WHERE is_read = 0',
    );
    return result.first['count'] as int;
  }

  Stream<int> watchUnreadCount() async* {
    yield await getUnreadCount();
    await for (final _ in _changes.stream) {
      yield await getUnreadCount();
    }
  }

  Future<void> markRead(String notificationId) async {
    await _db.update(
      'notifications_store',
      {'is_read': 1},
      'id = ?',
      [notificationId],
    );
    _emitChanged();
  }

  Future<void> markAllRead() async {
    await _db.update('notifications_store', {'is_read': 1}, '1 = 1', []);
    _emitChanged();
  }

  void _emitChanged() {
    if (!_changes.isClosed) {
      _changes.add(null);
    }
  }
}