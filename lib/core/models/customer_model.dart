class CustomerModel {
  final String id;
  final String name;
  final String? phone;
  final String? address;
  final String? outletId;
  final DateTime createdAt;

  // Credit info (joined)
  double? creditBalance;

  CustomerModel({
    required this.id,
    required this.name,
    this.phone,
    this.address,
    this.outletId,
    required this.createdAt,
    this.creditBalance,
  });

  factory CustomerModel.fromMap(Map<String, dynamic> map) {
    return CustomerModel(
      id: map['id'],
      name: map['name'],
      phone: map['phone'],
      address: map['address'],
      outletId: map['outlet_id'],
      createdAt: DateTime.parse(map['created_at']),
      creditBalance: map['balance'] != null ? (map['balance'] as num).toDouble() : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'address': address,
      'outlet_id': outletId,
      'created_at': createdAt.toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }
}