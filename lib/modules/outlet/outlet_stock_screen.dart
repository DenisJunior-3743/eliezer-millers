import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/models/product_model.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/repositories/inventory_repository.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';

class OutletStockScreen extends StatefulWidget {
  final String locationType;
  final bool useCurrentOutletId;
  final String screenTitle;

  const OutletStockScreen({
    super.key,
    this.locationType = AppConstants.locationOutlet,
    this.useCurrentOutletId = true,
    this.screenTitle = 'Outlet Stock',
  });

  @override
  State<OutletStockScreen> createState() => _OutletStockScreenState();
}

class _OutletStockScreenState extends State<OutletStockScreen> {
  final _productRepo = ProductRepository();
  final _inventoryRepo = InventoryRepository();

  List<ProductModel> _products = [];
  Map<String, double> _stock = {};
  bool _loading = true;
  final _fmt = NumberFormat('#,##0');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;
    final products = await _productRepo.getAllProducts();
    final locationId = widget.useCurrentOutletId ? user.outletId : null;
    final stock = await _inventoryRepo.getStockSnapshot(
      locationType: widget.locationType,
      locationId: locationId,
    );
    if (mounted) {
      setState(() {
        _products = products;
        _stock = stock;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: widget.screenTitle,
      showBack: true,
      onRefresh: _load,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                // Overall summary
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryDark]),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.inventory_2, color: AppColors.white, size: 36),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${widget.screenTitle} Snapshot',
                              style: TextStyle(color: AppColors.white.withAlpha(204), fontSize: 13)),
                          Text('${_stock.values.where((v) => v > 0).length} variants in stock',
                              style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ..._products.map((product) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(product.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                      ...(product.variants ?? []).map((variant) {
                        final qty = _stock[variant.id] ?? 0;
                        final isLow = qty < 10;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isLow
                                  ? AppColors.error.withAlpha(26)
                                  : AppColors.primarySurface,
                              child: Icon(
                                Icons.inventory_2_outlined,
                                color: isLow ? AppColors.error : AppColors.primary,
                                size: 20,
                              ),
                            ),
                            title: Text(variant.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: isLow
                                ? const Text('⚠️ Low Stock', style: TextStyle(color: AppColors.error, fontSize: 11))
                                : null,
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  product.isPackaged ? '${_fmt.format(qty)} bags' : '${_fmt.format(qty)} kg',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: isLow ? AppColors.error : AppColors.primary,
                                  ),
                                ),
                                Text(
                                  NumberFormat('#,##0 UGX').format(variant.currentPrice),
                                  style: const TextStyle(fontSize: 11, color: AppColors.grey500),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      const Divider(),
                    ],
                  );
                }),
              ],
            ),
    );
  }
}