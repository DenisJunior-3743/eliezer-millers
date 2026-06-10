import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/models/customer_model.dart';
import '../../core/repositories/customer_repository.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_text_field.dart';

class CreditPaymentScreen extends StatefulWidget {
  const CreditPaymentScreen({super.key});
  @override
  State<CreditPaymentScreen> createState() => _CreditPaymentScreenState();
}

class _CreditPaymentScreenState extends State<CreditPaymentScreen> {
  final _customerRepo = CustomerRepository();
  List<CustomerModel> _customers = [];
  CustomerModel? _selected;
  Future<List<Map<String, dynamic>>>? _paymentHistoryFuture;
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  final _currency = NumberFormat('#,##0 UGX');

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _notesCtrl.dispose();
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
    final isFactoryContext = user.isFactory && !user.isOutlet;
    final customers = await _customerRepo.getCustomers(
      outletId: isFactoryContext ? null : user.outletId,
      factoryOnly: isFactoryContext,
    );
    final withBalance = customers.where((c) => (c.creditBalance ?? 0) > 0).toList();
    if (mounted) setState(() { _customers = withBalance; _loading = false; });
  }

  Future<void> _pay() async {
    if (_selected == null) return;
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount'), backgroundColor: AppColors.error),
      );
      return;
    }
    if (amount > (_selected!.creditBalance ?? 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Amount exceeds outstanding balance'), backgroundColor: AppColors.error),
      );
      return;
    }

    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Session expired. Please sign in again.'), backgroundColor: AppColors.error),
      );
      return;
    }
    final user = authState.user;
    setState(() => _submitting = true);

    try {
      await _customerRepo.recordCreditPayment(
        customerId: _selected!.id,
        amount: amount,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        recordedBy: user.id,
      );
      _amountCtrl.clear();
      _notesCtrl.clear();
      await _load();
      setState(() => _selected = null);
      _paymentHistoryFuture = null;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment of ${_currency.format(amount)} recorded ✓'), backgroundColor: AppColors.success),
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
      title: 'Credit Payments',
      showBack: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Customers with Balance',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                if (_customers.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('No outstanding balances 🎉', style: TextStyle(color: AppColors.grey500)),
                    ),
                  )
                else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: DropdownButton<CustomerModel>(
                        isExpanded: true,
                        underline: const SizedBox(),
                        value: _selected,
                        hint: const Text('Select customer...'),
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
                                  const SizedBox(width: 8),
                                  Text(_currency.format(c.creditBalance ?? 0),
                                      style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold, fontSize: 13)),
                                ],
                              ),
                            )).toList(),
                        onChanged: (c) => setState(() {
                          _selected = c;
                          _paymentHistoryFuture = c == null ? null : _customerRepo.getCreditPayments(c.id);
                        }),
                      ),
                    ),
                  ),
                  if (_selected != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.error.withAlpha(13),
                        border: Border.all(color: AppColors.error.withAlpha(51)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text('Outstanding Balance', style: TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          const SizedBox(width: 8),
                          Text(_currency.format(_selected!.creditBalance ?? 0),
                              style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.bold, fontSize: 18)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _amountCtrl,
                      label: 'Payment Amount *',
                      prefixIcon: Icons.payments,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _notesCtrl,
                      label: 'Notes (optional)',
                      prefixIcon: Icons.notes,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 16),
                    Text('Payment History',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: _paymentHistoryFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: LinearProgressIndicator(minHeight: 2),
                          );
                        }

                        final history = snapshot.data ?? const <Map<String, dynamic>>[];
                        if (history.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Text('No credit payment history for this customer yet.',
                                style: TextStyle(color: AppColors.grey500)),
                          );
                        }

                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.grey50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.grey200),
                          ),
                          child: Column(
                            children: history.take(10).map((entry) {
                              final amount = (entry['amount'] as num?)?.toDouble() ?? 0;
                              final createdAtRaw = (entry['created_at'] ?? DateTime.now().toIso8601String()).toString();
                              final createdAt = DateTime.tryParse(createdAtRaw) ?? DateTime.now();
                              final notes = (entry['notes'] ?? '').toString().trim();
                              final recordedBy = (entry['recorded_by_name'] ?? 'Unknown User').toString();

                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            DateFormat('dd MMM yyyy, HH:mm').format(createdAt),
                                            style: const TextStyle(fontWeight: FontWeight.w600),
                                          ),
                                          Text(
                                            'By: $recordedBy',
                                            style: const TextStyle(fontSize: 12, color: AppColors.grey600),
                                          ),
                                          if (notes.isNotEmpty)
                                            Text(
                                              notes,
                                              style: const TextStyle(fontSize: 12, color: AppColors.grey700),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _currency.format(amount),
                                      style: const TextStyle(
                                        color: AppColors.success,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    AppButton(
                      label: 'Record Payment',
                      onPressed: _submitting ? null : _pay,
                      isLoading: _submitting,
                      isFullWidth: true,
                      icon: Icons.check,
                      backgroundColor: AppColors.success,
                    ),
                  ],
                ],
              ],
            ),
    );
  }
}