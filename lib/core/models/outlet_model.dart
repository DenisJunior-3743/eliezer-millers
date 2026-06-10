class OutletModel {
  final String id;
  final String name;
  final String location;
  final String? managerId;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  OutletModel({
    required this.id,
    required this.name,
    required this.location,
    this.managerId,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  factory OutletModel.fromMap(Map<String, dynamic> map) {
    return OutletModel(
      id: map['id'],
      name: map['name'],
      location: map['location'],
      managerId: map['manager_id'],
      isActive: (map['is_active'] as int? ?? 1) == 1,
      createdAt: DateTime.parse(map['created_at']),
      updatedAt: DateTime.parse(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'location': location,
      'manager_id': managerId,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }

  OutletModel copyWith({
    String? name,
    String? location,
    String? managerId,
    bool clearManagerId = false,
    bool? isActive,
  }) {
    return OutletModel(
      id: id,
      name: name ?? this.name,
      location: location ?? this.location,
      managerId: clearManagerId ? null : (managerId ?? this.managerId),
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}