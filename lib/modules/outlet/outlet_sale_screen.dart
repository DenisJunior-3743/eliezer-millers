import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/constants/app_constants.dart';
import '../../core/database/database_helper.dart';
import '../../core/models/customer_model.dart';
import '../../core/models/inventory_movement_model.dart';
import '../../core/models/product_model.dart';
import '../../core/models/sale_model.dart';
import '../../core/models/user_model.dart';
import '../../core/repositories/customer_repository.dart';
import '../../core/repositories/inventory_repository.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/repositories/sale_repository.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/quantity_input_control.dart';
import '../shared/widgets/screen_header_section.dart';

enum OutletSaleMode { cash, credit, grant }

class OutletSaleScreen extends StatefulWidget {
  final OutletSaleMode initialMode;

  const OutletSaleScreen({
    super.key,
    this.initialMode = OutletSaleMode.cash,
  });

  @override
  State<OutletSaleScreen> createState() => _OutletSaleScreenState();
}

class _OutletSaleScreenState extends State<OutletSaleScreen> {
  final _productRepo = ProductRepository();
  final _saleRepo = SaleRepository();
  final _inventoryRepo = InventoryRepository();
  final _customerRepo = CustomerRepository();
  final _syncService = SyncService();
  final _db = DatabaseHelper();
  final _uuid = const Uuid();

  List<ProductVariantModel> _variants = [];
  List<CustomerModel> _customers = [];
  Map<String, double> _stock = {};
  final Map<String, double> _cartQty = {};
  late OutletSaleMode _saleMode;

  bool _loading = true;
  bool _submitting = false;
  final _currency = NumberFormat('#,##0 UGX');
  final _fmt = NumberFormat('#,##0');

  bool _isMaizeBranName(String value) {
    final text = value.toLowerCase().trim();
    return text.contains('maize bran') || text == 'maizebran';
  }

  bool _isFactorySalesContext(UserModel user) {
    return user.isFactory && !user.isOutlet;
  }

  String _salesLocationType(UserModel user) {
    return _isFactorySalesContext(user) ? AppConstants.locationFactory : AppConstants.locationOutlet;
  }

  String? _salesLocationId(UserModel user) {
    return _isFactorySalesContext(user) ? null : user.outletId;
  }

