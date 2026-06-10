import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/models/customer_model.dart';
import '../../core/models/product_model.dart';
import '../../core/models/sale_model.dart';
import '../../core/repositories/customer_repository.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/repositories/sale_repository.dart';
import '../../core/repositories/inventory_repository.dart';
import '../../core/services/sync_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_text_field.dart';
import '../shared/widgets/dialog_layout.dart';
import '../shared/widgets/quantity_input_control.dart';

class CreditSaleScreen extends StatefulWidget {
  const CreditSaleScreen({super.key});
  @override
  State<CreditSaleScreen> createState() => _CreditSaleScreenState();
}

class _CreditSaleScreenState extends State<CreditSaleScreen> {
  final _customerRepo = CustomerRepository();
  final _productRepo = ProductRepository();
  final _saleRepo = SaleRepository();
  final _inventoryRepo = InventoryRepository();
  final _syncService = SyncService();

  List<CustomerModel> _customers = [];
  List<ProductVariantModel> _variants = [];
  Map<String, double> _stock = {};
  CustomerModel? _selectedCustomer;
  final Map<String, double> _cartQty = {};
  final _paidCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  final _currency = NumberFormat('#,##0 UGX');
  final _fmt = NumberFormat('#,##0');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _paidCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final user = authState.user;
    final customers = await _customerRepo.getCustomers(outletId: user.outletId);
    final variants = await _productRepo.getAllVariants();
    final stock = await _inventoryRepo.getStockSnapshot(
      locationType: AppConstants.locationOutlet,
      locationId: user.outletId,
    );
    if (mounted) {
      setState(() {
        _customers = customers;
        _variants = variants;
        _stock = stock;
        _loading = false;
      });
    }
  }

  double get _cartTotal => _variants.fold(0.0, (sum, v) {
        final qty = _cartQty[v.id] ?? 0;
        return sum + (qty * v.currentPrice);
      });

  List<SaleItemModel> get _cartItems => _variants
      .where((v) => (_cartQty[v.id] ?? 0) > 0)
      .map((v) => SaleItemModel(
            id: '',
            saleId: '',
            productVariantId: v.id,
            quantity: _cartQty[v.id]!,
            unitPrice: v.currentPrice,
            subtotal: _cartQty[v.id]! * v.currentPrice,
            variantLabel: v.label,
          ))
      .toList();

  void _setCartQty(String variantId, double value, double stock) {
    final next = value.clamp(0, stock).toDouble();
    setState(() {
      if (next <= 0) {
        _cartQty.remove(variantId);
      } else {
        _cartQty[variantId] = next;
      }
    });
  }

  Future<void> _addCustomer() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: const Text('New Customer'),
        content: dialogWideContent(
          context,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name *', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone (optional)', border: OutlineInputBorder()), keyboardType: TextInputType.phone),
            ],
          ),
          maxWidth: 700,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(context, true);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (result != true) return;
    if (!mounted) return;
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return;
    final user = authState.user;
    final customer = await _customerRepo.createCustomer(
      name: nameCtrl.text.trim(),
      phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
      outletId: user.outletId,
    );
    if (!mounted) return;
    setState(() {
      _customers.add(customer);
      _selectedCustomer = customer;
    });
  }

  Future<void> _recordCreditSale() async {
    if (_selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a customer'), backgroundColor: AppColors.warning),
      );
      return;
    }
    final items = _cartItems;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add items to cart'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final paid = double.tryParse(_paidCtrl.text.trim()) ?? 0;
    final balance = _cartTotal - paid;
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Session expired. Please sign in again.'), backgroundColor: AppColors.error),
      );
      return;
    }
    final user = authState.user;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: const Text('Confirm Credit Sale'),
        content: dialogWideContent(
          context,
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Customer: ${_selectedCustomer!.name}'),
              Text('Total: ${_currency.format(_cartTotal)}'),
              Text('Paid: ${_currency.format(paid)}'),
              Text('Balance (Credit): ${_currency.format(balance)}',
                  style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
            ],
          ),
          maxWidth: 620,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.warning),
            child: const Text('Confirm Credit'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _submitting = true);

    try {
      final sale = await _saleRepo.recordSale(
        locationType: AppConstants.locationOutlet,
        locationId: user.outletId,
        saleType: AppConstants.saleCredit,
        customerId: _selectedCustomer!.id,
        amountPaid: paid,
        servedBy: user.id,
        items: items,
      );

      final saleSynced = await _syncService.syncSaleNow(sale.id);
      _cartQty.clear();
      _paidCtrl.clear();
      setState(() => _selectedCustomer = null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saleSynced
                  ? 'Credit sale synced. Balance: ${_currency.format(balance)}'
                  : 'Credit sale recorded locally. Will sync when internet is stable.',
            ),
            backgroundColor: saleSynced ? AppColors.success : AppColors.warning,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Credit Sale',
      showBack: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Customer selector
                Row(
                  children: [
                    Text('Customer', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                    const Spacer(),
                    TextButton.icon(onPressed: _addCustomer, icon: const Icon(Icons.add, size: 16), label: const Text('New')),
                  ],
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: DropdownButton<CustomerModel>(
                      isExpanded: true,
                      value: _selectedCustomer,
                      hint: const Text('Select customer...'),
                      underline: const SizedBox(),
                      items: _customers.map((c) => DropdownMenuItem(
                            value: c,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if ((c.creditBalance ?? 0) > 0) ...[
                                  const SizedBox(width: 8),
                                  Text('Owes: ${_currency.format(c.creditBalance)}',
                                      style: const TextStyle(color: AppColors.error, fontSize: 11)),
                                ],
                              ],
                            ),
                          )).toList(),
                      onChanged: (c) => setState(() => _selectedCustomer = c),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Products
                Text('Items', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                ..._variants.map((v) {
                  final stock = _stock[v.id] ?? 0;
                  final qty = _cartQty[v.id] ?? 0;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxWidth < 380;
                          final controls = QuantityInputControl(
                            value: qty,
                            maxValue: stock,
                            decrementColor: AppColors.error,
                            incrementColor: AppColors.success,
                            onChanged: (value) => _setCartQty(v.id, value, stock),
                          );

                          final details = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                v.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                              ),
                              Text(_currency.format(v.currentPrice),
                                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                              Text('Stock: ${_fmt.format(stock)} bags',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: stock > 0 ? AppColors.success : AppColors.error,
                                  )),
                            ],
                          );

                          if (compact) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                details,
                                const SizedBox(height: 8),
                                Align(alignment: Alignment.centerRight, child: controls),
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(child: details),
                              controls,
                            ],
                          );
                        },
                      ),
                    ),
                  );
                }),

                const SizedBox(height: 16),
                AppTextField(
                  controller: _paidCtrl,
                  label: 'Amount Paid (UGX)',
                  prefixIcon: Icons.payments,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                const SizedBox(height: 16),
                AppButton(
                  label: _submitting ? 'Processing...' : 'Record Credit Sale',
                  onPressed: _submitting ? null : _recordCreditSale,
                  isLoading: _submitting,
                  isFullWidth: true,
                  icon: Icons.check_circle,
                  backgroundColor: AppColors.warning,
                ),
              ],
            ),
    );
  }
}
