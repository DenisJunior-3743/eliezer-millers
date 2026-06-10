import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/models/raw_material_model.dart';
import '../../core/repositories/raw_material_repository.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/app_text_field.dart';
import '../shared/widgets/app_button.dart';

class RawMaterialScreen extends StatefulWidget {
  const RawMaterialScreen({super.key});
  @override
  State<RawMaterialScreen> createState() => _RawMaterialScreenState();
}

class _RawMaterialScreenState extends State<RawMaterialScreen> {
  final _repo = RawMaterialRepository();
  final _syncService = SyncService();
  final _formKey = GlobalKey<FormState>();
  final _supplierCtrl = TextEditingController();
  final _plateCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  List<RawMaterialModel> _records = [];
  bool _loading = false;
  bool _submitting = false;
  double _totalToday = 0;

  Future<void> _syncInBackground() async {
    final synced = await _syncService.syncRawMaterialNow();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          synced
              ? 'Raw material sync completed.'
              : 'Raw material saved locally. Remote sync still pending.',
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
    _supplierCtrl.dispose();
    _plateCtrl.dispose();
    _qtyCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final records = await _repo.getStock();
    final total = await _repo.getTotalRawMaterialKg(from: start, to: today);
    if (mounted) {
      setState(() {
        _records = records;
        _totalToday = total;
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;

    setState(() => _submitting = true);
    try {
      await _repo.recordStock(
        supplierName: _supplierCtrl.text.trim().isEmpty ? null : _supplierCtrl.text.trim(),
        vehiclePlate: _plateCtrl.text.trim().isEmpty ? null : _plateCtrl.text.trim().toUpperCase(),
        quantityKg: double.parse(_qtyCtrl.text.trim()),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        recordedBy: user.id,
      );
      _supplierCtrl.clear();
      _plateCtrl.clear();
      _qtyCtrl.clear();
      _notesCtrl.clear();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Raw material recorded. Syncing in background...'),
            backgroundColor: AppColors.success,
          ),
        );
        unawaited(_syncInBackground());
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
      title: 'Raw Materials',
      showBack: true,
      onRefresh: _load,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Summary card
                _SummaryCard(totalToday: _totalToday),
                const SizedBox(height: 20),

                // Entry Form
                Text('Record New Stock',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          AppTextField(
                            controller: _supplierCtrl,
                            label: 'Supplier Name (optional)',
                            prefixIcon: Icons.person_outline,
                            textCapitalization: TextCapitalization.words,
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _plateCtrl,
                            label: 'Vehicle Plate (optional)',
                            prefixIcon: Icons.local_shipping_outlined,
                            textCapitalization: TextCapitalization.characters,
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _qtyCtrl,
                            label: 'Quantity (kg) *',
                            prefixIcon: Icons.scale,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) {
                              if (v == null || v.isEmpty) return 'Quantity is required';
                              final n = double.tryParse(v);
                              if (n == null || n <= 0) return 'Enter a valid quantity';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _notesCtrl,
                            label: 'Notes (optional)',
                            prefixIcon: Icons.notes,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 16),
                          AppButton(
                            label: 'Record Stock',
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

                // History
                Text('History',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                if (_records.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('No records yet.', style: TextStyle(color: AppColors.grey500)),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _records.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) => _RecordTile(record: _records[i]),
                  ),
              ],
            ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final double totalToday;
  const _SummaryCard({required this.totalToday});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.grass, color: AppColors.white, size: 40),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Today\'s Raw Material',
                  style: TextStyle(color: AppColors.white.withAlpha(204), fontSize: 13)),
              Text(
                '${NumberFormat('#,##0').format(totalToday)} kg',
                style: const TextStyle(
                    color: AppColors.white, fontSize: 28, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  final RawMaterialModel record;
  const _RecordTile({required this.record});

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd MMM yyyy, HH:mm');
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: AppColors.primarySurface,
        child: Icon(Icons.grass, color: AppColors.primary, size: 20),
      ),
      title: Text('${NumberFormat('#,##0').format(record.quantityKg)} kg',
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        [
          if (record.supplierName != null) record.supplierName!,
          if (record.vehiclePlate != null) record.vehiclePlate!,
          fmt.format(record.createdAt),
        ].join(' • '),
        style: const TextStyle(fontSize: 12),
      ),
      trailing: record.notes != null
          ? Tooltip(message: record.notes!, child: const Icon(Icons.info_outline, size: 16, color: AppColors.grey500))
          : null,
    );
  }
}