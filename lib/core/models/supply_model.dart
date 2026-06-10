class SupplyModel {
  final String id;
  final String outletId;
  final String dispatchedBy;
  final String? confirmedBy;
  String status;
  final String? dispatchNotes;
  String? confirmNotes;
  final DateTime? dispatchedAt;
  DateTime? confirmedAt;
  final DateTime createdAt;
  List<SupplyItemModel> items;

  // Joined
  String? outletName;

  SupplyModel({
    required this.id,
    required this.outletId,
    required this.dispatchedBy,
    this.confirmedBy,
    required this.status,
    this.dispatchNotes,
    this.confirmNotes,
    this.dispatchedAt,
    this.confirmedAt,
    required this.createdAt,
    this.items = const [],
    this.outletName,
  });

  factory SupplyModel.fromMap(Map<String, dynamic> map) {
    return SupplyModel(
      id: map['id'],
      outletId: map['outlet_id'],
      dispatchedBy: map['dispatched_by'],
      confirmedBy: map['confirmed_by'],
      status: map['status'],
      dispatchNotes: map['dispatch_notes'],
      confirmNotes: map['confirm_notes'],
      dispatchedAt: map['dispatched_at'] != null ? DateTime.parse(map['dispatched_at']) : null,
      confirmedAt: map['confirmed_at'] != null ? DateTime.parse(map['confirmed_at']) : null,
      createdAt: DateTime.parse(map['created_at']),
      outletName: map['outlet_name'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'outlet_id': outletId,
      'dispatched_by': dispatchedBy,
      'confirmed_by': confirmedBy,
      'status': status,
      'dispatch_notes': dispatchNotes,
      'confirm_notes': confirmNotes,
      'dispatched_at': dispatchedAt?.toIso8601String(),
      'confirmed_at': confirmedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }
}

class SupplyItemModel {
  final String id;
  final String supplyId;
  final String productVariantId;
  final double quantity;

  // Joined
  String? variantLabel;

  SupplyItemModel({
    required this.id,
    required this.supplyId,
    required this.productVariantId,
    required this.quantity,
    this.variantLabel,
  });

  factory SupplyItemModel.fromMap(Map<String, dynamic> map) {
    return SupplyItemModel(
      id: map['id'],
      supplyId: map['supply_id'],
      productVariantId: map['product_variant_id'],
      quantity: (map['quantity'] as num).toDouble(),
      variantLabel: map['label'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'supply_id': supplyId,
      'product_variant_id': productVariantId,
      'quantity': quantity,
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }
}