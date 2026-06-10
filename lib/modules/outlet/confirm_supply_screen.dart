import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/models/supply_model.dart';
import '../../core/repositories/supply_repository.dart';
import '../../core/services/sync_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/dialog_layout.dart';

class ConfirmSupplyScreen extends StatefulWidget {
  const ConfirmSupplyScreen({super.key});
  @override
  State<ConfirmSupplyScreen> createState() => _ConfirmSupplyScreenState();
}

class _ConfirmSupplyScreenState extends State<ConfirmSupplyScreen> {
  final _repo = SupplyRepository();
  final _syncService = SyncService();
  List<SupplyModel> _pending = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;
    final supplies = await _repo.getSupplies(
      outletId: user.outletId,
      status: AppConstants.supplyDispatched,
    );
    if (mounted) setState(() { _pending = supplies; _loading = false; });
  }

  Future<void> _confirm(SupplyModel supply) async {
    final notesCtrl = TextEditingController();
    final items = await _repo.getSupplyItems(supply.id);
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: const Text('Confirm Delivery'),
        content: dialogWideContent(
          context,
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Verify items received:', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              ...items.map((item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(item.variantLabel ?? ''),
                        Text('${NumberFormat('#,##0').format(item.quantity)} bags',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  )),
              const SizedBox(height: 12),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(labelText: 'Notes (optional)', border: OutlineInputBorder()),
                maxLines: 2,
              ),
            ],
          ),
          maxWidth: 760,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
            child: const Text('Confirm Received'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    if (!mounted) return;

    final user = (context.read<AuthBloc>().state as AuthAuthenticated).user;
    try {
      await _repo.confirmSupply(
        supplyId: supply.id,
        confirmedBy: user.id,
        notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
      );
      final supplySynced = await _syncService.syncSupplyNow(supply.id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              supplySynced
                  ? 'Supply confirmed and synced. Stock updated.'
                  : 'Supply confirmed locally. Will sync when internet is stable.',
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
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Confirm Supply',
      showBack: true,
      onRefresh: _load,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _pending.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_outline, size: 80, color: AppColors.success),
                      const SizedBox(height: 16),
                      const Text('No pending deliveries', style: TextStyle(color: AppColors.grey500, fontSize: 16)),
                      const SizedBox(height: 8),
                      TextButton(onPressed: _load, child: const Text('Refresh')),
                    ],
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _pending.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final s = _pending[i];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        leading: const CircleAvatar(
                          backgroundColor: AppColors.primarySurface,
                          child: Icon(Icons.local_shipping, color: AppColors.primary),
                        ),
                        title: const Text('Supply from Factory',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(DateFormat('dd MMM yyyy, HH:mm').format(s.createdAt),
                                style: const TextStyle(fontSize: 11)),
                            if (s.dispatchNotes != null)
                              Text('Note: ${s.dispatchNotes}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.grey500)),
                          ],
                        ),
                        trailing: AppButton(
                          label: 'Confirm',
                          onPressed: () => _confirm(s),
                          icon: Icons.check,
                          backgroundColor: AppColors.success,
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}