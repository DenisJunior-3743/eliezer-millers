import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/database/database_helper.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/constants/app_constants.dart';
import '../../core/models/outlet_model.dart';
import '../../core/models/product_model.dart';
import '../../core/theme/app_colors.dart';
import '../../core/repositories/inventory_repository.dart';
import '../../core/models/sale_model.dart';
import '../../core/models/supply_model.dart';
import '../../core/models/user_model.dart';
import '../../core/repositories/outlet_repository.dart';
import '../../core/repositories/product_repository.dart';
import '../../core/repositories/production_repository.dart';
import '../../core/repositories/raw_material_repository.dart';
import '../../core/repositories/sale_repository.dart';
import '../../core/repositories/supply_repository.dart';
import '../../core/services/sync_service.dart';
import '../shared/widgets/app_screen_wrapper.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _db = DatabaseHelper();
  final _inventory = InventoryRepository();
  final _productRepo = ProductRepository();
  final _productionRepo = ProductionRepository();
  final _rawRepo = RawMaterialRepository();
  final _saleRepo = SaleRepository();
  final _supplyRepo = SupplyRepository();
  final _outletRepo = OutletRepository();
  final _fmt = NumberFormat('#,##0', 'en_US');
  final _currency = NumberFormat('#,##0 UGX', 'en_US');

  Map<String, String> _variantLabels = {};
  OutletModel? _currentOutlet;
  List<ProductVariantModel> _outletVariants = [];
  Map<String, double> _outletStock = {};
  List<_OutletSaleHistoryRow> _outletHistoryRows = [];
  List<_OutletSnapshot> _outletSnapshots = [];
  List<_VariantSalesBreakdown> _salesByVariant = [];
  double _todaySalesTotal = 0;
  double _todayCashSales = 0;
  double _todayCreditSales = 0;
  double _todayCreditOutstanding = 0;
  double _todayGrantTotal = 0;
  double _todayGrantQty = 0;
  double _totalRawMaterialKg = 0;
  int _pendingSupplies = 0;
  int _outletSuppliesToday = 0;
  int _outletRestockedToday = 0;
  bool _loading = true;

  bool _isSameDay(DateTime? value, DateTime day) {
    if (value == null) return false;
    return value.year == day.year && value.month == day.month && value.day == day.day;
  }

  bool _isFactoryOutlet(_OutletSnapshot outlet) {
    final byId = outlet.id.toLowerCase() == AppConstants.locationFactory;
    final byName = outlet.name.toLowerCase().contains('factory');
    return byId || byName;
  }

  bool _isMaizeBranLabel(String label) {
    final normalized = label.toLowerCase().trim();
    return normalized.contains('maize bran') || normalized == 'maizebran';
  }

  int _summaryGridColumns(double width) {
    if (width < 820) return 1;
    return 2;
  }

  int _moduleGridColumns(double width) {
    if (width < 380) return 2;
    if (width < 760) return 3;
    return 4;
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _navigateAndRefresh(BuildContext context, String route) async {
    await context.push(route);
    if (!mounted) return;
    await _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);

    final authState = context.read<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    if (user == null) {
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }

    if (user.isOutlet) {
      await _loadOutletData(user);
      return;
    }

    if (user.isFactory && !user.isManagerOrAdmin) {
      await _loadFactoryData(user);
      return;
    }

    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    final variantsFuture = _productRepo.getAllVariants();
    final outletsFuture = _outletRepo.getAllOutlets();
    final salesFuture = _saleRepo.getSales(
      from: startOfDay,
      to: today,
      limit: 1000,
      offset: 0,
    );
    final rawTotalAllFuture = _rawRepo.getTotalRawMaterialKg();
    final suppliesFuture = _supplyRepo.getSupplies(
      status: AppConstants.supplyDispatched,
      limit: 1000,
      offset: 0,
    );

    final variants = await variantsFuture;
    final outlets = await outletsFuture;
    final sales = await salesFuture;
    final rawTotalAll = await rawTotalAllFuture;
    final supplies = await suppliesFuture;

    final outletSnapshots = await Future.wait(
      outlets.map((outlet) async {
        final isFactoryOutlet =
            outlet.id.toLowerCase() == AppConstants.locationFactory ||
            outlet.name.toLowerCase().contains('factory');

        final salesLocationType =
            isFactoryOutlet ? AppConstants.locationFactory : AppConstants.locationOutlet;
        final salesLocationId = isFactoryOutlet ? null : outlet.id;

        final outletSales = await _saleRepo.getTotalSalesAmount(
          locationType: salesLocationType,
          locationId: salesLocationId,
          from: startOfDay,
          to: today,
        );
        final outletStock = await _inventory.getStockSnapshot(
          locationType: salesLocationType,
          locationId: salesLocationId,
        );
        final outletSupplies = await _supplyRepo.getSupplies(
          outletId: isFactoryOutlet ? null : outlet.id,
          limit: 1000,
          offset: 0,
        );

        final pendingRestock = outletSupplies.where((s) => s.status == AppConstants.supplyDispatched).length;
        final suppliesToday = outletSupplies.where((s) {
          final eventDate = s.dispatchedAt ?? s.createdAt;
          return _isSameDay(eventDate, today);
        }).length;
        final restockedToday = outletSupplies.where((s) {
          if (s.status != AppConstants.supplyConfirmed || s.confirmedAt == null) return false;
          final d = s.confirmedAt!;
          return d.year == today.year && d.month == today.month && d.day == today.day;
        }).length;
        final totalStockUnits = outletStock.values.fold<double>(0, (sum, qty) => sum + qty);

        return _OutletSnapshot(
          id: outlet.id,
          name: outlet.name,
          location: outlet.location,
          salesToday: outletSales,
          currentStockUnits: totalStockUnits,
          pendingRestock: pendingRestock,
          suppliesToday: suppliesToday,
          restockedToday: restockedToday,
        );
      }),
    );

    outletSnapshots.sort((a, b) => a.name.compareTo(b.name));

    final variantById = {for (final v in variants) v.id: v};
    final variantLabels = {for (final v in variants) v.id: v.label};
    final itemLists = await Future.wait(sales.map((sale) => _saleRepo.getSaleItems(sale.id)));

    final Map<String, _VariantSalesBreakdown> grouped = {};
    double cashTotal = 0;
    double creditTotal = 0;
    double creditOutstanding = 0;

    for (var i = 0; i < sales.length; i++) {
      final sale = sales[i];
      if (sale.isCredit) {
        creditTotal += sale.totalAmount;
        creditOutstanding += sale.balance;
      } else {
        cashTotal += sale.totalAmount;
      }

      for (final item in itemLists[i]) {
        final variant = variantById[item.productVariantId];
        final current = grouped[item.productVariantId] ?? _VariantSalesBreakdown(
          variantId: item.productVariantId,
          label: variant?.label ?? item.variantLabel ?? 'Product item',
          sizeKg: variant?.sizeKg,
          quantity: 0,
          amount: 0,
        );
        grouped[item.productVariantId] = current.copyWith(
          quantity: current.quantity + item.quantity,
          amount: current.amount + item.subtotal,
        );
      }
    }

    final salesByVariant = grouped.values.toList()
      ..sort((a, b) {
        final aSize = a.sizeKg ?? double.infinity;
        final bSize = b.sizeKg ?? double.infinity;
        if (aSize == bSize) return a.label.compareTo(b.label);
        return aSize.compareTo(bSize);
      });

    if (mounted) {
      setState(() {
        _currentOutlet = null;
        _outletVariants = [];
        _outletStock = {};
        _outletHistoryRows = [];
        _variantLabels = variantLabels;
        _outletSnapshots = outletSnapshots;
        _salesByVariant = salesByVariant;
        _todaySalesTotal = sales.fold(0.0, (sum, s) => sum + s.totalAmount);
        _todayCashSales = cashTotal;
        _todayCreditSales = creditTotal;
        _todayCreditOutstanding = creditOutstanding;
        _todayGrantTotal = 0;
        _todayGrantQty = 0;
        _totalRawMaterialKg = rawTotalAll;
        _pendingSupplies = supplies.length;
        _outletSuppliesToday = 0;
        _outletRestockedToday = 0;
        _loading = false;
      });
    }
  }

  Future<void> _loadFactoryData(UserModel user) async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);

    final variantsFuture = _productRepo.getAllVariants();
    final salesFuture = _saleRepo.getSales(
      locationType: AppConstants.locationFactory,
      locationId: null,
      from: startOfDay,
      to: today,
      limit: 1000,
      offset: 0,
    );
    final rawTotalFuture = _rawRepo.getTotalRawMaterialKg(from: startOfDay, to: today);
    final productionFuture = _productionRepo.getBatches(from: startOfDay, to: today, limit: 1000, offset: 0);
    final suppliesFuture = _supplyRepo.getSupplies(
      status: AppConstants.supplyDispatched,
      limit: 1000,
      offset: 0,
    );

    final variants = await variantsFuture;
    final sales = await salesFuture;
    final rawTotal = await rawTotalFuture;
    final productionBatches = await productionFuture;
    final supplies = await suppliesFuture;

    final creditOutstandingResult = await _db.rawQuery('''
      SELECT COALESCE(SUM(ca.balance), 0) AS total_balance
      FROM credit_accounts ca
      JOIN customers c ON ca.customer_id = c.id
      WHERE c.outlet_id IS NULL
    ''');
    final creditOutstanding = (creditOutstandingResult.first['total_balance'] as num?)?.toDouble() ?? 0;

    final variantById = {for (final v in variants) v.id: v};
    final variantLabels = {for (final v in variants) v.id: v.label};
    final itemLists = await Future.wait(sales.map((sale) => _saleRepo.getSaleItems(sale.id)));

    final grouped = <String, _VariantSalesBreakdown>{};
    final historyRows = <_OutletSaleHistoryRow>[];
    double cashTotal = 0;
    double creditTotal = 0;

    for (var i = 0; i < sales.length; i++) {
      final sale = sales[i];
      if (sale.isCredit) {
        creditTotal += sale.totalAmount;
      } else {
        cashTotal += sale.totalAmount;
      }

      for (final item in itemLists[i]) {
        final variant = variantById[item.productVariantId];
        final current = grouped[item.productVariantId] ?? _VariantSalesBreakdown(
          variantId: item.productVariantId,
          label: variant?.label ?? item.variantLabel ?? 'Product item',
          sizeKg: variant?.sizeKg,
          quantity: 0,
          amount: 0,
        );
        grouped[item.productVariantId] = current.copyWith(
          quantity: current.quantity + item.quantity,
          amount: current.amount + item.subtotal,
        );
        historyRows.add(
          _OutletSaleHistoryRow(
            variantLabel: variant?.label ?? item.variantLabel ?? 'Product item',
            quantity: item.quantity,
            recordedAt: sale.createdAt,
          ),
        );
      }
    }

    historyRows.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

    final salesByVariant = grouped.values.toList()
      ..sort((a, b) {
        final aSize = a.sizeKg ?? double.infinity;
        final bSize = b.sizeKg ?? double.infinity;
        if (aSize == bSize) return a.label.compareTo(b.label);
        return aSize.compareTo(bSize);
      });

    final sortedVariants = [...variants]
      ..sort((a, b) {
        final aSize = a.sizeKg ?? double.infinity;
        final bSize = b.sizeKg ?? double.infinity;
        if (aSize == bSize) return a.label.compareTo(b.label);
        return aSize.compareTo(bSize);
      });

    if (!mounted) return;
    setState(() {
      _currentOutlet = null;
      _outletVariants = sortedVariants;
      _outletStock = {};
      _outletHistoryRows = historyRows;
      _variantLabels = variantLabels;
      _outletSnapshots = [];
      _salesByVariant = salesByVariant;
      _todaySalesTotal = sales.fold(0.0, (sum, s) => sum + s.totalAmount);
      _todayCashSales = cashTotal;
      _todayCreditSales = creditTotal;
      _todayCreditOutstanding = creditOutstanding;
      _todayGrantTotal = 0;
      _todayGrantQty = 0;
      _totalRawMaterialKg = rawTotal;
      _pendingSupplies = supplies.length;
      _outletSuppliesToday = productionBatches.length;
      _outletRestockedToday = 0;
      _loading = false;
    });
  }

  Future<void> _loadOutletData(UserModel user) async {
    final today = DateTime.now();
    final startOfDay = DateTime(today.year, today.month, today.day);
    final outletId = user.outletId;

    final outletFuture = outletId == null ? Future.value(null) : _outletRepo.getOutletById(outletId);
    final productsFuture = _productRepo.getAllProducts(withVariants: false);
    final variantsFuture = _productRepo.getAllVariants();
    final salesFuture = outletId == null
        ? Future.value(<SaleModel>[])
        : _saleRepo.getSales(
            locationType: AppConstants.locationOutlet,
            locationId: outletId,
            from: startOfDay,
            to: today,
            limit: 1000,
            offset: 0,
          );
    final stockFuture = _inventory.getStockSnapshot(
      locationType: AppConstants.locationOutlet,
      locationId: outletId,
    );
    final suppliesFuture = outletId == null
        ? Future.value(<SupplyModel>[])
        : _supplyRepo.getSupplies(
            outletId: outletId,
            limit: 1000,
            offset: 0,
          );

    final outlet = await outletFuture;
    final products = await productsFuture;
    final variants = await variantsFuture;
    final sales = await salesFuture;
    final stock = await stockFuture;
    final supplies = await suppliesFuture;

    final maizeBranProductIds = products
      .where((product) => _isMaizeBranLabel(product.name))
      .map((product) => product.id)
      .toSet();

    final visibleVariants = variants
      .where((variant) => !maizeBranProductIds.contains(variant.productId))
      .toList();
    final visibleVariantIds = visibleVariants.map((variant) => variant.id).toSet();
    final variantById = {for (final v in visibleVariants) v.id: v};
    final variantLabels = {for (final v in visibleVariants) v.id: v.label};
    final itemLists = await Future.wait(sales.map((sale) => _saleRepo.getSaleItems(sale.id)));

    // Get actual credit outstanding from credit_accounts (accounts for payments)
    final creditOutstandingResult = outletId == null
        ? [{'total_balance': 0}]
        : await _db.rawQuery(
            '''
            SELECT COALESCE(SUM(ca.balance), 0) AS total_balance
            FROM credit_accounts ca
            JOIN customers c ON ca.customer_id = c.id
            WHERE c.outlet_id = ?
            ''',
            [outletId],
          );
    double creditOutstanding = (creditOutstandingResult.first['total_balance'] as num?)?.toDouble() ?? 0;

    final grouped = <String, _VariantSalesBreakdown>{};
    final historyRows = <_OutletSaleHistoryRow>[];
    double cashTotal = 0;
    double creditTotal = 0;

    for (var i = 0; i < sales.length; i++) {
      final sale = sales[i];
      if (sale.isCredit) {
        creditTotal += sale.totalAmount;
      } else {
        cashTotal += sale.totalAmount;
      }

      for (final item in itemLists[i]) {
        final itemLabel = item.variantLabel ?? '';
        final isHiddenBran = !visibleVariantIds.contains(item.productVariantId) && _isMaizeBranLabel(itemLabel);
        if (isHiddenBran) continue;

        final variant = variantById[item.productVariantId];
        final current = grouped[item.productVariantId] ?? _VariantSalesBreakdown(
          variantId: item.productVariantId,
          label: variant?.label ?? item.variantLabel ?? 'Product item',
          sizeKg: variant?.sizeKg,
          quantity: 0,
          amount: 0,
        );
        grouped[item.productVariantId] = current.copyWith(
          quantity: current.quantity + item.quantity,
          amount: current.amount + item.subtotal,
        );
        historyRows.add(
          _OutletSaleHistoryRow(
            variantLabel: variant?.label ?? item.variantLabel ?? 'Product item',
            quantity: item.quantity,
            recordedAt: sale.createdAt,
          ),
        );
      }
    }

    historyRows.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

    final salesByVariant = grouped.values.toList()
      ..sort((a, b) {
        final aSize = a.sizeKg ?? double.infinity;
        final bSize = b.sizeKg ?? double.infinity;
        if (aSize == bSize) return a.label.compareTo(b.label);
        return aSize.compareTo(bSize);
      });

    final grantSummary = outletId == null
        ? [
            {'qty': 0, 'total': 0}
          ]
        : await _db.rawQuery(
            '''
            SELECT
              COALESCE(SUM(g.quantity), 0) AS qty,
              COALESCE(SUM(g.quantity * pv.current_price), 0) AS total
            FROM grants g
            LEFT JOIN product_variants pv ON pv.id = g.product_variant_id
            WHERE g.location_type = ?
              AND g.location_id = ?
              AND g.created_at >= ?
              AND g.created_at <= ?
            ''',
            [
              AppConstants.locationOutlet,
              outletId,
              startOfDay.toIso8601String(),
              today.toIso8601String(),
            ],
          );

    final pendingRestock = supplies.where((s) => s.status == AppConstants.supplyDispatched).length;
    final suppliesToday = supplies.where((s) {
      final eventDate = s.dispatchedAt ?? s.createdAt;
      return _isSameDay(eventDate, today);
    }).length;
    final restockedToday = supplies.where((s) {
      if (s.status != AppConstants.supplyConfirmed || s.confirmedAt == null) return false;
      return _isSameDay(s.confirmedAt, today);
    }).length;

    final filteredStock = <String, double>{
      for (final entry in stock.entries)
        if (visibleVariantIds.contains(entry.key)) entry.key: entry.value,
    };

    final sortedVariants = [...visibleVariants]
      ..sort((a, b) {
        final aSize = a.sizeKg ?? double.infinity;
        final bSize = b.sizeKg ?? double.infinity;
        if (aSize == bSize) return a.label.compareTo(b.label);
        return aSize.compareTo(bSize);
      });

    if (!mounted) return;
    setState(() {
      _currentOutlet = outlet;
      _outletVariants = sortedVariants;
      _outletStock = filteredStock;
      _outletHistoryRows = historyRows;
      _variantLabels = variantLabels;
      _outletSnapshots = [];
      _salesByVariant = salesByVariant;
      _todaySalesTotal = sales.fold(0.0, (sum, s) => sum + s.totalAmount);
      _todayCashSales = cashTotal;
      _todayCreditSales = creditTotal;
      _todayCreditOutstanding = creditOutstanding;
      _todayGrantQty = (grantSummary.first['qty'] as num?)?.toDouble() ?? 0;
      _todayGrantTotal = (grantSummary.first['total'] as num?)?.toDouble() ?? 0;
      _totalRawMaterialKg = 0;
      _pendingSupplies = pendingRestock;
      _outletSuppliesToday = suppliesToday;
      _outletRestockedToday = restockedToday;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    final isManagerOrAdmin = user?.isManagerOrAdmin ?? false;
    final isFactory = user?.isFactory ?? false;

    if ((user?.isFactory ?? false) && !(user?.isManagerOrAdmin ?? false)) {
      return AppScreenWrapper(
        title: 'Factory Dashboard',
        showHeaderSection: false,
        onRefresh: _loadData,
        extraActions: [
          IconButton(
            tooltip: 'Credit payments',
            onPressed: () => _navigateAndRefresh(context, '/factory/credit-payment'),
            icon: const Icon(Icons.payments_outlined),
          ),
        ],
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _navigateAndRefresh(context, '/factory/sale'),
          icon: const Icon(Icons.point_of_sale),
          label: const Text('Record Sale'),
          backgroundColor: AppColors.primary,
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _buildFactoryDashboard(context, user!),
      );
    }

    if (user?.isOutlet ?? false) {
      return AppScreenWrapper(
        title: _currentOutlet?.name ?? 'Outlet Dashboard',
        showHeaderSection: false,
        onRefresh: _loadData,
        extraActions: [
          IconButton(
            tooltip: 'Credit payments',
            onPressed: () => _navigateAndRefresh(context, '/outlet/credit-payment'),
            icon: const Icon(Icons.payments_outlined),
          ),
        ],
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _navigateAndRefresh(context, '/outlet/sale'),
          icon: const Icon(Icons.point_of_sale),
          label: const Text('Record Sale'),
          backgroundColor: AppColors.primary,
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _buildOutletDashboard(context, user!),
      );
    }

    final tabs = _buildTabs(isManagerOrAdmin, isFactory);

    return AppScreenWrapper(
      title: 'Dashboard',
      showHeaderSection: false,
      onRefresh: _loadData,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Date Display
                Text(
                  DateFormat('EEEE, dd MMMM yyyy').format(DateTime.now()),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.grey500),
                ),
                const SizedBox(height: 6),
                Text(
                  'Overview is aggregated across all active outlets for today.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.grey600),
                ),
                const SizedBox(height: 20),

                // Grouped Summary Cards
                Text(
                  'Activity Summary',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = _summaryGridColumns(constraints.maxWidth);
                    final cards = <Widget>[
                      _buildSalesSummaryCard(context),
                      _buildStockSummaryCard(context),
                      _buildSupplySummaryCard(context),
                    ];

                    if (columns == 1) {
                      return Column(
                        children: [
                          for (var i = 0; i < cards.length; i++) ...[
                            cards[i],
                            if (i != cards.length - 1) const SizedBox(height: 12),
                          ],
                        ],
                      );
                    }

                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: cards.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.18,
                      ),
                      itemBuilder: (_, i) => cards[i],
                    );
                  },
                ),
                const SizedBox(height: 24),

                // Quick Actions
                Text('Quick Actions',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _buildQuickActions(context, isManagerOrAdmin, isFactory, user?.isOutlet ?? false),
                ),
                const SizedBox(height: 24),

                // Module Sections
                ...tabs,
              ],
            ),
    );
  }

  Widget _buildFactoryDashboard(BuildContext context, UserModel user) {
    final cards = <Widget>[
      _SummaryGroupCard(
        title: 'Raw Material Received Today',
        icon: Icons.grass,
        color: AppColors.success,
        child: Column(
          children: [
            _summaryRow('Total', '${_fmt.format(_totalRawMaterialKg)} kg', emphasize: true),
            const Divider(height: 16),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('This reflects raw material posted today at factory.', style: TextStyle(color: AppColors.grey600)),
            ),
          ],
        ),
      ),
      _SummaryGroupCard(
        title: 'Factory Sales Today',
        icon: Icons.point_of_sale,
        color: AppColors.primary,
        child: Column(
          children: [
            _summaryRow('Total', _currency.format(_todaySalesTotal), emphasize: true),
            _summaryRow('Cash', _currency.format(_todayCashSales)),
            _summaryRow('Credit', _currency.format(_todayCreditSales)),
            _summaryRow('Credit Balance', _currency.format(_todayCreditOutstanding)),
          ],
        ),
      ),
      _SummaryGroupCard(
        title: 'Production Today',
        icon: Icons.factory,
        color: AppColors.accent,
        child: Column(
          children: [
            _summaryRow('Batches Recorded', _outletSuppliesToday.toString(), emphasize: true),
            const Divider(height: 16),
            if (_salesByVariant.isEmpty)
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('No output sales recorded for today.', style: TextStyle(color: AppColors.grey500)),
              )
            else
              ..._salesByVariant.map(
                (variant) => _summaryRow('${variant.label} sold', '${_fmt.format(variant.quantity)} bags'),
              ),
          ],
        ),
      ),
      _SummaryGroupCard(
        title: 'Supply Dispatch Queue',
        icon: Icons.local_shipping_outlined,
        color: AppColors.warning,
        child: Column(
          children: [
            _summaryRow('Pending Confirmations', _pendingSupplies.toString(), emphasize: true),
            const Divider(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _pendingSupplies > 0
                    ? 'Some supplies are still pending outlet confirmation.'
                    : 'All dispatched supplies are currently confirmed.',
                style: const TextStyle(color: AppColors.grey600),
              ),
            ),
          ],
        ),
      ),
      _buildOutletPricesCard(context),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.info.withAlpha(18),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.info.withAlpha(45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Factory Operations',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.info),
              ),
              const SizedBox(height: 6),
              Text(
                'Welcome ${user.firstName}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                DateFormat('EEEE, dd MMMM yyyy').format(DateTime.now()),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.grey600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _metricChip('Raw Material', '${_fmt.format(_totalRawMaterialKg)} kg', AppColors.success),
                  _metricChip('Production Batches', _outletSuppliesToday.toString(), AppColors.accent),
                  _metricChip('Pending Supplies', _pendingSupplies.toString(), AppColors.warning),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth < 900 ? 1 : 2;
            if (columns == 1) {
              return Column(
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    cards[i],
                    if (i != cards.length - 1) const SizedBox(height: 12),
                  ],
                ],
              );
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cards.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.08,
              ),
              itemBuilder: (_, i) => cards[i],
            );
          },
        ),
        const SizedBox(height: 24),
        Text('Factory Actions',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _actionChip('+ Raw Material', AppColors.success, () => _navigateAndRefresh(context, '/factory/raw-material')),
            _actionChip('+ Production', AppColors.primary, () => _navigateAndRefresh(context, '/factory/production')),
            _actionChip('+ Supply', AppColors.info, () => _navigateAndRefresh(context, '/factory/supply/create')),
            _actionChip('Sales History', AppColors.primary, () => _navigateAndRefresh(context, '/factory/sales')),
            _actionChip('Supply History', AppColors.warning, () => _navigateAndRefresh(context, '/factory/supply/history')),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                'Today\'s Factory Sales History',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton.icon(
              onPressed: _openFactoryHistorySheet,
              icon: const Icon(Icons.history),
              label: const Text('Long-term History'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildOutletHistoryCard(),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildOutletDashboard(BuildContext context, UserModel user) {
    final outletName = _currentOutlet?.name ?? 'Assigned Outlet';
    final outletLocation = _currentOutlet?.location ?? 'Outlet not assigned';
    final cards = <Widget>[
      _buildOutletSalesCard(context),
      _buildOutletStockCard(context),
      _buildOutletPricesCard(context),
      _buildOutletRestockCard(context),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.primary.withAlpha(18),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.primary.withAlpha(45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                outletName,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Welcome ${user.firstName}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                outletLocation,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.grey600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _metricChip('Today Sales', _currency.format(_todaySalesTotal), AppColors.success),
                  _metricChip('Pending Supply', _pendingSupplies.toString(), AppColors.warning),
                  _metricChip('Credit Balance', _currency.format(_todayCreditOutstanding), AppColors.error),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth < 900 ? 1 : 2;
            if (columns == 1) {
              return Column(
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    cards[i],
                    if (i != cards.length - 1) const SizedBox(height: 12),
                  ],
                ],
              );
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cards.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.08,
              ),
              itemBuilder: (_, i) => cards[i],
            );
          },
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                'Today\'s Sales History',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton.icon(
              onPressed: _openCurrentOutletHistorySheet,
              icon: const Icon(Icons.history),
              label: const Text('Long-term History'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildOutletHistoryCard(),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildOutletSalesCard(BuildContext context) {
    return _SummaryGroupCard(
      title: 'Sales',
      icon: Icons.point_of_sale,
      color: AppColors.success,
      child: Column(
        children: [
          _summaryRow('Total', _currency.format(_todaySalesTotal), emphasize: true),
          _summaryRow('Cash', _currency.format(_todayCashSales)),
          _summaryRow('Credit', _currency.format(_todayCreditSales)),
          _summaryRow('Credit Balance', _currency.format(_todayCreditOutstanding)),
          _summaryRow('Free Grants', _currency.format(_todayGrantTotal)),
          if (_todayGrantQty > 0) _summaryRow('Grant Quantity', '${_fmt.format(_todayGrantQty)} bags'),
          const Divider(height: 16),
          if (_salesByVariant.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('No sales recorded today.', style: TextStyle(color: AppColors.grey500)),
            )
          else
            ..._salesByVariant.map(
              (variant) => _summaryRow(
                '${variant.label}: ${_fmt.format(variant.quantity)} bags',
                _currency.format(variant.amount),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOutletStockCard(BuildContext context) {
    final stockRows = _outletVariants.where((variant) => (_outletStock[variant.id] ?? 0) > 0).toList();
    return _SummaryGroupCard(
      title: 'Current Stock',
      icon: Icons.inventory_2_outlined,
      color: AppColors.primary,
      child: Column(
        children: [
          _summaryRow(
            'Total Bags',
            '${_fmt.format(_outletStock.values.fold<double>(0, (sum, qty) => sum + qty))} bags',
            emphasize: true,
          ),
          const Divider(height: 16),
          if (stockRows.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('No stock available at this outlet.', style: TextStyle(color: AppColors.grey500)),
            )
          else
            ...stockRows.map(
              (variant) => _summaryRow(
                variant.label,
                '${_fmt.format(_outletStock[variant.id] ?? 0)} bags',
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOutletPricesCard(BuildContext context) {
    return _SummaryGroupCard(
      title: 'Selling Price',
      icon: Icons.price_change_outlined,
      color: AppColors.accent,
      child: Column(
        children: [
          if (_outletVariants.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('No prices configured.', style: TextStyle(color: AppColors.grey500)),
            )
          else
            ..._outletVariants.map(
              (variant) => _summaryRow(variant.label, _currency.format(variant.currentPrice)),
            ),
        ],
      ),
    );
  }

  Widget _buildOutletRestockCard(BuildContext context) {
    return _SummaryGroupCard(
      title: 'Restock',
      icon: Icons.local_shipping_outlined,
      color: AppColors.warning,
      onTap: () => _navigateAndRefresh(context, '/outlet/confirm-supply'),
      child: Column(
        children: [
          _summaryRow('Pending Supply', _pendingSupplies.toString(), emphasize: true),
          _summaryRow('Dispatched Today', _outletSuppliesToday.toString()),
          _summaryRow('Confirmed Today', _outletRestockedToday.toString()),
          const Divider(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _pendingSupplies > 0
                  ? 'There are supplies still waiting for confirmation at this outlet.'
                  : 'No pending supply for this outlet right now.',
              style: const TextStyle(color: AppColors.grey600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOutletHistoryCard() {
    final colorScheme = Theme.of(context).colorScheme;
    final cardColor = colorScheme.surfaceContainerHighest.withAlpha(90);
    final borderColor = colorScheme.outlineVariant;

    if (_outletHistoryRows.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          'No sales history for today yet.',
          style: TextStyle(color: colorScheme.onSurfaceVariant),
        ),
      );
    }

    final rows = _outletHistoryRows.take(12).map((row) {
      return <String>[
        row.variantLabel,
        '${_fmt.format(row.quantity)} bags',
        DateFormat('HH:mm').format(row.recordedAt),
      ];
    }).toList();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Daily Sales Table',
            style: TextStyle(fontWeight: FontWeight.w700, color: colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 36,
              dataRowMinHeight: 36,
              dataRowMaxHeight: 42,
              headingTextStyle: TextStyle(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
              dataTextStyle: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
              columns: const [
                DataColumn(label: Text('Variant')),
                DataColumn(label: Text('Quantity')),
                DataColumn(label: Text('Time')),
              ],
              rows: rows
                  .map(
                    (row) => DataRow(
                      cells: row
                          .map((value) => DataCell(Text(value)))
                          .toList(),
                    ),
                  )
                  .toList(),
            ),
          ),
          if (_outletHistoryRows.length > rows.length) ...[
            const SizedBox(height: 6),
            Text(
              'Showing ${rows.length} of ${_outletHistoryRows.length} records for today.',
              style: TextStyle(fontWeight: FontWeight.w600, color: colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openCurrentOutletHistorySheet() async {
    final outlet = _currentOutlet;
    if (outlet == null) return;

    await _openOutletStateSheet(
      _OutletSnapshot(
        id: outlet.id,
        name: outlet.name,
        location: outlet.location,
        salesToday: _todaySalesTotal,
        currentStockUnits: _outletStock.values.fold<double>(0, (sum, qty) => sum + qty),
        pendingRestock: _pendingSupplies,
        suppliesToday: _outletSuppliesToday,
        restockedToday: _outletRestockedToday,
      ),
    );
  }

  Future<void> _openFactoryHistorySheet() async {
    await _openOutletStateSheet(
      _OutletSnapshot(
        id: AppConstants.locationFactory,
        name: 'Factory',
        location: 'Factory',
        salesToday: _todaySalesTotal,
        currentStockUnits: _outletStock.values.fold<double>(0, (sum, qty) => sum + qty),
        pendingRestock: _pendingSupplies,
        suppliesToday: _outletSuppliesToday,
        restockedToday: _outletRestockedToday,
      ),
    );
  }

  List<Widget> _buildTabs(bool isManagerOrAdmin, bool isFactory) {
    final sections = <Widget>[];

    if (!isFactory || isManagerOrAdmin) {
      if (sections.isNotEmpty) sections.add(const SizedBox(height: 20));
      sections.addAll([
        _sectionHeader('Outlets', Icons.storefront_outlined, AppColors.accent),
        const SizedBox(height: 10),
        _buildOutletCardsList(),
      ]);
    }

    if (isManagerOrAdmin) {
      if (sections.isNotEmpty) sections.add(const SizedBox(height: 20));
      sections.addAll([
        _sectionHeader('Management', Icons.manage_accounts_outlined, AppColors.info),
        const SizedBox(height: 10),
        _moduleGrid([
          _ModuleTile('Employees', Icons.people, AppColors.primary, '/management/employees'),
          _ModuleTile('Outlets', Icons.store, AppColors.success, '/management/outlets'),
          _ModuleTile('Prices', Icons.price_change, AppColors.accent, '/management/prices'),
          _ModuleTile('Reports', Icons.bar_chart, AppColors.info, '/reports'),
          _ModuleTile('Audit Logs', Icons.security, AppColors.error, '/management/audit'),
        ]),
      ]);
    }

    return sections;
  }

  Widget _sectionHeader(String title, IconData icon, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withAlpha(26),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _moduleGrid(List<_ModuleTile> modules) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _moduleGridColumns(constraints.maxWidth);
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: columns <= 2 ? 1.15 : 0.9,
          ),
          itemCount: modules.length,
          itemBuilder: (context, index) {
            final m = modules[index];
            return GestureDetector(
              onTap: () => _navigateAndRefresh(context, m.route),
              child: Container(
                decoration: BoxDecoration(
                  color: m.color.withAlpha(20),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: m.color.withAlpha(51)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(m.icon, color: m.color, size: 24),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        m.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: m.color,
                              fontSize: 11,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<Widget> _buildQuickActions(BuildContext context, bool isManagerOrAdmin, bool isFactory, bool isOutlet) {
    final actions = <Widget>[];
    if (isFactory || isManagerOrAdmin) {
      actions.add(_actionChip('+ Raw Material', AppColors.success, () => _navigateAndRefresh(context, '/factory/raw-material')));
      actions.add(_actionChip('+ Production', AppColors.primary, () => _navigateAndRefresh(context, '/factory/production')));
      actions.add(_actionChip('+ Supply', AppColors.info, () => _navigateAndRefresh(context, '/factory/supply/create')));
    }
    if (isOutlet || isManagerOrAdmin) {
      actions.add(_actionChip('+ Sale', AppColors.accent, () => _navigateAndRefresh(context, '/outlet/sale')));
    }
    return actions;
  }

  Widget _actionChip(String label, Color color, VoidCallback onTap) {
    return ActionChip(
      label: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      backgroundColor: color.withAlpha(26),
      side: BorderSide(color: color.withAlpha(102)),
      onPressed: onTap,
    );
  }

  Widget _buildSalesSummaryCard(BuildContext context) {
    return _SummaryGroupCard(
      title: 'Sales (Today) - All Outlets',
      icon: Icons.point_of_sale,
      color: AppColors.success,
      child: Column(
        children: [
          _summaryRow('Total', _currency.format(_todaySalesTotal), emphasize: true),
          _summaryRow('Cash', _currency.format(_todayCashSales)),
          _summaryRow('Credit', _currency.format(_todayCreditSales)),
          _summaryRow('Credit Balance', _currency.format(_todayCreditOutstanding)),
          const Divider(height: 16),
          if (_salesByVariant.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('No sales recorded today.', style: TextStyle(color: AppColors.grey500)),
            )
          else
            ..._salesByVariant.map(
              (v) => _summaryRow(
                '${v.label}: ${_fmt.format(v.quantity)} bags',
                _currency.format(v.amount),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStockSummaryCard(BuildContext context) {
    return _SummaryGroupCard(
      title: 'Stock (Factory + Outlets)',
      icon: Icons.inventory_2_outlined,
      color: AppColors.primary,
      child: Column(
        children: [
          _summaryRow('Factory Raw Material', '${_fmt.format(_totalRawMaterialKg)} kg', emphasize: true),
          const Divider(height: 16),
          if (_outletSnapshots.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('No outlet stock currently available.', style: TextStyle(color: AppColors.grey500)),
            )
          else
            ..._outletSnapshots.map(
              (outlet) => _summaryRow(outlet.name, '${_fmt.format(outlet.currentStockUnits)} units'),
            ),
        ],
      ),
    );
  }

  Widget _buildSupplySummaryCard(BuildContext context) {
    return _SummaryGroupCard(
      title: 'Supplies (Per Outlet)',
      icon: Icons.local_shipping_outlined,
      color: AppColors.warning,
      child: Column(
        children: [
          _summaryRow('Pending Confirmation', _pendingSupplies.toString(), emphasize: true),
          const Divider(height: 16),
          if (_outletSnapshots.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('No outlet supply activity available.', style: TextStyle(color: AppColors.grey500)),
            )
          else
            ..._outletSnapshots.map(
              (outlet) => _summaryRow(
                outlet.name,
                'Pending ${outlet.pendingRestock}, Today ${outlet.suppliesToday}',
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOutletCardsList() {
    if (_outletSnapshots.isEmpty) {
      return const Text('No active outlets found.', style: TextStyle(color: AppColors.grey500));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._outletSnapshots.map(
          (item) => Card(
            margin: const EdgeInsets.only(bottom: 10),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: AppColors.info.withAlpha(55)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openOutletStateSheet(item),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.storefront, color: AppColors.info),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(item.location, style: const TextStyle(color: AppColors.grey600, fontSize: 12)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.info.withAlpha(20),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.info.withAlpha(70)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'View',
                                style: TextStyle(
                                  color: AppColors.info,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                              SizedBox(width: 4),
                              Icon(Icons.arrow_forward_ios, size: 12, color: AppColors.info),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _metricChip('Sales', _currency.format(item.salesToday), AppColors.success),
                        _metricChip('Current Stock', '${_fmt.format(item.currentStockUnits)} units', AppColors.primary),
                        _metricChip('Pending Restock', item.pendingRestock.toString(), AppColors.warning),
                        _metricChip('Supplies Today', item.suppliesToday.toString(), AppColors.accent),
                        _metricChip('Restocked Today', item.restockedToday.toString(), AppColors.info),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _metricChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }

  Future<void> _openOutletStateSheet(_OutletSnapshot outlet) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.96,
        child: _OutletDetailsSheet(
          outletId: outlet.id,
          outletName: outlet.name,
          outletLocation: outlet.location,
          isFactoryOutlet: _isFactoryOutlet(outlet),
          variantLabels: _variantLabels,
          currency: _currency,
          fmt: _fmt,
        ),
      ),
    );

    if (!mounted) return;
    await _loadData();
  }

  Widget _summaryRow(String label, String value, {bool emphasize = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                color: AppColors.grey700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
              color: emphasize ? AppColors.primary : AppColors.grey700,
            ),
          ),
        ],
      ),
    );
  }

}

class _SummaryGroupCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Widget child;
  final VoidCallback? onTap;

  const _SummaryGroupCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.child,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withAlpha(20),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withAlpha(77)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withAlpha(36),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: color, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  primary: false,
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VariantSalesBreakdown {
  final String variantId;
  final String label;
  final double? sizeKg;
  final double quantity;
  final double amount;

  const _VariantSalesBreakdown({
    required this.variantId,
    required this.label,
    required this.sizeKg,
    required this.quantity,
    required this.amount,
  });

  _VariantSalesBreakdown copyWith({
    String? variantId,
    String? label,
    double? sizeKg,
    double? quantity,
    double? amount,
  }) {
    return _VariantSalesBreakdown(
      variantId: variantId ?? this.variantId,
      label: label ?? this.label,
      sizeKg: sizeKg ?? this.sizeKg,
      quantity: quantity ?? this.quantity,
      amount: amount ?? this.amount,
    );
  }
}

class _OutletSaleHistoryRow {
  final String variantLabel;
  final double quantity;
  final DateTime recordedAt;

  const _OutletSaleHistoryRow({
    required this.variantLabel,
    required this.quantity,
    required this.recordedAt,
  });
}

class _ModuleTile {
  final String label;
  final IconData icon;
  final Color color;
  final String route;
  _ModuleTile(this.label, this.icon, this.color, this.route);
}

class _OutletSnapshot {
  final String id;
  final String name;
  final String location;
  final double salesToday;
  final double currentStockUnits;
  final int pendingRestock;
  final int suppliesToday;
  final int restockedToday;

  const _OutletSnapshot({
    required this.id,
    required this.name,
    required this.location,
    required this.salesToday,
    required this.currentStockUnits,
    required this.pendingRestock,
    required this.suppliesToday,
    required this.restockedToday,
  });
}

class _OutletDetailsSheet extends StatefulWidget {
  final String outletId;
  final String outletName;
  final String outletLocation;
  final bool isFactoryOutlet;
  final Map<String, String> variantLabels;
  final NumberFormat currency;
  final NumberFormat fmt;

  const _OutletDetailsSheet({
    required this.outletId,
    required this.outletName,
    required this.outletLocation,
    required this.isFactoryOutlet,
    required this.variantLabels,
    required this.currency,
    required this.fmt,
  });

  @override
  State<_OutletDetailsSheet> createState() => _OutletDetailsSheetState();
}

class _OutletDetailsSheetState extends State<_OutletDetailsSheet> with SingleTickerProviderStateMixin {
  final _saleRepo = SaleRepository();
  final _supplyRepo = SupplyRepository();
  final _inventoryRepo = InventoryRepository();
  final _syncService = SyncService();

  late TabController _tabController;
  bool _historyMode = false;
  String _salesFilter = 'all';
  DateTime _from = DateTime.now().subtract(const Duration(days: 30));
  DateTime _to = DateTime.now();
  bool _loading = true;

  List<SaleModel> _sales = [];
  List<SupplyModel> _supplies = [];
  Map<String, double> _stock = {};
  Map<String, List<SaleItemModel>> _saleItemsBySaleId = {};
  Map<String, List<SupplyItemModel>> _supplyItemsBySupplyId = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  DateTime _startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime _endOfDay(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

  bool _isInRange(DateTime? value, DateTime from, DateTime to) {
    if (value == null) return false;
    return !value.isBefore(from) && !value.isAfter(to);
  }

  bool _isMaizeBranLabel(String label) {
    final normalized = label.toLowerCase().trim();
    return normalized.contains('maize bran') || normalized == 'maizebran';
  }

  bool _isVariantVisibleForOutlet(String variantId) {
    if (widget.isFactoryOutlet) return true;
    final label = widget.variantLabels[variantId] ?? '';
    return !_isMaizeBranLabel(label);
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _from, end: _to),
    );
    if (picked == null) return;
    setState(() {
      _from = _startOfDay(picked.start);
      _to = _endOfDay(picked.end);
      _historyMode = true;
    });
    await _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    // Pull latest backend writes before querying local history.
    try {
      await _syncService.syncAll();
      debugPrint('OutletDetails syncAll success for ${widget.outletName}');
    } catch (_) {
      // Keep using local cache if sync is unavailable.
      debugPrint('OutletDetails syncAll failed for ${widget.outletName}; using local cache');
    }

    final now = DateTime.now();
    final from = _historyMode ? _from : _startOfDay(now);
    final to = _historyMode ? _to : _endOfDay(now);

    final salesLocationType =
        widget.isFactoryOutlet ? AppConstants.locationFactory : AppConstants.locationOutlet;
    final salesLocationId = widget.isFactoryOutlet ? null : widget.outletId;

    debugPrint(
      'OutletDetails load ${widget.outletName}: mode=${_historyMode ? 'history' : 'today'}, '
      'salesLocationType=$salesLocationType, salesLocationId=${salesLocationId ?? 'null'}, '
      'from=${from.toIso8601String()}, to=${to.toIso8601String()}',
    );

    final salesFuture = _saleRepo.getSales(
      locationType: salesLocationType,
      locationId: salesLocationId,
      from: from,
      to: to,
      limit: 1000,
      offset: 0,
    );
    final suppliesFuture = _supplyRepo.getSupplies(
      outletId: widget.isFactoryOutlet ? null : widget.outletId,
      limit: 1000,
      offset: 0,
    );
    final stockFuture = _inventoryRepo.getStockSnapshot(
      locationType: salesLocationType,
      locationId: salesLocationId,
    );

    final sales = await salesFuture;
    final allSupplies = await suppliesFuture;
    final stock = await stockFuture;

    final saleItemsList = await Future.wait(sales.map((sale) => _saleRepo.getSaleItems(sale.id)));
    final saleItemsBySaleId = <String, List<SaleItemModel>>{};
    for (var i = 0; i < sales.length; i++) {
      saleItemsBySaleId[sales[i].id] = saleItemsList[i];
    }

    final supplies = allSupplies.where((s) {
      return _isInRange(s.dispatchedAt, from, to) ||
          _isInRange(s.confirmedAt, from, to) ||
          _isInRange(s.createdAt, from, to);
    }).toList();

    final supplyItemsList = await Future.wait(supplies.map((s) => _supplyRepo.getSupplyItems(s.id)));
    final supplyItemsBySupplyId = <String, List<SupplyItemModel>>{};
    for (var i = 0; i < supplies.length; i++) {
      supplyItemsBySupplyId[supplies[i].id] = supplyItemsList[i];
    }

    if (!mounted) return;
    setState(() {
      _sales = sales;
      _supplies = supplies;
      _stock = stock;
      _saleItemsBySaleId = saleItemsBySaleId;
      _supplyItemsBySupplyId = supplyItemsBySupplyId;
      _loading = false;
    });

    debugPrint(
      'OutletDetails result ${widget.outletName}: sales=${sales.length}, '
      'supplies=${supplies.length}, stockVariants=${stock.length}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final salesFiltered = _sales.where((sale) {
      if (_salesFilter == 'cash') return !sale.isCredit;
      if (_salesFilter == 'credit') return sale.isCredit;
      return true;
    }).toList();

    final totalSales = salesFiltered.fold<double>(0, (sum, s) => sum + s.totalAmount);
    final cashSales = salesFiltered.where((s) => !s.isCredit).fold<double>(0, (sum, s) => sum + s.totalAmount);
    final creditSales = salesFiltered.where((s) => s.isCredit).fold<double>(0, (sum, s) => sum + s.totalAmount);

    final pendingRestock = _supplies.where((s) => s.status == AppConstants.supplyDispatched).length;
    final confirmedRestock = _supplies.where((s) => s.status == AppConstants.supplyConfirmed).length;

    final stockRows = _stock.entries
      .where((e) => e.value != 0 && _isVariantVisibleForOutlet(e.key))
      .toList()
      ..sort((a, b) => (widget.variantLabels[a.key] ?? a.key).compareTo(widget.variantLabels[b.key] ?? b.key));

    final salesVariantAmount = <String, double>{};
    final salesVariantQty = <String, double>{};
    for (final sale in salesFiltered) {
      final items = _saleItemsBySaleId[sale.id] ?? const <SaleItemModel>[];
      for (final item in items) {
        if (!_isVariantVisibleForOutlet(item.productVariantId)) continue;
        salesVariantAmount[item.productVariantId] =
            (salesVariantAmount[item.productVariantId] ?? 0) + item.subtotal;
        salesVariantQty[item.productVariantId] =
            (salesVariantQty[item.productVariantId] ?? 0) + item.quantity;
      }
    }

    final salesVariantRows = salesVariantAmount.entries.toList()
      ..sort((a, b) => (widget.variantLabels[a.key] ?? a.key).compareTo(widget.variantLabels[b.key] ?? b.key));

    final supplyVariantQty = <String, double>{};
    final restockVariantQty = <String, double>{};
    for (final supply in _supplies) {
      final items = _supplyItemsBySupplyId[supply.id] ?? const <SupplyItemModel>[];
      final isConfirmed = supply.status == AppConstants.supplyConfirmed;
      for (final item in items) {
        if (!_isVariantVisibleForOutlet(item.productVariantId)) continue;
        if (isConfirmed) {
          restockVariantQty[item.productVariantId] =
              (restockVariantQty[item.productVariantId] ?? 0) + item.quantity;
        } else {
          supplyVariantQty[item.productVariantId] =
              (supplyVariantQty[item.productVariantId] ?? 0) + item.quantity;
        }
      }
    }

    final supplyVariantRows = supplyVariantQty.entries.toList()
      ..sort((a, b) => (widget.variantLabels[a.key] ?? a.key).compareTo(widget.variantLabels[b.key] ?? b.key));
    final restockVariantRows = restockVariantQty.entries.toList()
      ..sort((a, b) => (widget.variantLabels[a.key] ?? a.key).compareTo(widget.variantLabels[b.key] ?? b.key));

    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: 44,
              height: 5,
              margin: const EdgeInsets.only(top: 8, bottom: 8),
              decoration: BoxDecoration(
                color: AppColors.grey300,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.outletName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        Text(widget.outletLocation, style: const TextStyle(color: AppColors.grey600)),
                      ],
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('Today'),
                    selected: !_historyMode,
                    onSelected: (selected) async {
                      if (!selected) return;
                      setState(() => _historyMode = false);
                      await _load();
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('History'),
                    selected: _historyMode,
                    onSelected: (selected) async {
                      if (!selected) return;
                      setState(() => _historyMode = true);
                      await _load();
                    },
                  ),
                  const Spacer(),
                  if (_historyMode)
                    OutlinedButton.icon(
                      onPressed: _pickDateRange,
                      icon: const Icon(Icons.date_range, size: 16),
                      label: Text(
                        '${DateFormat('dd MMM').format(_from)} - ${DateFormat('dd MMM').format(_to)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Sales'),
                Tab(text: 'Stock'),
                Tab(text: 'Restock'),
              ],
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        _salesTab(
                          salesFiltered,
                          totalSales,
                          cashSales,
                          creditSales,
                          salesVariantRows,
                          salesVariantAmount,
                          salesVariantQty,
                        ),
                        _stockTab(stockRows),
                        _restockTab(
                          pendingRestock,
                          confirmedRestock,
                          supplyVariantRows,
                          restockVariantRows,
                          supplyVariantQty,
                          restockVariantQty,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _salesTab(
    List<SaleModel> salesFiltered,
    double totalSales,
    double cashSales,
    double creditSales,
    List<MapEntry<String, double>> salesVariantRows,
    Map<String, double> salesVariantAmount,
    Map<String, double> salesVariantQty,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _sheetChip('Total', widget.currency.format(totalSales), AppColors.success),
              _sheetChip('Cash', widget.currency.format(cashSales), AppColors.primary),
              _sheetChip('Credit', widget.currency.format(creditSales), AppColors.warning),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _salesFilter == 'all',
                onSelected: (_) => setState(() => _salesFilter = 'all'),
              ),
              ChoiceChip(
                label: const Text('Cash'),
                selected: _salesFilter == 'cash',
                onSelected: (_) => setState(() => _salesFilter = 'cash'),
              ),
              ChoiceChip(
                label: const Text('Credit'),
                selected: _salesFilter == 'credit',
                onSelected: (_) => setState(() => _salesFilter = 'credit'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: salesVariantRows.isEmpty
              ? Center(
                  child: Text(
                    _historyMode ? 'No sales in selected history range.' : 'No sales recorded today.',
                    style: const TextStyle(color: AppColors.grey500),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildVariantTable(
                      title: 'Sales by Variant',
                      headers: const ['Variant', 'Quantity', 'Amount'],
                      rows: salesVariantRows
                          .map(
                            (row) => [
                              widget.variantLabels[row.key] ?? row.key,
                              '${widget.fmt.format(salesVariantQty[row.key] ?? 0)} bags',
                              widget.currency.format(salesVariantAmount[row.key] ?? 0),
                            ],
                          )
                          .toList(),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _stockTab(List<MapEntry<String, double>> stockRows) {
    if (stockRows.isEmpty) {
      return const Center(child: Text('No stock records.', style: TextStyle(color: AppColors.grey500)));
    }

    final totalStock = stockRows.fold<double>(0, (sum, row) => sum + row.value);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildVariantTable(
          title: 'Current Stock by Variant',
          headers: const ['Variant', 'Quantity'],
          rows: stockRows
              .map(
                (row) => [
                  widget.variantLabels[row.key] ?? row.key,
                  '${widget.fmt.format(row.value)} bags',
                ],
              )
              .toList(),
          footerText: 'Total Stock: ${widget.fmt.format(totalStock)} bags',
        ),
      ],
    );
  }

  Widget _restockTab(
    int pendingRestock,
    int confirmedRestock,
    List<MapEntry<String, double>> supplyVariantRows,
    List<MapEntry<String, double>> restockVariantRows,
    Map<String, double> supplyVariantQty,
    Map<String, double> restockVariantQty,
  ) {
    final totalSupplyQty = supplyVariantQty.values.fold<double>(0, (sum, qty) => sum + qty);
    final totalRestockQty = restockVariantQty.values.fold<double>(0, (sum, qty) => sum + qty);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _sheetChip('Pending', pendingRestock.toString(), AppColors.warning),
              _sheetChip('Confirmed', confirmedRestock.toString(), AppColors.success),
              _sheetChip('Supply Total', '${widget.fmt.format(totalSupplyQty)} bags', AppColors.accent),
              _sheetChip('Restock Total', '${widget.fmt.format(totalRestockQty)} bags', AppColors.info),
            ],
          ),
        ),
        Expanded(
          child: (supplyVariantRows.isEmpty && restockVariantRows.isEmpty)
              ? Center(
                  child: Text(
                    _historyMode ? 'No restock records in selected range.' : 'No restock records for today.',
                    style: const TextStyle(color: AppColors.grey500),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (supplyVariantRows.isNotEmpty) ...[
                      _buildVariantTable(
                        title: 'Supply by Variant',
                        headers: const ['Variant', 'Quantity'],
                        rows: supplyVariantRows
                            .map(
                              (row) => [
                                widget.variantLabels[row.key] ?? row.key,
                                '${widget.fmt.format(row.value)} bags',
                              ],
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (restockVariantRows.isNotEmpty) ...[
                      _buildVariantTable(
                        title: 'Restock by Variant',
                        headers: const ['Variant', 'Quantity'],
                        rows: restockVariantRows
                            .map(
                              (row) => [
                                widget.variantLabels[row.key] ?? row.key,
                                '${widget.fmt.format(row.value)} bags',
                              ],
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildVariantTable({
    required String title,
    required List<String> headers,
    required List<List<String>> rows,
    String? footerText,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withAlpha(90),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontWeight: FontWeight.w700, color: colorScheme.onSurface),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 36,
              dataRowMinHeight: 36,
              dataRowMaxHeight: 42,
              headingTextStyle: TextStyle(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
              dataTextStyle: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
              columns: headers
                  .map(
                    (h) => DataColumn(
                      label: Text(h),
                    ),
                  )
                  .toList(),
              rows: rows
                  .map(
                    (r) => DataRow(
                      cells: r
                          .map(
                            (c) => DataCell(Text(c)),
                          )
                          .toList(),
                    ),
                  )
                  .toList(),
            ),
          ),
          if (footerText != null) ...[
            const SizedBox(height: 6),
            Text(
              footerText,
              style: TextStyle(fontWeight: FontWeight.w700, color: colorScheme.onSurface),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sheetChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('$label: $value', style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}
