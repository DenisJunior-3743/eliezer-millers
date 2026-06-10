import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/outlet_model.dart';
import '../../core/models/supply_model.dart';
import '../../core/repositories/outlet_repository.dart';
import '../../core/repositories/supply_repository.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';

class SupplyHistoryScreen extends StatefulWidget {
  const SupplyHistoryScreen({super.key});
  @override
  State<SupplyHistoryScreen> createState() => _SupplyHistoryScreenState();
}

class _SupplyHistoryScreenState extends State<SupplyHistoryScreen> {
  final _repo = SupplyRepository();
  final _outletRepo = OutletRepository();
  List<OutletModel> _enabledOutlets = [];
  String? _selectedOutletId;
  List<SupplyModel> _supplies = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final outlets = await _outletRepo.getAllOutlets();
    if (_selectedOutletId != null && !outlets.any((item) => item.id == _selectedOutletId)) {
      _selectedOutletId = null;
    }
    final supplies = await _repo.getSupplies(outletId: _selectedOutletId);
    if (mounted) {
      setState(() {
        _enabledOutlets = outlets;
        _supplies = supplies;
        _loading = false;
      });
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case AppConstants.supplyConfirmed: return AppColors.success;
      case AppConstants.supplyDispatched: return AppColors.info;
      case AppConstants.supplyDelivered: return AppColors.warning;
      default: return AppColors.grey500;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Supply History',
      showBack: true,
      onRefresh: _load,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        isExpanded: true,
                        value: _selectedOutletId,
                        hint: const Text('Filter by outlet'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All enabled outlets'),
                          ),
                          ..._enabledOutlets.map(
                            (item) => DropdownMenuItem<String?>(
                              value: item.id,
                              child: Text(item.name),
                            ),
                          ),
                        ],
                        onChanged: (value) async {
                          setState(() => _selectedOutletId = value);
                          await _load();
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (_supplies.isEmpty)
                  const Expanded(
                    child: Center(child: Text('No supplies yet.', style: TextStyle(color: AppColors.grey500))),
                  )
                else
                  Expanded(
                    child: ListView.separated(
                      itemCount: _supplies.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final s = _supplies[i];
                        return ListTile(
                          onTap: () => _showDetail(s),
                          leading: CircleAvatar(
                            backgroundColor: _statusColor(s.status).withAlpha(26),
                            child: Icon(Icons.local_shipping, color: _statusColor(s.status), size: 20),
                          ),
                          title: Text(s.outletName ?? 'Outlet', style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            DateFormat('dd MMM yyyy, HH:mm').format(s.createdAt),
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _statusColor(s.status).withAlpha(26),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              s.status.toUpperCase(),
                              style: TextStyle(color: _statusColor(s.status), fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
    );
  }

  void _showDetail(SupplyModel supply) async {
    final items = await _repo.getSupplyItems(supply.id);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.grey300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            Text('Supply to ${supply.outletName ?? 'Outlet'}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text('Status: ${supply.status.toUpperCase()}',
                style: TextStyle(color: _statusColor(supply.status), fontWeight: FontWeight.w600)),
            const Divider(height: 20),
            ...items.map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(item.variantLabel ?? 'Product item'),
                      Text('${NumberFormat('#,##0').format(item.quantity)} bags',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                )),
            if (supply.dispatchNotes != null) ...[
              const Divider(height: 20),
              Text('Notes: ${supply.dispatchNotes}', style: const TextStyle(color: AppColors.grey500, fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }
}