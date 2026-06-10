import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/models/product_model.dart';
import '../../core/models/sale_model.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/repositories/sale_repository.dart';
import '../../core/repositories/inventory_repository.dart';
import '../../core/services/sync_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_text_field.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/dialog_layout.dart';
import '../shared/widgets/quantity_input_control.dart';

class FactorySalesScreen extends StatefulWidget {
  const FactorySalesScreen({super.key});
  @override
  State<FactorySalesScreen> createState() => _FactorySalesScreenState();
}

class _FactorySalesScreenState extends State<FactorySalesScreen>
    with SingleTickerProviderStateMixin {
  final _productRepo = ProductRepository();
  final _saleRepo = SaleRepository();
  final _inventoryRepo = InventoryRepository();
  final _syncService = SyncService();

  late TabController _tabController;
  List<ProductVariantModel> _variants = [];
  List<SaleModel> _sales = [];
  Map<String, double> _stock = {};

  // Cart
  final Map<String, double> _cartQty = {};
  String _saleType = AppConstants.saleRetail;
  final _paidCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  final _currency = NumberFormat('#,##0 UGX');
  final _fmt = NumberFormat('#,##0');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _paidCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final variants = await _productRepo.getAllVariants();
    final sales = await _saleRepo.getSales(locationType: AppConstants.locationFactory);
    final stock = await _inventoryRepo.getStockSnapshot(locationType: AppConstants.locationFactory);
    if (mounted) {
      setState(() {
        _variants = variants;
        _sales = sales;
        _stock = stock;
        _loading = false;
      });
    }
  }

  double get _cartTotal {
    double total = 0;
    for (final v in _variants) {
      final qty = _cartQty[v.id] ?? 0;
      if (qty > 0) total += qty * v.currentPrice;
    }
    return total;
  }

  List<SaleItemModel> get _cartItems {
    final items = <SaleItemModel>[];
    for (final v in _variants) {
      final qty = _cartQty[v.id] ?? 0;
      if (qty > 0) {
        items.add(SaleItemModel(
          id: '',
          saleId: '',
          productVariantId: v.id,
          quantity: qty,
          unitPrice: v.currentPrice,
          subtotal: qty * v.currentPrice,
          variantLabel: v.label,
        ));
      }
    }
    return items;
  }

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

  Future<void> _recordSale() async {
    final items = _cartItems;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add items to cart'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final paid = double.tryParse(_paidCtrl.text.trim()) ?? _cartTotal;
    if (paid < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid amount paid'), backgroundColor: AppColors.error),
      );
      return;
    }

    // Check stock
    for (final item in items) {
      final available = _stock[item.productVariantId] ?? 0;
      if (item.quantity > available) {
        final v = _variants.firstWhere((v) => v.id == item.productVariantId);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Insufficient stock for ${v.label}. Available: ${_fmt.format(available)}'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: const Text('Confirm Sale'),
        content: dialogWideContent(
          context,
          Text('Total: ${_currency.format(_cartTotal)}\nPaid: ${_currency.format(paid)}'),
          maxWidth: 620,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm')),
        ],
      ),
    );

    if (confirm != true) return;
    if (!mounted) return;

    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;
    setState(() => _submitting = true);

    try {
      final sale = await _saleRepo.recordSale(
        locationType: AppConstants.locationFactory,
        locationId: null,
        saleType: _saleType,
        amountPaid: paid,
        servedBy: user.id,
        items: items,
      );

      final saleSynced = await _syncService.syncSaleNow(sale.id);

      _cartQty.clear();
      _paidCtrl.clear();
      await _load();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saleSynced
                  ? 'Sale recorded and synced. Change: ${_currency.format(paid - _cartTotal < 0 ? 0 : paid - _cartTotal)}'
                  : 'Sale recorded locally. Will sync when internet is stable.',
            ),
            backgroundColor: saleSynced ? AppColors.success : AppColors.warning,
          ),
        );
        _tabController.animateTo(1);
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
      title: 'Factory Sales',
      showBack: true,
      enableScroll: false,
      extraActions: [
        if (_cartItems.isNotEmpty)
          Stack(
            children: [
              IconButton(icon: const Icon(Icons.shopping_cart), onPressed: _showCart),
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle),
                  child: Text('${_cartItems.length}',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                TabBar(
                  controller: _tabController,
                  tabs: const [Tab(text: 'New Sale'), Tab(text: 'History')],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [_buildSaleTab(), _buildHistoryTab()],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSaleTab() {
    return Column(
      children: [
        // Sale type selector
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              const Text('Sale Type:', style: TextStyle(fontWeight: FontWeight.w600)),
              ChoiceChip(
                label: const Text('Retail'),
                selected: _saleType == AppConstants.saleRetail,
                onSelected: (_) => setState(() => _saleType = AppConstants.saleRetail),
              ),
              ChoiceChip(
                label: const Text('Wholesale'),
                selected: _saleType == AppConstants.saleWholesale,
                onSelected: (_) => setState(() => _saleType = AppConstants.saleWholesale),
              ),
            ],
          ),
        ),
        // Product list
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _variants.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (_, i) {
              final v = _variants[i];
              final stock = _stock[v.id] ?? 0;
              final inCart = _cartQty[v.id] ?? 0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 380;
                    final controls = QuantityInputControl(
                      value: inCart,
                      maxValue: stock,
                      decrementColor: AppColors.error,
                      incrementColor: AppColors.primary,
                      onChanged: (value) => _setCartQty(v.id, value, stock),
                    );

                    final details = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                          '${_currency.format(v.currentPrice)} • Stock: ${_fmt.format(stock)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: stock <= 0 ? AppColors.error : AppColors.grey500,
                          ),
                        ),
                      ],
                    );

                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          details,
                          const SizedBox(height: 6),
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
              );
            },
          ),
        ),
        // Cart summary bar
        if (_cartItems.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              boxShadow: [BoxShadow(color: Colors.black.withAlpha(26), blurRadius: 8, offset: const Offset(0, -2))],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total: ${_currency.format(_cartTotal)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text('${_cartItems.length} item(s)', style: const TextStyle(color: AppColors.grey500, fontSize: 12)),
                    ],
                  ),
                ),
                AppButton(label: 'Checkout', onPressed: _showCart, icon: Icons.payment),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHistoryTab() {
    if (_sales.isEmpty) {
      return const Center(child: Text('No sales recorded yet.', style: TextStyle(color: AppColors.grey500)));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _sales.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        final sale = _sales[i];
        return ListTile(
          leading: const CircleAvatar(
            backgroundColor: AppColors.primarySurface,
            child: Icon(Icons.receipt_long, color: AppColors.primary, size: 18),
          ),
          title: Text(_currency.format(sale.totalAmount),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            '${sale.saleType.toUpperCase()} • ${DateFormat('dd MMM yyyy, HH:mm').format(sale.createdAt)}',
            style: const TextStyle(fontSize: 11),
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: sale.balance > 0 ? AppColors.warning.withAlpha(26) : AppColors.success.withAlpha(26),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              sale.balance > 0 ? 'Balance: ${_currency.format(sale.balance)}' : 'Paid',
              style: TextStyle(
                fontSize: 10,
                color: sale.balance > 0 ? AppColors.warning : AppColors.success,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      },
    );
  }

  void _showCart() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 16, left: 16, right: 16, top: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 16),
              const Text('Cart', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              ..._cartItems.map((item) => ListTile(
                    dense: true,
                  title: Text(item.variantLabel ?? 'Product item'),
                    trailing: Text('${_fmt.format(item.quantity)} × ${_currency.format(item.unitPrice)} = ${_currency.format(item.subtotal)}',
                        style: const TextStyle(fontSize: 12)),
                  )),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(_currency.format(_cartTotal), style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                ],
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _paidCtrl,
                label: 'Amount Paid (leave empty = exact)',
                prefixIcon: Icons.payments,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Record Sale',
                onPressed: _submitting
                    ? null
                    : () {
                        Navigator.pop(context);
                        _recordSale();
                      },
                isLoading: _submitting,
                isFullWidth: true,
                icon: Icons.check,
              ),
            ],
          ),
        ),
      ),
    );
  }
}