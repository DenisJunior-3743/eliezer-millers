import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/models/product_model.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/repositories/inventory_repository.dart';
import '../../core/models/inventory_movement_model.dart';
import '../../core/database/database_helper.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_text_field.dart';
import '../shared/widgets/dialog_layout.dart';

class GrantScreen extends StatefulWidget {
  const GrantScreen({super.key});
  @override
  State<GrantScreen> createState() => _GrantScreenState();
}

class _GrantScreenState extends State<GrantScreen> {
  final _productRepo = ProductRepository();
  final _inventoryRepo = InventoryRepository();
  final _db = DatabaseHelper();
  final _uuid = const Uuid();

  List<ProductVariantModel> _variants = [];
  Map<String, double> _stock = {};
  ProductVariantModel? _selected;
  final _qtyCtrl = TextEditingController();
  final _recipientCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  final _fmt = NumberFormat('#,##0');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _recipientCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;
    final variants = await _productRepo.getAllVariants();
    final stock = await _inventoryRepo.getStockSnapshot(
      locationType: user.isFactory ? AppConstants.locationFactory : AppConstants.locationOutlet,
      locationId: user.outletId,
    );
    if (mounted) setState(() { _variants = variants; _stock = stock; _loading = false; });
  }

  Future<void> _grant() async {
    if (_selected == null) return;
    final qty = double.tryParse(_qtyCtrl.text.trim());
    if (qty == null || qty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid quantity'), backgroundColor: AppColors.error),
      );
      return;
    }

    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;
    final locationType = user.isFactory ? AppConstants.locationFactory : AppConstants.locationOutlet;
    final avail = _stock[_selected!.id] ?? 0;

    if (qty > avail) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Only ${_fmt.format(avail)} available'), backgroundColor: AppColors.error),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: const Text('Confirm Free Grant'),
        content: dialogWideContent(
          context,
          Text('Grant ${_fmt.format(qty)} of ${_selected!.label} to ${_recipientCtrl.text.trim().isEmpty ? "N/A" : _recipientCtrl.text.trim()}?'),
          maxWidth: 620,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent),
            child: const Text('Grant'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _submitting = true);

    try {
      final now = DateTime.now();
      await _db.transaction((txn) async {
        await txn.insert('grants', {
          'id': _uuid.v4(),
          'product_variant_id': _selected!.id,
          'quantity': qty,
          'recipient': _recipientCtrl.text.trim().isEmpty ? null : _recipientCtrl.text.trim(),
          'reason': _reasonCtrl.text.trim().isEmpty ? null : _reasonCtrl.text.trim(),
          'location_type': locationType,
          'location_id': user.outletId,
          'granted_by': user.id,
          'created_at': now.toIso8601String(),
          'last_updated_at': now.toIso8601String(),
          'is_synced': 0,
        });
        await txn.insert('inventory_movements', InventoryMovementModel(
          id: _uuid.v4(),
          productVariantId: _selected!.id,
          locationType: locationType,
          locationId: user.outletId,
          movementType: AppConstants.movementGrant,
          quantity: -qty,
          referenceType: 'grant',
          createdBy: user.id,
          createdAt: now,
        ).toMap());
      });

      _qtyCtrl.clear();
      _recipientCtrl.clear();
      _reasonCtrl.clear();
      setState(() => _selected = null);
      await _load();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Grant recorded ✓'), backgroundColor: AppColors.success),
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
      title: 'Free Grants',
      showBack: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Record Free Grant', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        DropdownButtonFormField<ProductVariantModel>(
                          initialValue: _selected,
                          decoration: const InputDecoration(labelText: 'Product', border: OutlineInputBorder(), prefixIcon: Icon(Icons.inventory_2)),
                          items: _variants.map((v) {
                            final stock = _stock[v.id] ?? 0;
                            return DropdownMenuItem(value: v, child: Text('${v.label} (${_fmt.format(stock)} avail.)'));
                          }).toList(),
                          onChanged: (v) => setState(() => _selected = v),
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _qtyCtrl,
                          label: 'Quantity *',
                          prefixIcon: Icons.numbers,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _recipientCtrl,
                          label: 'Recipient Name (optional)',
                          prefixIcon: Icons.person_outline,
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _reasonCtrl,
                          label: 'Reason (optional)',
                          prefixIcon: Icons.notes,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 16),
                        AppButton(
                          label: 'Record Grant',
                          onPressed: _submitting ? null : _grant,
                          isLoading: _submitting,
                          isFullWidth: true,
                          icon: Icons.card_giftcard,
                          backgroundColor: AppColors.accent,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}