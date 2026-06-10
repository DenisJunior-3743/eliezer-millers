class RawMaterialModel {
  final String id;
  final String? supplierName;
  final String? vehiclePlate;
  final double quantityKg;
  final String? notes;
  final String recordedBy;
  final DateTime createdAt;

  RawMaterialModel({
    required this.id,
    this.supplierName,
    this.vehiclePlate,
    required this.quantityKg,
    this.notes,
    required this.recordedBy,
    required this.createdAt,
  });

  factory RawMaterialModel.fromMap(Map<String, dynamic> map) {
    return RawMaterialModel(
      id: map['id'],
      supplierName: map['supplier_name'],
      vehiclePlate: map['vehicle_plate'],
      quantityKg: (map['quantity_kg'] as num).toDouble(),
      notes: map['notes'],
      recordedBy: map['recorded_by'],
      createdAt: DateTime.parse(map['created_at']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'supplier_name': supplierName,
      'vehicle_plate': vehiclePlate,
      'quantity_kg': quantityKg,
      'notes': notes,
      'recorded_by': recordedBy,
      'created_at': createdAt.toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }
}