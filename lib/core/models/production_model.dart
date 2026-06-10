class ProductionBatchModel {
  final String id;
  final String batchNumber;
  final double rawMaterialUsedKg;
  final double? totalFlourKg;
  final double? totalBranKg;
  final String? notes;
  final String recordedBy;
  final DateTime createdAt;
  List<ProductionBatchItemModel> items;

  ProductionBatchModel({
    required this.id,
    required this.batchNumber,
    required this.rawMaterialUsedKg,
    this.totalFlourKg,
    this.totalBranKg,
    this.notes,
    required this.recordedBy,
    required this.createdAt,
    this.items = const [],
  });

  factory ProductionBatchModel.fromMap(Map<String, dynamic> map) {
    return ProductionBatchModel(
      id: map['id'],
      batchNumber: map['batch_number'],
      rawMaterialUsedKg: (map['raw_material_used_kg'] as num).toDouble(),
      totalFlourKg: map['total_flour_kg'] != null ? (map['total_flour_kg'] as num).toDouble() : null,
      totalBranKg: map['total_bran_kg'] != null ? (map['total_bran_kg'] as num).toDouble() : null,
      notes: map['notes'],
      recordedBy: map['recorded_by'],
      createdAt: DateTime.parse(map['created_at']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'batch_number': batchNumber,
      'raw_material_used_kg': rawMaterialUsedKg,
      'total_flour_kg': totalFlourKg,
      'total_bran_kg': totalBranKg,
      'notes': notes,
      'recorded_by': recordedBy,
      'created_at': createdAt.toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }
}

class ProductionBatchItemModel {
  final String id;
  final String batchId;
  final String productVariantId;
  final double quantity;
  String? variantLabel;

  ProductionBatchItemModel({
    required this.id,
    required this.batchId,
    required this.productVariantId,
    required this.quantity,
    this.variantLabel,
  });

  factory ProductionBatchItemModel.fromMap(Map<String, dynamic> map) {
    return ProductionBatchItemModel(
      id: map['id'],
      batchId: map['batch_id'],
      productVariantId: map['product_variant_id'],
      quantity: (map['quantity'] as num).toDouble(),
      variantLabel: map['label'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'batch_id': batchId,
      'product_variant_id': productVariantId,
      'quantity': quantity,
    };
  }
}