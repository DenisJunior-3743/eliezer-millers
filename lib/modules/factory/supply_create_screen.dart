import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/models/outlet_model.dart';
import '../../core/models/product_model.dart';
import '../../core/models/supply_model.dart';
import '../../core/repositories/outlet_repository.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/repositories/supply_repository.dart';
import '../../core/repositories/inventory_repository.dart';
import '../../core/services/sync_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_text_field.dart';
import '../shared/widgets/dialog_layout.dart';

class SupplyCreateScreen extends StatefulWidget {
  const SupplyCreateScreen({super.key});
  @override
  State<SupplyCreateScreen> createState() => _SupplyCreateScreenState();
}

class _SupplyCreateScreenState extends State<SupplyCreateScreen> {
  final _outletRepo = OutletRepository();
  final _productRepo = ProductRepository();
  final _supplyRepo = SupplyRepository();
  final _inventoryRepo = InventoryRepository();
  final _syncService = SyncService();

  List<OutletModel> _outlets = [];
  List<ProductVariantModel> _variants = [];
  Map<String, double> _factoryStock = {};
  OutletModel? _selectedOutlet;
  final Map<String, TextEditingController> _qtyControllers = {};
  final _notesCtrl = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  final _fmt = NumberFormat('#,##0');

  bool _isFactoryOutlet(OutletModel outlet) {
    final marker = AppConstants.locationFactory.toLowerCase();
    final name = outlet.name.toLowerCase();
    final location = outlet.location.toLowerCase();
    final id = outlet.id.toLowerCase();
    return name == marker ||
        name.contains(marker) ||
        location == marker ||
        location.contains(marker) ||
        id.contains(marker);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final outlets = await _outletRepo.getAllOutlets();
    final deliverableOutlets = outlets.where((outlet) => !_isFactoryOutlet(outlet)).toList();
    final variants = await _productRepo.getVariantsForProduct('prod_flour'); // Supply only flour
    final stock = await _inventoryRepo.getStockSnapshot(locationType: AppConstants.locationFactory);
    for (final v in variants) {
      _qtyControllers.putIfAbsent(v.id, () => TextEditingController());
    }
    if (mounted) {
      setState(() {
        _outlets = deliverableOutlets;
        _variants = variants;
        _factoryStock = stock;
        if (_selectedOutlet != null && !_outlets.any((outlet) => outlet.id == _selectedOutlet!.id)) {
          _selectedOutlet = null;
        }
        _loading = false;
      });
    }
  }

  Future<void> _dispatch() async {
    if (_selectedOutlet == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select an outlet'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final items = <SupplyItemModel>[];
    for (final v in _variants) {
      final txt = _qtyControllers[v.id]?.text.trim() ?? '';
      if (txt.isNotEmpty) {
        final qty = double.tryParse(txt);
        if (qty != null && qty > 0) {
          final avail = _factoryStock[v.id] ?? 0;
          if (qty > avail) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Not enough ${v.label} in stock. Available: ${_fmt.format(avail)}'),
                backgroundColor: AppColors.error,
              ),
            );
            return;
          }
          items.add(SupplyItemModel(
            id: '',
            supplyId: '',
            productVariantId: v.id,
            quantity: qty,
            variantLabel: v.label,
          ));
        }
      }
    }

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter quantities to dispatch'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: const Text('Confirm Dispatch'),
        content: dialogWideContent(
          context,
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Outlet: ${_selectedOutlet!.name}'),
              const SizedBox(height: 8),
              ...items.map((i) => Text('• ${i.variantLabel}: ${_fmt.format(i.quantity)} bags')),
            ],
          ),
          maxWidth: 700,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Dispatch')),
        ],
      ),
    );

    if (confirm != true) return;
    if (!mounted) return;

    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;
    setState(() => _submitting = true);

    try {
      final supply = await _supplyRepo.createSupply(
        outletId: _selectedOutlet!.id,
        dispatchedBy: user.id,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        items: items,
      );

      final supplySynced = await _syncService.syncSupplyNow(supply.id);

      for (final c in _qtyControllers.values) {
        c.clear();
      }
      _notesCtrl.clear();
      setState(() => _selectedOutlet = null);

      await _load();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              supplySynced
                  ? 'Supply dispatched and synced. Outlet can receive it now.'
                  : 'Supply dispatched locally. Will sync when internet is stable.',
            ),
            backgroundColor: supplySynced ? AppColors.success : AppColors.warning,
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
      title: 'Create Supply',
      showBack: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Outlet selector
                Text('Select Outlet', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: DropdownButtonFormField<OutletModel>(
                      initialValue: _selectedOutlet,
                      hint: const Text('Choose outlet...'),
                      decoration: const InputDecoration(border: InputBorder.none),
                      items: _outlets.map((o) => DropdownMenuItem(value: o, child: Text(o.name))).toList(),
                      onChanged: (o) => setState(() => _selectedOutlet = o),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Quantities
                Text('Flour Quantities to Dispatch',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: _variants.map((v) {
                        final stock = _factoryStock[v.id] ?? 0;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: AppTextField(
                            controller: _qtyControllers[v.id]!,
                            label: '${v.label} (Available: ${_fmt.format(stock)})',
                            hint: '0',
                            prefixIcon: Icons.inventory_2_outlined,
                            keyboardType: TextInputType.number,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _notesCtrl,
                  label: 'Dispatch Notes (optional)',
                  prefixIcon: Icons.notes,
                  maxLines: 2,
                ),
                const SizedBox(height: 24),
                AppButton(
                  label: 'Dispatch Supply',
                  onPressed: _submitting ? null : _dispatch,
                  isLoading: _submitting,
                  isFullWidth: true,
                  icon: Icons.local_shipping,
                  backgroundColor: AppColors.info,
                ),
              ],
            ),
    );
  }
}