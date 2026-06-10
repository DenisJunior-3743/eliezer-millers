import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/product_model.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/dialog_layout.dart';

class PriceManagementScreen extends StatefulWidget {
  const PriceManagementScreen({super.key});
  @override
  State<PriceManagementScreen> createState() => _PriceManagementScreenState();
}

class _PriceManagementScreenState extends State<PriceManagementScreen> {
  final _repo = ProductRepository();
  List<ProductModel> _products = [];
  bool _loading = true;
  final _currency = NumberFormat('#,##0 UGX');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final products = await _repo.getAllProducts();
    if (mounted) setState(() { _products = products; _loading = false; });
  }

  Future<void> _editPrice(ProductVariantModel variant) async {
    final ctrl = TextEditingController(text: variant.currentPrice.toStringAsFixed(0));
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: Text('Update Price — ${variant.label}'),
        content: dialogWideContent(
          context,
          TextField(
            controller: ctrl,
            decoration: const InputDecoration(
              labelText: 'New Price (UGX)',
              prefixText: 'UGX ',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            autofocus: true,
          ),
          maxWidth: 620,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (double.tryParse(ctrl.text) != null) Navigator.pop(context, true);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );

    if (result != true) return;
    final newPrice = double.parse(ctrl.text.trim());
    await _repo.updatePrice(variant.id, newPrice);
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${variant.label} price updated to ${_currency.format(newPrice)}'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Price Management',
      showBack: true,
      onRefresh: _load,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: _products.map((product) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(product.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                    ...(product.variants ?? []).map((v) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.price_change, color: AppColors.accent),
                            title: Text(v.label, style: const TextStyle(fontWeight: FontWeight.w600)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_currency.format(v.currentPrice),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.primary)),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.edit, color: AppColors.accent, size: 20),
                                  onPressed: () => _editPrice(v),
                                ),
                              ],
                            ),
                          ),
                        )),
                    const Divider(),
                  ],
                );
              }).toList(),
            ),
    );
  }
}