import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../core/models/outlet_model.dart';
import '../../core/repositories/outlet_repository.dart';
import '../../core/repositories/sale_repository.dart';
import '../../core/repositories/raw_material_repository.dart';
import '../../core/repositories/inventory_repository.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/stat_card.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with SingleTickerProviderStateMixin {
  final _saleRepo = SaleRepository();
  final _rawRepo = RawMaterialRepository();
  final _inventoryRepo = InventoryRepository();
  final _productRepo = ProductRepository();
  final _outletRepo = OutletRepository();

  late TabController _tabController;
  DateTime _from = DateTime.now().subtract(const Duration(days: 30));
  DateTime _to = DateTime.now();

  double _totalSales = 0;
  double _factorySales = 0;
  double _outletSales = 0;
  double _rawMaterial = 0;
  Map<String, double> _factoryStock = {};
  Map<String, String> _variantLabels = {};
  Map<String, Map<String, double>> _outletStocksById = {};
  List<OutletModel> _enabledOutlets = [];
  String? _selectedOutletId;
  List<_OutletPerformance> _outletPerformance = [];
  _OutletSort _outletSort = _OutletSort.salesDesc;
  bool _loading = true;
  final _currency = NumberFormat('#,##0 UGX');
  final _fmt = NumberFormat('#,##0');

  int _statsGridColumns(double width) => width < 420 ? 1 : 2;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final totalFuture = _saleRepo.getTotalSalesAmount(from: _from, to: _to);
    final factoryFuture = _saleRepo.getTotalSalesAmount(locationType: AppConstants.locationFactory, from: _from, to: _to);
    final outletFuture = _saleRepo.getTotalSalesAmount(
      locationType: AppConstants.locationOutlet,
      locationId: _selectedOutletId,
      from: _from,
      to: _to,
    );
    final rawFuture = _rawRepo.getTotalRawMaterialKg(from: _from, to: _to);
    final stockFuture = _inventoryRepo.getStockSnapshot(locationType: AppConstants.locationFactory);
    final outletsFuture = _outletRepo.getAllOutlets();
    final variantsFuture = _productRepo.getAllVariants();

    final total = await totalFuture;
    final factory = await factoryFuture;
    final outlet = await outletFuture;
    final raw = await rawFuture;
    final stock = await stockFuture;
    final outlets = await outletsFuture;
    final variants = await variantsFuture;
    final enabledOutletIds = outlets.map((item) => item.id).toSet();
    if (_selectedOutletId != null && !enabledOutletIds.contains(_selectedOutletId)) {
      _selectedOutletId = null;
    }
    final scopedOutlets = _selectedOutletId == null
      ? outlets
      : outlets.where((item) => item.id == _selectedOutletId).toList();
    final variantLabels = {for (final v in variants) v.id: v.label};

    final outletStocksById = <String, Map<String, double>>{};
    final performance = await Future.wait(
      scopedOutlets.map((item) async {
        final outletStock = await _inventoryRepo.getStockSnapshot(
          locationType: AppConstants.locationOutlet,
          locationId: item.id,
        );
        outletStocksById[item.id] = outletStock;
        final outletSalesTotal = await _saleRepo.getTotalSalesAmount(
          locationType: AppConstants.locationOutlet,
          locationId: item.id,
          from: _from,
          to: _to,
        );
        final stockUnits = outletStock.values.fold<double>(0, (sum, qty) => sum + qty);
        final stockedVariants = outletStock.values.where((qty) => qty > 0).length;
        return _OutletPerformance(
          outlet: item,
          stockUnits: stockUnits,
          stockedVariants: stockedVariants,
          salesAmount: outletSalesTotal,
        );
      }),
    );

    if (mounted) {
      setState(() {
        _totalSales = _selectedOutletId == null ? total : (factory + outlet);
        _factorySales = factory;
        _outletSales = outlet;
        _rawMaterial = raw;
        _factoryStock = stock;
        _variantLabels = variantLabels;
        _outletStocksById = outletStocksById;
        _enabledOutlets = outlets;
        _outletPerformance = performance;
        _loading = false;
      });
    }
  }

  List<_OutletPerformance> get _sortedOutletPerformance {
    final items = List<_OutletPerformance>.from(_outletPerformance);
    switch (_outletSort) {
      case _OutletSort.stockDesc:
        items.sort((a, b) => b.stockUnits.compareTo(a.stockUnits));
      case _OutletSort.salesDesc:
        items.sort((a, b) => b.salesAmount.compareTo(a.salesAmount));
      case _OutletSort.nameAsc:
        items.sort((a, b) => a.outlet.name.compareTo(b.outlet.name));
    }
    return items;
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _from, end: _to),
    );
    if (picked != null) {
      setState(() { _from = picked.start; _to = picked.end; });
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Reports',
      showBack: true,
      showHeaderSection: false,
      enableScroll: false,
      fixedBodyPadding: EdgeInsets.zero,
      extraActions: [
        IconButton(icon: const Icon(Icons.date_range), onPressed: _pickDateRange, tooltip: 'Pick date range'),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Date range chip
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _pickDateRange,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.primarySurface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.primary.withAlpha(77)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.date_range, color: AppColors.primary, size: 16),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${DateFormat('dd MMM').format(_from)} - ${DateFormat('dd MMM yyyy').format(_to)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.grey300),
                        ),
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
                    ],
                  ),
                ),
                TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabs: const [Tab(text: 'Sales'), Tab(text: 'Stock'), Tab(text: 'Raw Material'), Tab(text: 'Outlets')],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [_salesTab(), _stockTab(), _rawMaterialTab(), _outletsTab()],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _salesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = _statsGridColumns(constraints.maxWidth);
              return GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: columns == 1 ? 2.4 : 1.4,
                children: [
                  StatCard(title: 'Total Sales', value: _currency.format(_totalSales), icon: Icons.payments, color: AppColors.success),
                  StatCard(title: 'Factory Sales', value: _currency.format(_factorySales), icon: Icons.factory, color: AppColors.primary),
                  StatCard(title: 'Outlet Sales', value: _currency.format(_outletSales), icon: Icons.storefront, color: AppColors.info),
                  StatCard(
                    title: 'Outlet Share',
                    value: _totalSales > 0 ? '${(_outletSales / _totalSales * 100).toStringAsFixed(1)}%' : '0%',
                    icon: Icons.pie_chart,
                    color: AppColors.accent,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          if (_totalSales > 0) ...[
            const Text('Sales Breakdown', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: PieChart(
                PieChartData(
                  sections: [
                    PieChartSectionData(
                      value: _factorySales,
                      title: 'Factory\n${(_factorySales / _totalSales * 100).toStringAsFixed(0)}%',
                      color: AppColors.primary,
                      radius: 80,
                      titleStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    PieChartSectionData(
                      value: _outletSales,
                      title: 'Outlets\n${(_outletSales / _totalSales * 100).toStringAsFixed(0)}%',
                      color: AppColors.info,
                      radius: 80,
                      titleStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stockTab() {
    final factoryEntries = _factoryStock.entries.toList()
      ..sort((a, b) => (_variantLabels[a.key] ?? a.key).compareTo(_variantLabels[b.key] ?? b.key));
    final outletItems = _sortedOutletPerformance;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Factory Stock (Current)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 12),
          if (factoryEntries.isEmpty)
            const Center(child: Text('No stock data.', style: TextStyle(color: AppColors.grey500)))
          else
            ...factoryEntries.map((e) {
              final isLow = e.value < 10;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.inventory_2, color: isLow ? AppColors.error : AppColors.primary),
                  title: Text(
                    _variantLabels[e.key] ?? e.key,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  trailing: Text(
                    _fmt.format(e.value),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: isLow ? AppColors.error : AppColors.primary,
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 16),
          const Text('Outlet Stock', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          if (outletItems.isEmpty)
            const Text('No outlet stock records.', style: TextStyle(color: AppColors.grey500))
          else
            ...outletItems.map((item) {
              final outletStock = _outletStocksById[item.outlet.id] ?? const <String, double>{};
              final rows = outletStock.entries.toList()
                ..sort((a, b) => (_variantLabels[a.key] ?? a.key).compareTo(_variantLabels[b.key] ?? b.key));
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.outlet.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      if (rows.isEmpty)
                        const Text('No stock records for this outlet.', style: TextStyle(color: AppColors.grey500))
                      else
                        ...rows.map(
                          (e) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _variantLabels[e.key] ?? e.key,
                                    style: const TextStyle(fontWeight: FontWeight.w500),
                                  ),
                                ),
                                Text(_fmt.format(e.value), style: const TextStyle(fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _rawMaterialTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.success, AppColors.primaryDark]),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Raw Material Received', style: TextStyle(color: Colors.white.withAlpha(204))),
                const SizedBox(height: 4),
                Text('${_fmt.format(_rawMaterial)} kg',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 32)),
                Text(
                  '${DateFormat('dd MMM').format(_from)} – ${DateFormat('dd MMM yyyy').format(_to)}',
                  style: TextStyle(color: Colors.white.withAlpha(179), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _outletsTab() {
    final outlets = _sortedOutletPerformance;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Outlet Performance',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              DropdownButton<_OutletSort>(
                value: _outletSort,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _outletSort = value);
                },
                items: const [
                  DropdownMenuItem(value: _OutletSort.salesDesc, child: Text('Sort by Sales')),
                  DropdownMenuItem(value: _OutletSort.stockDesc, child: Text('Sort by Stock')),
                  DropdownMenuItem(value: _OutletSort.nameAsc, child: Text('Sort by Name')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _selectedOutletId == null
                ? 'View all enabled outlets and compare current stock against sales for the selected period.'
                : 'Showing analytics for the selected outlet only.',
            style: const TextStyle(color: AppColors.grey600),
          ),
          const SizedBox(height: 16),
          if (outlets.isEmpty)
            const Center(child: Text('No outlets available.', style: TextStyle(color: AppColors.grey500)))
          else
            ...outlets.map((item) {
              final stockLow = item.stockUnits < 10;
              final highlightColor = item.salesAmount > 0 ? AppColors.info : AppColors.grey500;
              final outletStock = _outletStocksById[item.outlet.id] ?? const <String, double>{};
              final stockRows = outletStock.entries.where((e) => e.value != 0).toList()
                ..sort((a, b) => (_variantLabels[a.key] ?? a.key).compareTo(_variantLabels[b.key] ?? b.key));
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: highlightColor.withAlpha(26),
                            child: Icon(Icons.storefront, color: highlightColor),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.outlet.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                Text(item.outlet.location, style: const TextStyle(color: AppColors.grey600)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: item.outlet.isActive ? AppColors.success.withAlpha(20) : AppColors.grey300,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              item.outlet.isActive ? 'ACTIVE' : 'INACTIVE',
                              style: TextStyle(
                                color: item.outlet.isActive ? AppColors.success : AppColors.grey700,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _OutletMetricTile(
                              label: 'Sales',
                              value: _currency.format(item.salesAmount),
                              icon: Icons.payments,
                              color: AppColors.info,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _OutletMetricTile(
                              label: 'Stock',
                              value: '${_fmt.format(item.stockUnits)} units',
                              icon: Icons.inventory_2,
                              color: stockLow ? AppColors.warning : AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${item.stockedVariants} stocked variants in this outlet',
                        style: const TextStyle(color: AppColors.grey700),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Stock Records',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      if (stockRows.isEmpty)
                        const Text('No stock records.', style: TextStyle(color: AppColors.grey500))
                      else
                        ...stockRows.map(
                          (e) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _variantLabels[e.key] ?? e.key,
                                    style: const TextStyle(color: AppColors.grey700),
                                  ),
                                ),
                                Text(
                                  _fmt.format(e.value),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

enum _OutletSort { salesDesc, stockDesc, nameAsc }

class _OutletPerformance {
  final OutletModel outlet;
  final double stockUnits;
  final int stockedVariants;
  final double salesAmount;

  const _OutletPerformance({
    required this.outlet,
    required this.stockUnits,
    required this.stockedVariants,
    required this.salesAmount,
  });
}

class _OutletMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _OutletMetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withAlpha(18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(40)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: AppColors.grey600, fontSize: 12)),
                const SizedBox(height: 2),
                Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}