  @override
  void initState() {
    super.initState();
    _saleMode = widget.initialMode;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = _authenticatedUser();
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final isFactoryContext = _isFactorySalesContext(user);
    if (!isFactoryContext && user.outletId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final customers = await _customerRepo.getCustomers(
      outletId: isFactoryContext ? null : user.outletId,
      factoryOnly: isFactoryContext,
    );
    final products = await _productRepo.getAllProducts(withVariants: false);
    final maizeBranProductIds = products
      .where((product) => _isMaizeBranName(product.name))
      .map((product) => product.id)
      .toSet();
    final allVariants = await _productRepo.getAllVariants();
    final variants = isFactoryContext
        ? allVariants
        : allVariants
            .where((variant) => !maizeBranProductIds.contains(variant.productId))
            .toList();
    final stock = await _inventoryRepo.getStockSnapshot(
      locationType: _salesLocationType(user),
      locationId: _salesLocationId(user),
    );

    variants.sort((a, b) {
      final aSize = a.sizeKg ?? double.infinity;
      final bSize = b.sizeKg ?? double.infinity;
      if (aSize == bSize) return a.label.compareTo(b.label);
      return aSize.compareTo(bSize);
    });

    if (mounted) {
      setState(() {
        _customers = customers;
        _variants = variants;
        _stock = stock;
        _loading = false;
      });
    }
  }

  UserModel? _authenticatedUser() {
    final authState = context.read<AuthBloc>().state;
    return authState is AuthAuthenticated ? authState.user : null;
  }

  double get _cartTotal => _variants.fold(0.0, (sum, variant) {
        final qty = _cartQty[variant.id] ?? 0;
        return sum + (qty * variant.currentPrice);
      });

  List<SaleItemModel> get _cartItems => _variants
      .where((variant) => (_cartQty[variant.id] ?? 0) > 0)
      .map(
        (variant) => SaleItemModel(
          id: '',
          saleId: '',
          productVariantId: variant.id,
          quantity: _cartQty[variant.id]!,
          unitPrice: variant.currentPrice,
          subtotal: _cartQty[variant.id]! * variant.currentPrice,
          variantLabel: variant.label,
        ),
      )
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

  String? _stockValidationMessage() {
    for (final entry in _cartQty.entries) {
      String label = 'Selected item';
      for (final variant in _variants) {
        if (variant.id == entry.key) {
          label = variant.label;
          break;
        }
      }
      final requested = entry.value;
      final available = _stock[entry.key] ?? 0;
      if (requested > available) {
        return 'Quantity for $label is above available stock. Requested ${_fmt.format(requested)}, available ${_fmt.format(available)}.';
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (_cartItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter at least one quantity'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final stockIssue = _stockValidationMessage();
    if (stockIssue != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(stockIssue), backgroundColor: AppColors.error),
      );
      return;
    }

    switch (_saleMode) {
      case OutletSaleMode.cash:
        await _recordCashSale();
        break;
      case OutletSaleMode.credit:
        await _recordCreditSale();
        break;
      case OutletSaleMode.grant:
        await _recordGrant();
        break;
    }
  }

  Future<void> _recordCashSale() async {
    final user = _authenticatedUser();
    if (user == null) {
      _showSessionError();
      return;
    }

    if (!_isFactorySalesContext(user) && user.outletId == null) {
      _showSessionError();
      return;
    }

    setState(() => _submitting = true);
    try {
      final sale = await _saleRepo.recordSale(
        items: _cartItems,
        locationType: _salesLocationType(user),
        locationId: _salesLocationId(user),
        saleType: AppConstants.saleRetail,
        servedBy: user.id,
        customerId: null,
        amountPaid: _cartTotal,
      );

      final saleSynced = await _syncService.syncSaleNow(sale.id);
      _clearCart();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saleSynced
                ? 'Cash sale recorded and synced successfully.'
                : 'Cash sale recorded locally. It will sync when internet is stable.',
          ),
          backgroundColor: saleSynced ? AppColors.success : AppColors.warning,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _recordCreditSale() async {
    final user = _authenticatedUser();
    if (user == null) {
      _showSessionError();
      return;
    }

    if (!_isFactorySalesContext(user) && user.outletId == null) {
      _showSessionError();
      return;
    }

    final details = await _showCreditDetailsDialog();
    if (details == null) return;

    setState(() => _submitting = true);
    try {
      final customer = details.customer ??
          await _customerRepo.createCustomer(
            name: details.customerName!,
            phone: details.customerPhone,
            outletId: _isFactorySalesContext(user) ? null : user.outletId,
          );

      final sale = await _saleRepo.recordSale(
        items: _cartItems,
        locationType: _salesLocationType(user),
        locationId: _salesLocationId(user),
        saleType: AppConstants.saleCredit,
        servedBy: user.id,
        customerId: customer.id,
        amountPaid: details.amountPaid,
      );

      final saleSynced = await _syncService.syncSaleNow(sale.id);
      _clearCart();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saleSynced
                ? 'Credit sale recorded. Balance is ${_currency.format(_cartTotal - details.amountPaid)}.'
                : 'Credit sale recorded locally. It will sync when internet is stable.',
          ),
          backgroundColor: saleSynced ? AppColors.success : AppColors.warning,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _recordGrant() async {
    final user = _authenticatedUser();
    if (user == null) {
      _showSessionError();
      return;
    }

    if (!_isFactorySalesContext(user) && user.outletId == null) {
      _showSessionError();
      return;
    }

    final locationType = _salesLocationType(user);
    final locationId = _salesLocationId(user);

    final details = await _showGrantDetailsDialog();
    if (details == null) return;

    setState(() => _submitting = true);
    try {
      final now = DateTime.now();
      final nowIso = now.toIso8601String();
      await _db.transaction((txn) async {
        for (final item in _cartItems) {
          await txn.insert('grants', {
            'id': _uuid.v4(),
            'product_variant_id': item.productVariantId,
            'quantity': item.quantity,
            'recipient': details.recipient,
            'reason': details.reason,
            'location_type': locationType,
            'location_id': locationId,
            'granted_by': user.id,
            'created_at': nowIso,
            'last_updated_at': nowIso,
            'is_synced': 0,
          });
          await txn.insert(
            'inventory_movements',
            InventoryMovementModel(
              id: _uuid.v4(),
              productVariantId: item.productVariantId,
              locationType: locationType,
              locationId: locationId,
              movementType: AppConstants.movementGrant,
              quantity: -item.quantity,
              referenceType: 'grant',
              createdBy: user.id,
              createdAt: now,
            ).toMap(),
          );
        }
      });

      await _syncService.syncAll();
      _clearCart();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Free grant recorded successfully.'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<_CreditDetails?> _showCreditDetailsDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final paidCtrl = TextEditingController(text: '0');
    final searchCtrl = TextEditingController();
    CustomerModel? selectedCustomer;
    Future<List<Map<String, dynamic>>>? paymentHistoryFuture;

    final result = await showDialog<_CreditDetails>(
      context: context,
      useRootNavigator: false,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final query = searchCtrl.text.trim().toLowerCase();
            final filteredCustomers = query.isEmpty
                ? _customers
                : _customers.where((customer) {
                    final nameMatch = customer.name.toLowerCase().contains(query);
                    final phoneMatch = (customer.phone ?? '').toLowerCase().contains(query);
                    return nameMatch || phoneMatch;
                  }).toList();

            return AlertDialog(
              title: const Text('Credit Sale Details'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_customers.isNotEmpty) ...[
                      TextField(
                        controller: searchCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Search customer',
                          hintText: 'Name or phone',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.search),
                        ),
                        onChanged: (_) => setModalState(() {}),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<CustomerModel?>(
                        initialValue: selectedCustomer,
                        decoration: const InputDecoration(
                          labelText: 'Existing customer',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem<CustomerModel?>(
                            value: null,
                            child: Text('Create new customer'),
                          ),
                          ...filteredCustomers.map(
                            (customer) => DropdownMenuItem<CustomerModel?>(
                              value: customer,
                              child: Text(customer.name),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setModalState(() {
                            selectedCustomer = value;
                            paymentHistoryFuture = value == null
                                ? null
                                : _customerRepo.getCreditPayments(value.id);
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (selectedCustomer == null) ...[
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Customer name *',
                          border: OutlineInputBorder(),
                        ),
                        textCapitalization: TextCapitalization.words,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: phoneCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Phone (optional)',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 12),
                    ] else if ((selectedCustomer?.creditBalance ?? 0) > 0) ...[
                      Text(
                        'Current balance: ${_currency.format(selectedCustomer!.creditBalance ?? 0)}',
                        style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      if (paymentHistoryFuture != null)
                        FutureBuilder<List<Map<String, dynamic>>>(
                          future: paymentHistoryFuture,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const Padding(
                                padding: EdgeInsets.only(bottom: 12),
                                child: LinearProgressIndicator(minHeight: 2),
                              );
                            }
                            final history = snapshot.data ?? const <Map<String, dynamic>>[];
                            if (history.isEmpty) {
                              return const Padding(
                                padding: EdgeInsets.only(bottom: 12),
                                child: Text('No previous credit payments found.', style: TextStyle(color: AppColors.grey500)),
                              );
                            }

                            final recent = history.take(3).toList();
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Recent credit payment history', style: TextStyle(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 6),
                                  ...recent.map(
                                    (entry) => Text(
                                      '${DateFormat('dd MMM').format(DateTime.parse((entry['created_at'] ?? DateTime.now().toIso8601String()).toString()))}: '
                                      '${_currency.format((entry['amount'] as num?)?.toDouble() ?? 0)}',
                                      style: const TextStyle(color: AppColors.grey600, fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                    ],
                    TextField(
                      controller: paidCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Amount paid so far',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Sale total: ${_currency.format(_cartTotal)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final amountPaid = double.tryParse(paidCtrl.text.trim()) ?? 0;
                    if (amountPaid < 0 || amountPaid > _cartTotal) {
                      return;
                    }
                    if (selectedCustomer == null && nameCtrl.text.trim().isEmpty) {
                      return;
                    }
                    Navigator.pop(
                      context,
                      _CreditDetails(
                        customer: selectedCustomer,
                        customerName: selectedCustomer == null ? nameCtrl.text.trim() : null,
                        customerPhone: selectedCustomer == null && phoneCtrl.text.trim().isNotEmpty
                            ? phoneCtrl.text.trim()
                            : null,
                        amountPaid: amountPaid,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.warning),
                  child: const Text('Continue'),
                ),
              ],
            );
          },
        );
      },
    );

    return result;
  }

  Future<_GrantDetails?> _showGrantDetailsDialog() async {
    final recipientCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();

    final result = await showDialog<_GrantDetails>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Free Grant Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: recipientCtrl,
                decoration: const InputDecoration(
                  labelText: 'Recipient name (optional)',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Reason (optional)',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.sentences,
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              Text(
                'Grant value: ${_currency.format(_cartTotal)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(
              context,
              _GrantDetails(
                recipient: recipientCtrl.text.trim().isEmpty ? null : recipientCtrl.text.trim(),
                reason: reasonCtrl.text.trim().isEmpty ? null : reasonCtrl.text.trim(),
              ),
            ),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent),
            child: const Text('Confirm Grant'),
          ),
        ],
      ),
    );

    return result;
  }

  void _clearCart() {
    if (!mounted) return;
    setState(_cartQty.clear);
  }

  void _showSessionError() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Session expired. Please sign in again.'),
        backgroundColor: AppColors.error,
      ),
    );
  }

  Color get _modeColor {
    switch (_saleMode) {
      case OutletSaleMode.cash:
        return AppColors.success;
      case OutletSaleMode.credit:
        return AppColors.warning;
      case OutletSaleMode.grant:
        return AppColors.accent;
    }
  }

  String get _actionLabel {
    switch (_saleMode) {
      case OutletSaleMode.cash:
        return 'Record Cash Sale';
      case OutletSaleMode.credit:
        return 'Record Credit Sale';
      case OutletSaleMode.grant:
        return 'Record Free Grant';
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _authenticatedUser();
    final isFactoryContext = user != null && _isFactorySalesContext(user);

    return AppScreenWrapper(
      title: isFactoryContext ? 'Factory' : 'Outlet',
      showBack: true,
      showHeaderSection: false,
      enableScroll: false,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ScreenHeaderSection(
                    logoSize: 96,
                    padding: EdgeInsets.all(16),
                    margin: EdgeInsets.only(bottom: 12),
                  ),
                  _buildSaleTypeCard(context),
                  const SizedBox(height: 12),
                  ..._variants.map(
                    (variant) {
                      final stock = _stock[variant.id] ?? 0;
                      final qty = _cartQty[variant.id] ?? 0;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                variant.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _currency.format(variant.currentPrice),
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Stock: ${_fmt.format(stock)} bags',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: stock > 0 ? AppColors.success : AppColors.error,
                                ),
                              ),
                              const SizedBox(height: 10),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    QuantityInputControl(
                                      value: qty,
                                      maxValue: stock,
                                      decrementColor: AppColors.error,
                                      incrementColor: AppColors.success,
                                      fieldWidth: 110,
                                      onChanged: (value) => _setCartQty(variant.id, value, stock),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Enter bags',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.grey600),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildSubmitCard(),
                ],
              ),
            ),
    );
  }

  Widget _buildSaleTypeCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _modeColor.withAlpha(18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _modeColor.withAlpha(46)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 230),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sale Type',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _modeChip(OutletSaleMode.cash, 'Cash'),
                  _modeChip(OutletSaleMode.credit, 'Credit'),
                  _modeChip(OutletSaleMode.grant, 'Free Grant'),
                  ActionChip(
                    label: const Text('Credit Payments'),
                    avatar: const Icon(Icons.payments_outlined, size: 16),
                    onPressed: () {
                      final user = _authenticatedUser();
                      final route = (user != null && _isFactorySalesContext(user))
                          ? '/factory/credit-payment'
                          : '/outlet/credit-payment';
                      context.push(route);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _saleMode == OutletSaleMode.credit
                          ? 'Credit will ask for customer details and the amount paid so far.'
                          : _saleMode == OutletSaleMode.grant
                              ? 'Free grant removes stock without cash received.'
                              : 'Cash sale records full payment immediately.',
                      style: const TextStyle(color: AppColors.grey600),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _currency.format(_cartTotal),
                    style: TextStyle(
                      color: _modeColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubmitCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _saleMode == OutletSaleMode.grant ? 'Grant Value' : 'Total',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              Text(
                _currency.format(_cartTotal),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _modeColor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppButton(
            label: _submitting ? 'Processing...' : _actionLabel,
            onPressed: _submitting ? null : _submit,
            icon: _saleMode == OutletSaleMode.grant ? Icons.card_giftcard : Icons.check_circle,
            backgroundColor: _modeColor,
            isFullWidth: true,
          ),
        ],
      ),
    );
  }

  Widget _modeChip(OutletSaleMode mode, String label) {
    final selected = _saleMode == mode;
    final chipColor = selected
        ? (mode == OutletSaleMode.cash
            ? AppColors.success
            : mode == OutletSaleMode.credit
                ? AppColors.warning
                : AppColors.accent)
        : AppColors.grey300;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: chipColor.withAlpha(32),
      onSelected: (_) => setState(() => _saleMode = mode),
      labelStyle: TextStyle(
        color: selected ? chipColor : AppColors.grey700,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(color: chipColor.withAlpha(160)),
    );
  }
}

class _CreditDetails {
  final CustomerModel? customer;
  final String? customerName;
  final String? customerPhone;
  final double amountPaid;

  const _CreditDetails({
    required this.customer,
    required this.customerName,
    required this.customerPhone,
    required this.amountPaid,
  });
}

class _GrantDetails {
  final String? recipient;
  final String? reason;

  const _GrantDetails({
    required this.recipient,
    required this.reason,
  });
}