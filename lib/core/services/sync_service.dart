import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../database/database_helper.dart';
import '../constants/app_constants.dart';
import 'firestore_service.dart';

/// Pushes unsynced local records to Firestore automatically.
class SyncService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DatabaseHelper _db = DatabaseHelper();
  final FirestoreService _firestoreService = FirestoreService();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  final Map<String, Set<String>> _tableColumnsCache = {};

  static const Map<String, String> _tableCollectionMap = {
    'users': AppConstants.usersCollection,
    'outlets': AppConstants.outletsCollection,
    'product_variants': 'product_variants',
    'inventory_movements': AppConstants.movementsCollection,
    'raw_material_stock': 'raw_material_stock',
    'production_batches': AppConstants.productionCollection,
    'production_batch_items': 'production_batch_items',
    'supplies': AppConstants.suppliesCollection,
    'supply_items': 'supply_items',
    'sales': AppConstants.salesCollection,
    'sale_items': 'sale_items',
    'customers': 'customers',
    'credit_accounts': 'credit_accounts',
    'credit_payments': 'credit_payments',
    'grants': 'grants',
    'audit_logs': 'audit_logs',
  };

  static const List<String> _syncOrder = [
    'users',
    'outlets',
    'product_variants',
    'customers',
    'credit_accounts',
    'supplies',
    'supply_items',
    'sales',
    'sale_items',
    'production_batches',
    'production_batch_items',
    'inventory_movements',
    'raw_material_stock',
    'credit_payments',
    'grants',
    'audit_logs',
  ];

  /// Ensures a Firebase Auth anonymous session exists.
  /// Firestore rules require request.auth != null for every operation.
  Future<void> _ensureAuthSession() async {
    if (_auth.currentUser != null) return;
    try {
      await _auth.signInAnonymously();
      debugPrint('SyncService: anonymous session started');
    } catch (e) {
      debugPrint('SyncService: anonymous sign-in failed: $e');
    }
  }

  /// Call this once connectivity is restored.
  Future<void> syncAll() async {
    final connected = await _isConnected();
    if (!connected) return;

    await _ensureAuthSession();

    await _uplinkAll();
    await _downlinkAll();
    await _uplinkAll();
  }

  Future<void> _uplinkAll() async {
    for (final table in _syncOrder) {
      final collection = _tableCollectionMap[table];
      if (collection == null) continue;
      await _syncTable(table, collection);
    }
  }

  Future<void> _downlinkAll() async {
    for (final table in _syncOrder) {
      final collection = _tableCollectionMap[table];
      if (collection == null) continue;
      await _downlinkTable(table, collection);
    }
  }

  Future<void> _syncTable(String table, String collection) async {
    try {
      final rows = await _db.query(table, where: 'is_synced = ?', whereArgs: [0]);
      if (rows.isEmpty) return;

      final batch = _firestore.batch();
      final syncedIds = <String>[];
      for (final row in rows) {
        final id = row['id']?.toString();
        if (id == null || id.isEmpty) continue;
        syncedIds.add(id);
        final docRef = _firestore.collection(collection).doc(id);
        batch.set(docRef, row, SetOptions(merge: true));
      }
      if (syncedIds.isEmpty) return;
      await batch.commit();

      await _publishNotificationsForSyncedRows(table, rows);

      // Mark as synced
      for (final id in syncedIds) {
        await _db.update(table, {'is_synced': 1}, 'id = ?', [id]);
      }
    } catch (e) {
      debugPrint('SyncService _syncTable failed for $table: $e');
    }
  }

  Future<void> _downlinkTable(String table, String collection) async {
    try {
      final columns = await _tableColumns(table);
      if (!columns.contains('id')) return;

      final hasSyncFlag = columns.contains('is_synced');
      final hasLastUpdatedAt = columns.contains('last_updated_at');

      final snapshot = await _firestore.collection(collection).get();
      if (snapshot.docs.isEmpty) return;

      for (final doc in snapshot.docs) {
        final data = Map<String, dynamic>.from(doc.data());
        final resolvedId = data['id']?.toString().trim();
        data['id'] = (resolvedId != null && resolvedId.isNotEmpty) ? resolvedId : doc.id;

        final id = data['id']?.toString();
        if (id == null || id.isEmpty) continue;

        final remoteRow = _sanitizeForTable(data, columns);
        if (remoteRow.isEmpty) continue;

        if (hasLastUpdatedAt) {
          remoteRow['last_updated_at'] = _resolveLastUpdatedValue(remoteRow);
        }

        final localRows = await _db.query(
          table,
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );

        if (localRows.isEmpty) {
          if (hasSyncFlag) remoteRow['is_synced'] = 1;
          await _db.insert(table, remoteRow);
          continue;
        }

        final local = localRows.first;
        final localUnsynced = hasSyncFlag && (local['is_synced'] as int? ?? 0) == 0;

        if (hasLastUpdatedAt) {
          final localUpdated = _parseIso(local['last_updated_at']);
          final remoteUpdated = _parseIso(remoteRow['last_updated_at']);

          if (localUpdated != null && remoteUpdated != null && !remoteUpdated.isAfter(localUpdated)) {
            continue;
          }

          if (localUnsynced && localUpdated != null && remoteUpdated != null && localUpdated.isAfter(remoteUpdated)) {
            continue;
          }

          if (localUnsynced && remoteUpdated == null) {
            continue;
          }
        } else if (localUnsynced) {
          continue;
        }

        if (hasSyncFlag) remoteRow['is_synced'] = 1;
        await _db.update(table, remoteRow, 'id = ?', [id]);
      }
    } catch (e) {
      debugPrint('SyncService _downlinkTable failed for $table: $e');
    }
  }

  Future<Set<String>> _tableColumns(String table) async {
    final cached = _tableColumnsCache[table];
    if (cached != null) return cached;

    final rows = await _db.rawQuery('PRAGMA table_info($table)');
    final columns = rows
        .map((row) => row['name']?.toString())
        .whereType<String>()
        .toSet();
    _tableColumnsCache[table] = columns;
    return columns;
  }

  Map<String, dynamic> _sanitizeForTable(Map<String, dynamic> source, Set<String> columns) {
    final sanitized = <String, dynamic>{};
    for (final entry in source.entries) {
      if (columns.contains(entry.key)) {
        sanitized[entry.key] = entry.value;
      }
    }
    return sanitized;
  }

  DateTime? _parseIso(dynamic value) {
    final text = value?.toString();
    if (text == null || text.isEmpty) return null;
    return DateTime.tryParse(text);
  }

  String _resolveLastUpdatedValue(Map<String, dynamic> row) {
    final lastUpdated = row['last_updated_at']?.toString().trim();
    if (lastUpdated != null && lastUpdated.isNotEmpty) return lastUpdated;

    final createdAt = row['created_at']?.toString().trim();
    if (createdAt != null && createdAt.isNotEmpty) return createdAt;

    return DateTime.now().toUtc().toIso8601String();
  }

  Future<void> _publishNotificationsForSyncedRows(String table, List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;

    try {
      switch (table) {
        case 'raw_material_stock':
          for (final row in rows) {
            final referenceId = row['id']?.toString();
            if (referenceId == null || referenceId.isEmpty) continue;
            final quantityKg = (row['quantity_kg'] as num?)?.toDouble() ?? 0;
            final supplierName = row['supplier_name']?.toString().trim();
            final sourceLabel = (supplierName != null && supplierName.isNotEmpty)
                ? supplierName
                : 'an unspecified supplier';
            final eventKey = 'admin_raw_material_recorded_$referenceId';

            await _firestoreService.saveNotificationToCloud(
              id: eventKey,
              title: 'Raw material recorded',
              body: '${_formatQuantity(quantityKg)} kg received from $sourceLabel.',
              type: 'admin_raw_material_recorded',
              referenceId: referenceId,
              targetTopic: AppConstants.topicAdmin,
              eventKey: eventKey,
              createdBy: row['recorded_by']?.toString(),
              createdAt: row['created_at']?.toString(),
              payload: {
                'type': 'admin_raw_material_recorded',
                'reference_id': referenceId,
                'quantity_kg': quantityKg,
                'supplier_name': supplierName,
                'event_key': eventKey,
              },
            );
          }
          break;
        case 'production_batches':
          for (final row in rows) {
            final referenceId = row['id']?.toString();
            if (referenceId == null || referenceId.isEmpty) continue;
            final batchNumber = row['batch_number']?.toString().trim();
            final rawMaterialUsedKg = (row['raw_material_used_kg'] as num?)?.toDouble() ?? 0;
            final eventKey = 'admin_production_recorded_$referenceId';

            await _firestoreService.saveNotificationToCloud(
              id: eventKey,
              title: 'Production batch recorded',
              body: '${batchNumber?.isNotEmpty == true ? '$batchNumber recorded' : 'A production batch was recorded'} using ${_formatQuantity(rawMaterialUsedKg)} kg of raw material.',
              type: 'admin_production_recorded',
              referenceId: referenceId,
              targetTopic: AppConstants.topicAdmin,
              eventKey: eventKey,
              createdBy: row['recorded_by']?.toString(),
              createdAt: row['created_at']?.toString(),
              payload: {
                'type': 'admin_production_recorded',
                'reference_id': referenceId,
                'batch_number': batchNumber,
                'raw_material_used_kg': rawMaterialUsedKg,
                'event_key': eventKey,
              },
            );
          }
          break;
      }
    } catch (e) {
      debugPrint('SyncService notification publish failed for $table: $e');
    }
  }

  String _formatQuantity(double value) {
    if (value == value.roundToDouble()) {
      return value.toStringAsFixed(0);
    }
    return value.toStringAsFixed(2);
  }

  /// Force sync only raw material records and report whether all pending rows were pushed.
  Future<bool> syncRawMaterialNow() async {
    final connected = await _isConnected();
    if (!connected) return false;

    await _ensureAuthSession();
    await _syncTable('raw_material_stock', 'raw_material_stock');

    final pending = await _db.query(
      'raw_material_stock',
      where: 'is_synced = ?',
      whereArgs: [0],
    );
    return pending.isEmpty;
  }

  /// Force sync production writes and verify the just-recorded batch is fully synced.
  Future<bool> syncProductionNow(String batchId) async {
    final connected = await _isConnected();
    if (!connected) return false;

    await _ensureAuthSession();
    await _syncTable('production_batches', AppConstants.productionCollection);
    await _syncTable('production_batch_items', 'production_batch_items');
    await _syncTable('inventory_movements', AppConstants.movementsCollection);

    final pendingBatch = await _db.query(
      'production_batches',
      where: 'id = ? AND is_synced = ?',
      whereArgs: [batchId, 0],
    );
    final pendingItems = await _db.query(
      'production_batch_items',
      where: 'batch_id = ? AND is_synced = ?',
      whereArgs: [batchId, 0],
    );
    final pendingMovements = await _db.query(
      'inventory_movements',
      where: 'reference_id = ? AND movement_type = ? AND is_synced = ?',
      whereArgs: [batchId, AppConstants.movementProduction, 0],
    );

    return pendingBatch.isEmpty && pendingItems.isEmpty && pendingMovements.isEmpty;
  }

  /// Force sync a recorded sale and verify sale header/items/movements are remote-ready.
  Future<bool> syncSaleNow(String saleId) async {
    final connected = await _isConnected();
    if (!connected) return false;

    await _ensureAuthSession();
    await _syncTable('sales', AppConstants.salesCollection);
    await _syncTable('sale_items', 'sale_items');
    await _syncTable('inventory_movements', AppConstants.movementsCollection);

    final pendingSale = await _db.query(
      'sales',
      where: 'id = ? AND is_synced = ?',
      whereArgs: [saleId, 0],
    );
    final pendingItems = await _db.query(
      'sale_items',
      where: 'sale_id = ? AND is_synced = ?',
      whereArgs: [saleId, 0],
    );
    final pendingMovements = await _db.query(
      'inventory_movements',
      where: 'reference_id = ? AND reference_type = ? AND is_synced = ?',
      whereArgs: [saleId, 'sale', 0],
    );

    return pendingSale.isEmpty && pendingItems.isEmpty && pendingMovements.isEmpty;
  }

  /// Force sync a supply and verify header/items/movements are remote-ready.
  Future<bool> syncSupplyNow(String supplyId) async {
    final connected = await _isConnected();
    if (!connected) return false;

    await _ensureAuthSession();
    await _syncTable('supplies', AppConstants.suppliesCollection);
    await _syncTable('supply_items', 'supply_items');
    await _syncTable('inventory_movements', AppConstants.movementsCollection);

    final pendingSupply = await _db.query(
      'supplies',
      where: 'id = ? AND is_synced = ?',
      whereArgs: [supplyId, 0],
    );
    final pendingItems = await _db.query(
      'supply_items',
      where: 'supply_id = ? AND is_synced = ?',
      whereArgs: [supplyId, 0],
    );
    final pendingMovements = await _db.query(
      'inventory_movements',
      where: 'reference_id = ? AND reference_type = ? AND is_synced = ?',
      whereArgs: [supplyId, 'supply', 0],
    );

    return pendingSupply.isEmpty && pendingItems.isEmpty && pendingMovements.isEmpty;
  }

  Future<bool> _isConnected() async {
    final result = await Connectivity().checkConnectivity();
    return result.any((status) => status != ConnectivityResult.none);
  }

  /// Start listening to connectivity changes and auto-sync.
  void startListening() {
    _connectivitySub?.cancel();
    unawaited(syncAll());
    _connectivitySub = Connectivity().onConnectivityChanged.listen((result) {
      if (result.any((status) => status != ConnectivityResult.none)) {
        unawaited(syncAll());
      }
    });
  }

  Future<void> dispose() async {
    await _connectivitySub?.cancel();
    _connectivitySub = null;
  }
}