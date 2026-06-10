import '../database/database_helper.dart';
import '../models/product_model.dart';

class ProductRepository {
  final DatabaseHelper _db = DatabaseHelper();

  Future<List<ProductModel>> getAllProducts({bool withVariants = true}) async {
    final productRows = await _db.query('products');
    final products = productRows.map(ProductModel.fromMap).toList();
    if (withVariants) {
      for (final product in products) {
        product.variants = await getVariantsForProduct(product.id);
      }
    }
    return products;
  }

  Future<List<ProductVariantModel>> getAllVariants() async {
    final rows = await _db.query('product_variants', orderBy: 'size_kg ASC');
    return rows.map(ProductVariantModel.fromMap).toList();
  }

  Future<List<ProductVariantModel>> getVariantsForProduct(String productId) async {
    final rows = await _db.query(
      'product_variants',
      where: 'product_id = ?',
      whereArgs: [productId],
      orderBy: 'size_kg ASC',
    );
    return rows.map(ProductVariantModel.fromMap).toList();
  }

  Future<ProductVariantModel?> getVariantById(String id) async {
    final rows = await _db.query('product_variants', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return ProductVariantModel.fromMap(rows.first);
  }

  Future<void> updatePrice(String variantId, double newPrice) async {
    await _db.update(
      'product_variants',
      {
        'current_price': newPrice,
        'updated_at': DateTime.now().toIso8601String(),
        'last_updated_at': DateTime.now().toIso8601String(),
        'is_synced': 0,
      },
      'id = ?',
      [variantId],
    );
  }
}