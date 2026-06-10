import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_constants.dart';
import '../database/database_helper.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final DatabaseHelper _db = DatabaseHelper();
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  User? get currentFirebaseUser => _auth.currentUser;

  bool get hasActiveSession => _auth.currentUser != null;

  /// Sign in anonymously
  Future<UserModel?> signInAnonymously() async {
    try {
      final userCredential = await _auth.signInAnonymously();
      if (userCredential.user == null) return null;
      return await _fetchOrCreateAnonymousUser(userCredential.user!.uid);
    } catch (e) {
      rethrow;
    }
  }

  /// Sign in with Google
  Future<UserModel?> signInWithGoogle() async {
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      if (userCredential.user == null) return null;
      return await _fetchOrCreateGoogleUser(userCredential.user!);
    } catch (e) {
      rethrow;
    }
  }

  /// Sign in with username + password.
  /// Offline-first: validate against local DB, then fallback to Firestore.
  Future<UserModel?> signIn(String username, String password) async {
    final trimmed = username.trim();
    if (trimmed.isEmpty) {
      throw FirebaseAuthException(code: 'invalid-username', message: 'Username required');
    }

    final hashed = _hashPassword(password);

    // Offline-first local lookup
    final localRows = await _db.query('users', where: 'username = ?', whereArgs: [trimmed]);
    if (localRows.isNotEmpty) {
      final localUser = UserModel.fromMap(localRows.first);
      if (!localUser.isActive) return null;
      final expectedLocal = localUser.passwordHash;
      if (expectedLocal == null || expectedLocal.isEmpty) return null;
      if (hashed != expectedLocal) return null;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_user_id', localUser.id);
      return localUser;
    }

    await _ensureAnonymousSession();

    final query = await _firestore
        .collection(AppConstants.usersCollection)
        .where('username', isEqualTo: trimmed)
        .limit(1)
        .get();
    if (query.docs.isEmpty) return null;

    final data = query.docs.first.data();
    final user = UserModel.fromMap(data);
    if (!user.isActive) return null;

    final expected = user.passwordHash;
    if (expected == null || expected.isEmpty) return null;
    if (hashed != expected) return null;

    await _db.insert('users', user.toMap());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_user_id', user.id);
    return user;
  }

  /// Create account for employee (called by manager)
  Future<UserModel?> createAccount(UserModel user, String username, String password) async {
    final trimmed = username.trim();
    if (trimmed.isEmpty) {
      throw FirebaseAuthException(code: 'invalid-username', message: 'Username required');
    }

    await _ensureAnonymousSession();

    final exists = await _firestore
        .collection(AppConstants.usersCollection)
        .where('username', isEqualTo: trimmed)
        .limit(1)
        .get();
    if (exists.docs.isNotEmpty) {
      throw FirebaseAuthException(code: 'username-exists', message: 'Username already exists');
    }

    final updated = user.copyWith(
      username: trimmed,
      passwordHash: _hashPassword(password),
    );

    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(updated.id)
        .set(updated.toMap());

    await _db.insert('users', updated.toMap());

    return updated;
  }

  /// Sign in using biometric (skips password check, assumes biometric already authenticated).
  /// Offline-first: reads from local DB; falls back to Firestore only if no local record exists.
  Future<UserModel?> biometricSignIn(String username) async {
    final trimmed = username.trim();
    if (trimmed.isEmpty) {
      throw FirebaseAuthException(code: 'invalid-username', message: 'Username required');
    }

    // Offline-first: use local DB if record exists
    final localRows = await _db.query('users', where: 'username = ?', whereArgs: [trimmed]);
    if (localRows.isNotEmpty) {
      final user = UserModel.fromMap(localRows.first);
      if (!user.isActive) return null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_user_id', user.id);
      return user;
    }

    // Fallback: fetch from Firestore (first use before local cache is built)
    await _ensureAnonymousSession();

    final query = await _firestore
        .collection(AppConstants.usersCollection)
        .where('username', isEqualTo: trimmed)
        .limit(1)
        .get();
    if (query.docs.isEmpty) return null;

    final data = query.docs.first.data();
    final user = UserModel.fromMap(data);
    if (!user.isActive) return null;

    // Cache locally for future offline access
    await _db.insert('users', user.toMap());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_user_id', user.id);
    return user;
  }

  Future<void> signOut() async {
    await _auth.signOut();
    await _googleSignIn.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('last_user_id');
  }

  Future<UserModel?> getCurrentUser() async {
    await _ensureAnonymousSession();
    final prefs = await SharedPreferences.getInstance();
    final lastUserId = prefs.getString('last_user_id');
    if (lastUserId == null || lastUserId.isEmpty) return null;

    final local = await _db.query('users', where: 'id = ?', whereArgs: [lastUserId]);
    if (local.isNotEmpty) return UserModel.fromMap(local.first);

    final doc = await _firestore
        .collection(AppConstants.usersCollection)
        .doc(lastUserId)
        .get();
    if (!doc.exists) return null;
    final user = UserModel.fromMap(doc.data()!);
    await _db.insert('users', user.toMap());
    return user;
  }

  Future<void> _ensureAnonymousSession() async {
    if (_auth.currentUser != null) return;
    await _auth.signInAnonymously();
  }

  Future<UserModel?> _fetchOrCreateAnonymousUser(String uid) async {
    // Try local first
    var local = await _db.query('users', where: 'firebase_uid = ?', whereArgs: [uid]);
    if (local.isNotEmpty) return UserModel.fromMap(local.first);

    // Check Firestore
    var doc = await _firestore.collection(AppConstants.usersCollection).doc(uid).get();
    if (doc.exists) {
      final user = UserModel.fromMap(doc.data()!);
      await _db.insert('users', user.toMap());
      return user;
    }

    // Create new anonymous user
    final now = DateTime.now();
    final anonymousUser = UserModel(
      id: uid,
      firstName: 'Anonymous',
      lastName: 'User',
      gender: 'male',
      phone: uid.substring(0, 10),
      role: AppConstants.roleOutlet,
      isActive: true,
      createdAt: now,
      updatedAt: now,
      firebaseUid: uid,
    );

    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .set(anonymousUser.toMap());

    await _db.insert('users', anonymousUser.toMap());
    return anonymousUser;
  }

  Future<UserModel?> _fetchOrCreateGoogleUser(User firebaseUser) async {
    final uid = firebaseUser.uid;

    // Try local first
    var local = await _db.query('users', where: 'firebase_uid = ?', whereArgs: [uid]);
    if (local.isNotEmpty) return UserModel.fromMap(local.first);

    // Check Firestore
    var doc = await _firestore.collection(AppConstants.usersCollection).doc(uid).get();
    if (doc.exists) {
      final user = UserModel.fromMap(doc.data()!);
      await _db.insert('users', user.toMap());
      return user;
    }

    // Create new Google user
    final now = DateTime.now();
    final nameParts = (firebaseUser.displayName ?? 'Google User').split(' ');
    final googleUser = UserModel(
      id: uid,
      firstName: nameParts.isNotEmpty ? nameParts[0] : 'Google',
      lastName: nameParts.length > 1 ? nameParts[1] : 'User',
      gender: 'male',
      phone: firebaseUser.phoneNumber ?? uid.substring(0, 10),
      role: AppConstants.roleOutlet,
      isActive: true,
      createdAt: now,
      updatedAt: now,
      firebaseUid: uid,
      photoUrl: firebaseUser.photoURL,
    );

    await _firestore
        .collection(AppConstants.usersCollection)
        .doc(uid)
        .set(googleUser.toMap());

    await _db.insert('users', googleUser.toMap());
    return googleUser;
  }

  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    return sha256.convert(bytes).toString();
  }

}