class InventoryMovementModel {
  final String id;
  final String productVariantId;
  final String locationType;
  final String? locationId;
  final String movementType;
  final double quantity; // positive = in, negative = out
  final String? referenceId;
  final String? referenceType;
  final String? notes;
  final String createdBy;
  final DateTime createdAt;

  InventoryMovementModel({
    required this.id,
    required this.productVariantId,
    required this.locationType,
    this.locationId,
    required this.movementType,
    required this.quantity,
    this.referenceId,
    this.referenceType,
    this.notes,
    required this.createdBy,
    required this.createdAt,
  });

  factory InventoryMovementModel.fromMap(Map<String, dynamic> map) {
    return InventoryMovementModel(
      id: map['id'],
      productVariantId: map['product_variant_id'],
      locationType: map['location_type'],
      locationId: map['location_id'],
      movementType: map['movement_type'],
      quantity: (map['quantity'] as num).toDouble(),
      referenceId: map['reference_id'],
      referenceType: map['reference_type'],
      notes: map['notes'],
      createdBy: map['created_by'],
      createdAt: DateTime.parse(map['created_at']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'product_variant_id': productVariantId,
      'location_type': locationType,
      'location_id': locationId,
      'movement_type': movementType,
      'quantity': quantity,
      'reference_id': referenceId,
      'reference_type': referenceType,
      'notes': notes,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }
}