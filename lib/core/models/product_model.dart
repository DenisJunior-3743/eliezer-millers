class ProductModel {
  final String id;
  final String name;
  final String unitType;
  final bool isPackaged;
  final DateTime createdAt;
  List<ProductVariantModel>? variants;

  ProductModel({
    required this.id,
    required this.name,
    required this.unitType,
    required this.isPackaged,
    required this.createdAt,
    this.variants,
  });

  factory ProductModel.fromMap(Map<String, dynamic> map) {
    return ProductModel(
      id: map['id'] as String,
      name: map['name'] as String,
      unitType: map['unit_type'] as String,
      isPackaged: (map['is_packaged'] as int) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      variants: null, // Loaded separately
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'unit_type': unitType,
      'is_packaged': isPackaged ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  ProductModel copyWith({
    String? id,
    String? name,
    String? unitType,
    bool? isPackaged,
    DateTime? createdAt,
    List<ProductVariantModel>? variants,
  }) {
    return ProductModel(
      id: id ?? this.id,
      name: name ?? this.name,
      unitType: unitType ?? this.unitType,
      isPackaged: isPackaged ?? this.isPackaged,
      createdAt: createdAt ?? this.createdAt,
      variants: variants ?? this.variants,
    );
  }
}

class ProductVariantModel {
  final String id;
  final String productId;
  final double? sizeKg;
  final String label;
  final double currentPrice;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime lastUpdatedAt;
  final bool isSynced;

  ProductVariantModel({
    required this.id,
    required this.productId,
    this.sizeKg,
    required this.label,
    required this.currentPrice,
    required this.createdAt,
    required this.updatedAt,
    required this.lastUpdatedAt,
    required this.isSynced,
  });

  factory ProductVariantModel.fromMap(Map<String, dynamic> map) {
    return ProductVariantModel(
      id: map['id'] as String,
      productId: map['product_id'] as String,
      sizeKg: map['size_kg'] != null ? (map['size_kg'] as num).toDouble() : null,
      label: map['label'] as String,
      currentPrice: (map['current_price'] as num).toDouble(),
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      lastUpdatedAt: DateTime.parse(map['last_updated_at'] as String),
      isSynced: (map['is_synced'] as int) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'product_id': productId,
      'size_kg': sizeKg,
      'label': label,
      'current_price': currentPrice,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'last_updated_at': lastUpdatedAt.toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
    };
  }

  ProductVariantModel copyWith({
    String? id,
    String? productId,
    double? sizeKg,
    String? label,
    double? currentPrice,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastUpdatedAt,
    bool? isSynced,
  }) {
    return ProductVariantModel(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      sizeKg: sizeKg ?? this.sizeKg,
      label: label ?? this.label,
      currentPrice: currentPrice ?? this.currentPrice,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
