import '../../core/constants/app_constants.dart';

class UserModel {
  final String id;
  final String? username;
  final String? passwordHash;
  final String firstName;
  final String lastName;
  final String? otherName;
  final String gender;
  final String? address;
  final String phone;
  final double salary;
  final String role;
  final String? outletId;
  final String? photoUrl;
  final String? firebaseUid;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  UserModel({
    required this.id,
    this.username,
    this.passwordHash,
    required this.firstName,
    required this.lastName,
    this.otherName,
    required this.gender,
    this.address,
    required this.phone,
    this.salary = 0,
    required this.role,
    this.outletId,
    this.photoUrl,
    this.firebaseUid,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  String get fullName {
    final parts = [firstName, otherName, lastName].where((e) => e != null && e.isNotEmpty);
    return parts.join(' ');
  }

  bool get isManager => role == AppConstants.roleManager;
  bool get isAdmin => role == AppConstants.roleAdmin;
  bool get isManagerOrAdmin => isManager || isAdmin;
  bool get isFactory => role == AppConstants.roleFactory;
  bool get isOutlet => role == AppConstants.roleOutlet;

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'],
      username: map['username'],
      passwordHash: map['password_hash'],
      firstName: map['first_name'],
      lastName: map['last_name'],
      otherName: map['other_name'],
      gender: map['gender'] ?? 'male',
      address: map['address'],
      phone: map['phone'],
      salary: (map['salary'] as num?)?.toDouble() ?? 0,
      role: map['role'],
      outletId: map['outlet_id'],
      photoUrl: map['photo_url'],
      firebaseUid: map['firebase_uid'],
      isActive: (map['is_active'] as int? ?? 1) == 1,
      createdAt: DateTime.parse(map['created_at']),
      updatedAt: DateTime.parse(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'username': username,
      'password_hash': passwordHash,
      'first_name': firstName,
      'last_name': lastName,
      'other_name': otherName,
      'gender': gender,
      'address': address,
      'phone': phone,
      'salary': salary,
      'role': role,
      'outlet_id': outletId,
      'photo_url': photoUrl,
      'firebase_uid': firebaseUid,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }

  UserModel copyWith({
    String? username,
    String? passwordHash,
    String? firstName,
    String? lastName,
    String? otherName,
    String? gender,
    String? address,
    String? phone,
    double? salary,
    String? role,
    String? outletId,
    bool clearOutletId = false,
    String? photoUrl,
    String? firebaseUid,
    bool? isActive,
  }) {
    return UserModel(
      id: id,
      username: username ?? this.username,
      passwordHash: passwordHash ?? this.passwordHash,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      otherName: otherName ?? this.otherName,
      gender: gender ?? this.gender,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      salary: salary ?? this.salary,
      role: role ?? this.role,
      outletId: clearOutletId ? null : (outletId ?? this.outletId),
      photoUrl: photoUrl ?? this.photoUrl,
      firebaseUid: firebaseUid ?? this.firebaseUid,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}