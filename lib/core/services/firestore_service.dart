import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/app_constants.dart';

/// Direct Firestore queries — used for cross-device reports and manager views.
/// SQLite is always the primary source; Firestore is used for multi-device aggregation.
class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ── Sales ──────────────────────────────────────────────────────────────────

  /// Get total sales amount from Firestore for a date range (for manager reports).
  Future<double> getTotalSalesFromCloud({
    DateTime? from,
    DateTime? to,
    String? locationType,
    String? locationId,
  }) async {
    Query query = _db.collection(AppConstants.salesCollection);

    if (from != null) query = query.where('created_at', isGreaterThanOrEqualTo: from.toIso8601String());
    if (to != null) query = query.where('created_at', isLessThanOrEqualTo: to.toIso8601String());
    if (locationType != null && locationType.isNotEmpty) {
      query = query.where('location_type', isEqualTo: locationType);
    }
    if (locationId != null && locationId.isNotEmpty) {
      query = query.where('location_id', isEqualTo: locationId);
    }

    final snap = await query.get();
    double total = 0;
    for (final doc in snap.docs) {
      final data = doc.data() as Map<String, dynamic>;
      total += (data['total_amount'] as num?)?.toDouble() ?? 0;
    }
    return total;
  }

  // ── Stock ──────────────────────────────────────────────────────────────────

  /// Calculate stock from Firestore movements — useful for cross-device sync check.
  Future<Map<String, double>> getStockFromCloud({
    required String locationType,
    String? locationId,
  }) async {
    Query query = _db
        .collection(AppConstants.movementsCollection)
        .where('location_type', isEqualTo: locationType);

    if (locationId != null) {
      query = query.where('location_id', isEqualTo: locationId);
    }

    final snap = await query.get();
    final Map<String, double> stock = {};

    for (final doc in snap.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final variantId = data['product_variant_id']?.toString();
      if (variantId == null || variantId.isEmpty) continue;
      final qty = (data['quantity'] as num?)?.toDouble() ?? 0;
      stock[variantId] = (stock[variantId] ?? 0) + qty;
    }

    return stock;
  }

  // ── Supplies ───────────────────────────────────────────────────────────────

  /// Listen to pending supplies for an outlet in real-time.
  Stream<QuerySnapshot> watchPendingSupplies(String outletId) {
    return _db
        .collection(AppConstants.suppliesCollection)
        .where('outlet_id', isEqualTo: outletId)
        .where('status', isEqualTo: AppConstants.supplyDispatched)
        .orderBy('created_at', descending: true)
        .snapshots();
  }

  // ── Users ──────────────────────────────────────────────────────────────────

  /// Get all users from Firestore (for multi-device manager view).
  Future<List<Map<String, dynamic>>> getUsersFromCloud() async {
    final snap = await _db
        .collection(AppConstants.usersCollection)
        .where('is_active', isEqualTo: true)
        .orderBy('first_name')
        .get();
    return snap.docs.map((d) => d.data()).toList();
  }

  // ── Outlets ────────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getOutletsFromCloud() async {
    final snap = await _db
        .collection(AppConstants.outletsCollection)
        .where('is_active', isEqualTo: true)
        .orderBy('name')
        .get();
    return snap.docs.map((d) => d.data()).toList();
  }

  // ── Credit ─────────────────────────────────────────────────────────────────

  /// Get all outstanding credit accounts across all outlets.
  Future<List<Map<String, dynamic>>> getOutstandingCredits() async {
    final snap = await _db
        .collection('credit_accounts')
        .where('balance', isGreaterThan: 0)
        .orderBy('balance', descending: true)
        .get();
    return snap.docs.map((d) => d.data()).toList();
  }

  // ── Audit Logs ─────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getAuditLogs({
    String? userId,
    String? module,
    int limit = 100,
  }) async {
    Query query = _db.collection('audit_logs').orderBy('created_at', descending: true).limit(limit);
    if (userId != null && userId.isNotEmpty) query = query.where('user_id', isEqualTo: userId);
    if (module != null && module.isNotEmpty) query = query.where('module', isEqualTo: module);
    final snap = await query.get();
    return snap.docs.map((d) => d.data() as Map<String, dynamic>).toList();
  }

  // ── Raw Material ───────────────────────────────────────────────────────────

  Future<double> getTotalRawMaterialFromCloud({DateTime? from, DateTime? to}) async {
    Query query = _db.collection('raw_material_stock');
    if (from != null) query = query.where('created_at', isGreaterThanOrEqualTo: from.toIso8601String());
    if (to != null) query = query.where('created_at', isLessThanOrEqualTo: to.toIso8601String());
    final snap = await query.get();
    double total = 0;
    for (final doc in snap.docs) {
      final data = doc.data() as Map<String, dynamic>;
      total += (data['quantity_kg'] as num?)?.toDouble() ?? 0;
    }
    return total;
  }

  // ── Notifications ──────────────────────────────────────────────────────────

  Stream<QuerySnapshot<Map<String, dynamic>>> watchNotificationsForTopics(List<String> topics) {
    if (topics.isEmpty) {
      return const Stream.empty();
    }

    final collection = _db.collection(AppConstants.notificationsCollection);
    if (topics.length == 1) {
      return collection.where('target_topic', isEqualTo: topics.first).snapshots();
    }

    return collection.where('target_topic', whereIn: topics).snapshots();
  }

  Future<void> saveNotificationToCloud({
    required String id,
    required String title,
    required String body,
    required String type,
    String? referenceId,
    required String targetTopic,
    String? eventKey,
    Map<String, dynamic>? payload,
    String? createdBy,
    String? createdAt,
  }) async {
    await _db.collection(AppConstants.notificationsCollection).doc(id).set({
      'id': id,
      'title': title,
      'body': body,
      'type': type,
      'reference_id': referenceId,
      'target_topic': targetTopic,
      'event_key': eventKey ?? id,
      'payload': payload ?? <String, dynamic>{},
      'created_by': createdBy,
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
    });
  }
}