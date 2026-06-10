class SaleModel {
  final String id;
  final String locationType;
  final String? locationId;
  final String saleType;
  final String? customerId;
  final double totalAmount;
  final double amountPaid;
  final double balance;
  final bool isCredit;
  final String servedBy;
  final DateTime createdAt;
  List<SaleItemModel> items;

  SaleModel({
    required this.id,
    required this.locationType,
    this.locationId,
    required this.saleType,
    this.customerId,
    required this.totalAmount,
    required this.amountPaid,
    required this.balance,
    required this.isCredit,
    required this.servedBy,
    required this.createdAt,
    this.items = const [],
  });

  factory SaleModel.fromMap(Map<String, dynamic> map) {
    return SaleModel(
      id: map['id'],
      locationType: map['location_type'],
      locationId: map['location_id'],
      saleType: map['sale_type'],
      customerId: map['customer_id'],
      totalAmount: (map['total_amount'] as num).toDouble(),
      amountPaid: (map['amount_paid'] as num).toDouble(),
      balance: (map['balance'] as num).toDouble(),
      isCredit: (map['is_credit'] as int? ?? 0) == 1,
      servedBy: map['served_by'],
      createdAt: DateTime.parse(map['created_at']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'location_type': locationType,
      'location_id': locationId,
      'sale_type': saleType,
      'customer_id': customerId,
      'total_amount': totalAmount,
      'amount_paid': amountPaid,
      'balance': balance,
      'is_credit': isCredit ? 1 : 0,
      'served_by': servedBy,
      'created_at': createdAt.toIso8601String(),
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }
}

class SaleItemModel {
  final String id;
  final String saleId;
  final String productVariantId;
  final double quantity;
  final double unitPrice;
  final double subtotal;

  // Optional joined fields
  String? variantLabel;

  SaleItemModel({
    required this.id,
    required this.saleId,
    required this.productVariantId,
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
    this.variantLabel,
  });

  factory SaleItemModel.fromMap(Map<String, dynamic> map) {
    return SaleItemModel(
      id: map['id'],
      saleId: map['sale_id'],
      productVariantId: map['product_variant_id'],
      quantity: (map['quantity'] as num).toDouble(),
      unitPrice: (map['unit_price'] as num).toDouble(),
      subtotal: (map['subtotal'] as num).toDouble(),
      variantLabel: map['label'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sale_id': saleId,
      'product_variant_id': productVariantId,
      'quantity': quantity,
      'unit_price': unitPrice,
      'subtotal': subtotal,
      'last_updated_at': DateTime.now().toIso8601String(),
      'is_synced': 0,
    };
  }
}