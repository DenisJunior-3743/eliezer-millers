import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../core/models/user_model.dart';

/// One-time setup to create the default admin user.
/// Runs at every app launch; safe to call multiple times (idempotent).
class InitializeAdmin {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final DatabaseHelper _db = DatabaseHelper();

  // ── Canonical credentials ──────────────────────────────────────────────────
  static const _adminUsername = 'Admin';
  static const _adminPassword = 'Admin123';
  static const _adminId = 'default_admin';

  static Future<void> setupDefaultAdmin() async {
    try {
      _log('Checking default admin...');
      await _ensureAnonymousSession();

      final expectedHash = _hashPassword(_adminPassword);

      // ── 1. Ensure admin exists in Firestore ────────────────────────────────
      final docRef = _firestore
          .collection(AppConstants.usersCollection)
          .doc(_adminId);

      final docSnap = await docRef.get();
      UserModel adminUser;

      if (!docSnap.exists) {
        _log('Remote admin not found — creating...');
        adminUser = _buildAdminUser(_adminId, _adminUsername, _adminPassword);
        await docRef.set(adminUser.toMap());
        _log('Remote admin created. ID: $_adminId');
      } else {
        final remoteData = docSnap.data()!;
        adminUser = UserModel.fromMap(remoteData);

        // Ensure password hash is correct in Firestore (reset-proof)
        if (adminUser.passwordHash != expectedHash) {
          await docRef.update({'password_hash': expectedHash});
          adminUser = adminUser.copyWith(passwordHash: expectedHash);
          _log('Remote admin password hash refreshed.');
        }

        // Ensure username casing is correct in Firestore
        if (adminUser.username != _adminUsername) {
          await docRef.update({'username': _adminUsername});
          adminUser = adminUser.copyWith(username: _adminUsername);
          _log('Remote admin username casing corrected.');
        }

        _log('Remote admin OK.');
      }

      // ── 2. Ensure admin exists in local SQLite ─────────────────────────────
      final localRows = await _db.query(
        'users',
        where: 'id = ?',
        whereArgs: [_adminId],
      );

      final localMap = {
        ...adminUser.toMap(),
        'is_synced': 1, // already in Firestore
        'last_updated_at': adminUser.updatedAt.toIso8601String(),
      };

      if (localRows.isEmpty) {
        _log('Local admin not found — inserting...');
        await _db.insert('users', localMap);
        _log('Local admin inserted.');
      } else {
        final localHash = localRows.first['password_hash'] as String?;
        final localUsername = localRows.first['username'] as String?;
        final needsUpdate =
            localHash != expectedHash || localUsername != _adminUsername;

        if (needsUpdate) {
          await _db.update(
            'users',
            {
              'password_hash': expectedHash,
              'username': _adminUsername,
              'is_synced': 1,
              'last_updated_at': DateTime.now().toIso8601String(),
            },
            'id = ?',
            [_adminId],
          );
          _log('Local admin record updated.');
        } else {
          _log('Local admin OK.');
        }
      }
    } on FirebaseAuthException catch (e) {
      _log('FirebaseAuthException: ${e.code} ${e.message ?? ''}');
    } catch (e) {
      _log('Error during admin setup: $e');
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  static UserModel _buildAdminUser(
      String id, String username, String password) {
    final now = DateTime.now();
    return UserModel(
      id: id,
      username: username,
      passwordHash: _hashPassword(password),
      firstName: 'System',
      lastName: 'Admin',
      gender: 'male',
      phone: '0700000000',
      role: AppConstants.roleAdmin,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  static Future<void> _ensureAnonymousSession() async {
    if (_auth.currentUser != null) return;
    await _auth.signInAnonymously();
  }

  static String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    return sha256.convert(bytes).toString();
  }

  static void _log(String message) {
    if (!kDebugMode) return;
    debugPrint('[InitializeAdmin] $message');
  }
}
