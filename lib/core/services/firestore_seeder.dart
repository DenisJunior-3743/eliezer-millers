import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// One-time seeder — run this ONCE to populate Firestore with
/// the initial products and variants that match the local SQLite seed.
/// Call from a hidden dev screen or run manually.
class FirestoreSeeder {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> seedAll() async {
    await _seedProducts();
    await _seedVariants();
    debugPrint('✅ Firestore seeding complete');
  }

  Future<void> _seedProducts() async {
    final now = DateTime.now().toIso8601String();
    final products = [
      {
        'id': 'prod_flour',
        'name': 'Maize Flour',
        'unit_type': 'kg',
        'is_packaged': true,
        'created_at': now,
      },
      {
        'id': 'prod_bran',
        'name': 'Maize Bran',
        'unit_type': 'kg',
        'is_packaged': false,
        'created_at': now,
      },
    ];

    for (final p in products) {
      await _db.collection('products').doc(p['id'] as String).set(p, SetOptions(merge: true));
    }
    debugPrint('✅ Products seeded');
  }

  Future<void> _seedVariants() async {
    final now = DateTime.now().toIso8601String();
    final variants = [
      {
        'id': 'var_flour_5',
        'product_id': 'prod_flour',
        'size_kg': 5.0,
        'label': '5kg Bag',
        'current_price': 15000.0,
        'created_at': now,
        'updated_at': now,
        'last_updated_at': now,
        'is_synced': true,
      },
      {
        'id': 'var_flour_10',
        'product_id': 'prod_flour',
        'size_kg': 10.0,
        'label': '10kg Bag',
        'current_price': 29000.0,
        'created_at': now,
        'updated_at': now,
        'last_updated_at': now,
        'is_synced': true,
      },
      {
        'id': 'var_flour_25',
        'product_id': 'prod_flour',
        'size_kg': 25.0,
        'label': '25kg Bag',
        'current_price': 70000.0,
        'created_at': now,
        'updated_at': now,
        'last_updated_at': now,
        'is_synced': true,
      },
      {
        'id': 'var_flour_50',
        'product_id': 'prod_flour',
        'size_kg': 50.0,
        'label': '50kg Bag',
        'current_price': 135000.0,
        'created_at': now,
        'updated_at': now,
        'last_updated_at': now,
        'is_synced': true,
      },
      {
        'id': 'var_bran_loose',
        'product_id': 'prod_bran',
        'size_kg': null,
        'label': 'Bran (per kg)',
        'current_price': 500.0,
        'created_at': now,
        'updated_at': now,
        'last_updated_at': now,
        'is_synced': true,
      },
    ];

    for (final v in variants) {
      await _db.collection('product_variants').doc(v['id'] as String).set(v, SetOptions(merge: true));
    }
    debugPrint('✅ Product variants seeded');
  }

  /// Seed the first manager account — call once after creating
  /// the account in Firebase Auth.
  Future<void> seedFirstManager({
    required String firebaseUid,
    required String phone,
    String firstName = 'Eliezer',
    String lastName = 'Manager',
  }) async {
    final now = DateTime.now().toIso8601String();
    await _db.collection('users').doc(firebaseUid).set({
      'id': firebaseUid,
      'first_name': firstName,
      'last_name': lastName,
      'other_name': null,
      'gender': 'male',
      'address': 'Maya, Wakiso',
      'phone': phone,
      'salary': 0,
      'role': 'manager',
      'outlet_id': null,
      'photo_url': null,
      'firebase_uid': firebaseUid,
      'is_active': true,
      'created_at': now,
      'updated_at': now,
      'last_updated_at': now,
      'is_synced': true,
    }, SetOptions(merge: true));
    debugPrint('✅ Manager account seeded: $firstName $lastName ($phone)');
  }
}