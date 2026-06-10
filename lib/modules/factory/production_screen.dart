import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/models/production_model.dart';
import '../../core/models/product_model.dart';
import '../../core/repositories/production_repository.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_text_field.dart';

class ProductionScreen extends StatefulWidget {
  const ProductionScreen({super.key});
  @override
  State<ProductionScreen> createState() => _ProductionScreenState();
}

class _ProductionScreenState extends State<ProductionScreen> {
  final _productionRepo = ProductionRepository();
  final _productRepo = ProductRepository();
  final _syncService = SyncService();

  List<ProductVariantModel> _variants = [];
  List<ProductionBatchModel> _batches = [];
  final Map<String, TextEditingController> _qtyControllers = {};
  final _rawMaterialCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = true;
  bool _submitting = false;

  Future<void> _syncInBackground(String batchId) async {
    final synced = await _syncService.syncProductionNow(batchId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          synced
              ? 'Production sync completed and stock is updated.'
              : 'Production saved locally. Remote sync still pending.',
        ),
        backgroundColor: synced ? AppColors.success : AppColors.warning,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _rawMaterialCtrl.dispose();
    _notesCtrl.dispose();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final variants = await _productRepo.getAllVariants();
    final batches = await _productionRepo.getBatches();
    for (final v in variants) {
      _qtyControllers.putIfAbsent(v.id, () => TextEditingController());
    }
    if (mounted) {
      setState(() {
        _variants = variants;
        _batches = batches;
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final items = <ProductionBatchItemModel>[];
    for (final v in _variants) {
      final txt = _qtyControllers[v.id]?.text.trim() ?? '';
      if (txt.isNotEmpty) {
        final qty = double.tryParse(txt);
        if (qty != null && qty > 0) {
          items.add(ProductionBatchItemModel(
            id: '',
            batchId: '',
            productVariantId: v.id,
            quantity: qty,
            variantLabel: v.label,
          ));
        }
      }
    }

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter at least one product quantity'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;
    setState(() => _submitting = true);

    try {
      final batch = await _productionRepo.recordBatch(
        rawMaterialUsedKg: double.parse(_rawMaterialCtrl.text.trim()),
        recordedBy: user.id,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        items: items,
      );

      _rawMaterialCtrl.clear();
      _notesCtrl.clear();
      for (final c in _qtyControllers.values) {
        c.clear();
      }

      await _load();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Production batch recorded. Syncing in background...'),
            backgroundColor: AppColors.success,
          ),
        );
        unawaited(_syncInBackground(batch.id));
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
      title: 'Production',
      showBack: true,
      onRefresh: _load,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Record Production Batch',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppTextField(
                            controller: _rawMaterialCtrl,
                            label: 'Raw Material Used (kg) *',
                            prefixIcon: Icons.grass,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) {
                              if (v == null || v.isEmpty) return 'Required';
                              if (double.tryParse(v) == null || double.parse(v) <= 0) return 'Enter valid kg';
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          Text('Output Quantities',
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 8),
                          ..._variants.map((v) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: AppTextField(
                                  controller: _qtyControllers[v.id]!,
                                  label: v.label,
                                  hint: '0',
                                  prefixIcon: Icons.inventory_2_outlined,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                ),
                              )),
                          const SizedBox(height: 8),
                          AppTextField(
                            controller: _notesCtrl,
                            label: 'Notes (optional)',
                            prefixIcon: Icons.notes,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 16),
                          AppButton(
                            label: 'Record Batch',
                            onPressed: _submitting ? null : _submit,
                            isLoading: _submitting,
                            isFullWidth: true,
                            icon: Icons.add,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text('Batch History',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                if (_batches.isEmpty)
                  const Center(
                      child: Padding(
                          padding: EdgeInsets.all(32),
                          child: Text('No batches recorded yet.', style: TextStyle(color: AppColors.grey500))))
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _batches.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) => _BatchTile(batch: _batches[i]),
                  ),
              ],
            ),
    );
  }
}

class _BatchTile extends StatelessWidget {
  final ProductionBatchModel batch;
  const _BatchTile({required this.batch});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: AppColors.primarySurface,
        child: Icon(Icons.factory, color: AppColors.primary, size: 20),
      ),
      title: Text(batch.batchNumber, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      subtitle: Text(
        'Raw: ${NumberFormat('#,##0').format(batch.rawMaterialUsedKg)} kg  '
        '• Flour: ${NumberFormat('#,##0').format(batch.totalFlourKg ?? 0)} bags  '
        '• Bran: ${NumberFormat('#,##0').format(batch.totalBranKg ?? 0)} kg',
        style: const TextStyle(fontSize: 11),
      ),
      trailing: Text(DateFormat('dd MMM').format(batch.createdAt),
          style: const TextStyle(fontSize: 11, color: AppColors.grey500)),
    );
  }
}