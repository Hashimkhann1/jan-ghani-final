import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/graph_reports/presentation/widget/report_widgets.dart';
import '../../../common/action/report_refresh_button.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../../core/widget/app_icon.dart';
import '../../../../../../core/widget/dropwdown/app_drop_down.dart';
import '../../../common/export/report_excel_export.dart';
import '../../../common/export/report_export_button.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../data/model/product_profit_loss_model.dart';
import '../../data/service/product_profit_loss_excel_service.dart';
import '../../data/service/product_profit_loss_pdf_service.dart';
import '../provider/product_profit_loss_provider.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

const _kBg      = Color(0xFFF7F8FC);
const _kInk     = Color(0xFF1A1D23);
const _kBorder  = Color(0xFFEEEEEE);
const _kPurple  = Color(0xFF8B5CF6);
const _kBlue    = Color(0xFF0EA5E9);

final _amtFmt  = NumberFormat('#,##,###.##', 'en_IN');
final _dateFmt = DateFormat('dd MMM yyyy');

String _fmtAmt(double v) =>
    v < 0 ? '-Rs ${_amtFmt.format(-v)}' : 'Rs ${_amtFmt.format(v)}';
String _fmtQty(double q) => q.toStringAsFixed(2);
Color _pnlColor(double v) => v >= 0 ? AppColor.success : AppColor.error;

class ProductProfitLossReportScreen extends ConsumerStatefulWidget {
  const ProductProfitLossReportScreen({
    super.key,
    required this.branchId,
    this.provider,
    this.showBack = true,
  });
  final String branchId;

  /// Which data source to read from. Defaults to the accountant (Supabase)
  /// provider; the branch app passes its local-database one.
  final AutoDisposeStateNotifierProviderFamily<ProductProfitLossNotifier,
      ProductProfitLossState, String>? provider;

  /// Back arrow in the desktop header. Off when the screen is a sidebar
  /// root (branch app) and there is nothing to go back to.
  final bool showBack;

  @override
  ConsumerState<ProductProfitLossReportScreen> createState() =>
      _ProductProfitLossReportScreenState();
}

class _ProductProfitLossReportScreenState
    extends ConsumerState<ProductProfitLossReportScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _export(ProductProfitLossState state) async {
    final items = state.exportItems;
    if (items.isEmpty) return;

    String? categoryName;
    if (state.categoryFilter != null) {
      final m = state.categories.where((c) => c.id == state.categoryFilter);
      categoryName = m.isNotEmpty ? m.first.name : null;
    }

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(
      content: Text('Generating PDF...'),
      duration: Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
    ));
    try {
      await ProductProfitLossPdfService.exportAndShare(
        items: items,
        fromDate: state.fromDate,
        toDate: state.toDate,
        isSelection: state.selectedIds.isNotEmpty,
        categoryName: categoryName,
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text('Export failed: $e'),
        backgroundColor: AppColor.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<List<ExcelSheetData>> _exportSheets(ProductProfitLossState state) async {
    final items = state.exportItems;
    if (items.isEmpty) return const [];

    String? categoryName;
    if (state.categoryFilter != null) {
      final m = state.categories.where((c) => c.id == state.categoryFilter);
      categoryName = m.isNotEmpty ? m.first.name : null;
    }

    return [
      ProductProfitLossExcelService.buildSheet(
        items: items,
        fromDate: state.fromDate,
        toDate: state.toDate,
        isSelection: state.selectedIds.isNotEmpty,
        categoryName: categoryName,
      ),
    ];
  }

  Widget _exportButton(ProductProfitLossState state,
          {required String label, bool filled = false}) =>
      ReportExportButton(
        fileNamePrefix: 'product_profit_loss',
        filled: filled,
        label: label,
        enabled: state.filtered.isNotEmpty,
        loadSheets: () => _exportSheets(state),
        customPdf: () => _export(state),
      );

  void _openFilters() {
    final provider = widget.provider ?? productProfitLossProvider;
    showReportFilterDialog(
      context: context,
      content: Consumer(builder: (ctx, ref, _) {
        final state    = ref.watch(provider(widget.branchId));
        final notifier = ref.read(provider(widget.branchId).notifier);
        return _Filters(
          state: state,
          notifier: notifier,
          searchCtrl: _searchCtrl,
          desktop: false,
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider ?? productProfitLossProvider;
    final state    = ref.watch(provider(widget.branchId));
    final notifier = ref.read(provider(widget.branchId).notifier);
    final desktop  = MediaQuery.of(context).size.width >= 800;

    ref.listen<ProductProfitLossState>(
      provider(widget.branchId),
      (_, next) {
        if (next.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: AppColor.error,
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'OK',
              textColor: Colors.white,
              onPressed: notifier.clearError,
            ),
          ));
        }
      },
    );

    final selCount = state.selectedIds.length;
    final exportLabel =
        selCount > 0 ? 'Export ($selCount)' : 'Export';

    final body = Column(
      children: [
        _SummaryRow(items: state.exportItems, isSelection: selCount > 0),
        Expanded(
          child: state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : state.filtered.isEmpty
                  ? const _EmptyState()
                  : desktop
                      ? ReportPanelCard(
                          child: _Table(state: state, notifier: notifier))
                      : _CardList(state: state, notifier: notifier),
        ),
      ],
    );

    final filterCount = (state.searchQuery.isNotEmpty ? 1 : 0) +
        (state.categoryFilter != null ? 1 : 0);

    return Scaffold(
      backgroundColor: reportBackground,
      appBar: ReportAppBar(
        title: 'Product Profit & Loss',
        showBack: !desktop || widget.showBack,
        actions: [
          if (desktop && selCount > 0)
            TextButton(
              onPressed: notifier.clearSelection,
              child: const Text('Clear selection'),
            ),
          ReportFilterButton(
            onPressed:   _openFilters,
            activeCount: filterCount,
          ),
          if (desktop)
            _exportButton(state, label: exportLabel, filled: true)
          else
            Badge(
              isLabelVisible: selCount > 0,
              label: Text('$selCount'),
              child: _exportButton(state, label: exportLabel),
            ),
          ReportRefreshButton(onPressed: notifier.load),
        ],
      ),
      body: body,
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Filters (date range, quick ranges, search, category, only-sold)
// ══════════════════════════════════════════════════════════════════════════════
class _Filters extends StatelessWidget {
  final ProductProfitLossState state;
  final ProductProfitLossNotifier notifier;
  final TextEditingController searchCtrl;
  final bool desktop;

  const _Filters({
    required this.state,
    required this.notifier,
    required this.searchCtrl,
    required this.desktop,
  });

  Future<void> _pick(BuildContext context, bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? state.fromDate : state.toDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
            colorScheme: const ColorScheme.light(primary: BranchColor.navy)),
        child: child!,
      ),
    );
    if (picked == null) return;
    if (isStart) {
      notifier.setDateRange(
          picked, picked.isAfter(state.toDate) ? picked : state.toDate);
    } else {
      notifier.setDateRange(
          picked.isBefore(state.fromDate) ? picked : state.fromDate, picked);
    }
  }

  void _quick(String key) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (key) {
      case 'today':
        notifier.setDateRange(today, today);
        break;
      case 'week':
        notifier.setDateRange(today.subtract(const Duration(days: 6)), today);
        break;
      case 'month':
        notifier.setDateRange(DateTime(now.year, now.month, 1), today);
        break;
      case 'year':
        notifier.setDateRange(DateTime(now.year, 1, 1), today);
        break;
    }
  }

  /// The branch report has no category data (names live in the warehouse
  /// DB), so the filter and column only appear when categories loaded.
  bool get showCategory => state.categories.isNotEmpty;

  List<DropdownItem<String?>> get _categoryItems => [
        const DropdownItem<String?>(
            value: null, label: 'All Categories', icon: Icons.apps_rounded),
        ...state.categories.map((c) => DropdownItem<String?>(
            value: c.id, label: c.name, icon: Icons.category_outlined)),
      ];

  Widget _dateBtn(BuildContext context, String label, DateTime d, bool isStart) =>
      InkWell(
        onTap: () => _pick(context, isStart),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: AppColor.grey100,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColor.grey200),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.calendar_today_rounded,
                size: 15, color: BranchColor.navy),
            const SizedBox(width: 8),
            Text('$label: ${_dateFmt.format(d)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      );

  List<Widget> _chips() => const [
        ('today', 'Today'),
        ('week', 'This Week'),
        ('month', 'This Month'),
        ('year', 'This Year'),
      ]
          .map((c) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text(c.$2,
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600)),
                  backgroundColor: BranchColor.navy.withOpacity(0.06),
                  side: BorderSide(color: BranchColor.navy.withOpacity(0.3)),
                  labelStyle: const TextStyle(color: BranchColor.navy),
                  onPressed: () => _quick(c.$1),
                ),
              ))
          .toList();

  Widget _search() => SizedBox(
        height: 42,
        child: TextField(
          controller: searchCtrl,
          onChanged: notifier.search,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'Product name or SKU...',
            hintStyle: const TextStyle(fontSize: 13, color: AppColor.textHint),
            prefixIcon: const AppIcon('ic_search', size: 18, color: BranchColor.navy),
            suffixIcon: state.searchQuery.isNotEmpty
                ? IconButton(
                    icon: const AppIcon('ic_clear', size: 16, color: AppColor.textHint),
                    onPressed: () {
                      searchCtrl.clear();
                      notifier.search('');
                    },
                  )
                : null,
            filled: true,
            fillColor: AppColor.grey100,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColor.grey200)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: BranchColor.navy, width: 1.5)),
          ),
        ),
      );

  Widget _onlySold() => FilterChip(
        label: const Text('Only sold / returned',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        selected: state.onlyWithActivity,
        onSelected: (_) => notifier.toggleOnlyWithActivity(),
        selectedColor: BranchColor.navy.withOpacity(0.15),
        checkmarkColor: BranchColor.navy,
      );

  @override
  Widget build(BuildContext context) {
    if (desktop) {
      return Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(28, 16, 28, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              _dateBtn(context, 'From', state.fromDate, true),
              const SizedBox(width: 10),
              _dateBtn(context, 'To', state.toDate, false),
              const SizedBox(width: 16),
              ..._chips(),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _search()),
              const SizedBox(width: 16),
              if (showCategory) ...[
                AppSearchableDropdown<String?>(
                  items: _categoryItems,
                  value: state.categoryFilter,
                  hint: 'Category',
                  prefixIcon: Icons.category_outlined,
                  desktopWidth: 220,
                  onChanged: notifier.setCategoryFilter,
                ),
                const SizedBox(width: 12),
              ],
              _onlySold(),
            ]),
          ],
        ),
      );
    }

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: _dateBtn(context, 'From', state.fromDate, true)),
            const SizedBox(width: 8),
            Expanded(child: _dateBtn(context, 'To', state.toDate, false)),
          ]),
          const SizedBox(height: 8),
          SingleChildScrollView(
              scrollDirection: Axis.horizontal, child: Row(children: _chips())),
          const SizedBox(height: 8),
          _search(),
          const SizedBox(height: 10),
          if (showCategory) ...[
            AppSearchableDropdown<String?>(
              items: _categoryItems,
              value: state.categoryFilter,
              hint: 'Category',
              prefixIcon: Icons.category_outlined,
              fullWidth: true,
              onChanged: notifier.setCategoryFilter,
            ),
            const SizedBox(height: 6),
          ],
          _onlySold(),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Summary (of ticked products, or of everything visible when none ticked)
// ══════════════════════════════════════════════════════════════════════════════
class _SummaryRow extends StatelessWidget {
  final List<ProductProfitLossModel> items;
  final bool isSelection;

  const _SummaryRow({required this.items, required this.isSelection});

  @override
  Widget build(BuildContext context) {
    final s = ProductProfitLossSummary.from(items);
    return ReportKpiBar([
      DashboardStatCard(
          title: isSelection ? 'Selected' : 'Products',
          value: '${s.products}',
          color: reportInk),
      DashboardStatCard(
          title: 'Inventory stock',
          value: _fmtQty(s.inventoryStock),
          color: reportInk),
      DashboardStatCard(
          title: 'Sold quantity',
          value: _fmtQty(s.soldQty),
          color: reportInk),
      DashboardStatCard(
          title: 'Return quantity',
          value: _fmtQty(s.returnQty),
          color: reportInk),
      DashboardStatCard(
          title: s.netProfit >= 0 ? 'Net profit' : 'Net loss',
          value: _fmtAmt(s.netProfit),
          color: s.netProfit >= 0 ? kpiGreen : kpiRed),
    ]);
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Desktop table
// ══════════════════════════════════════════════════════════════════════════════
class _Table extends StatelessWidget {
  final ProductProfitLossState state;
  final ProductProfitLossNotifier notifier;
  const _Table({required this.state, required this.notifier});

  @override
  Widget build(BuildContext context) {
    bool selected(ProductProfitLossModel p) =>
        state.selectedIds.contains(p.productId);

    return ReportDataTable<ProductProfitLossModel>(
      minWidth: 1000,
      items: state.filtered,
      onTap: (p) => notifier.toggleSelect(p.productId),
      isSelected: selected,
      columns: [
        ReportColumn(
          '',
          (p, _) => SizedBox(
            height: 20,
            child: Checkbox(
              value: selected(p),
              onChanged: (_) => notifier.toggleSelect(p.productId),
              activeColor: BranchColor.navy,
            ),
          ),
          flex: 1,
          header: SizedBox(
            height: 18,
            child: Checkbox(
              value: state.allFilteredSelected,
              onChanged: (_) => notifier.toggleSelectAll(),
              activeColor: BranchColor.accent,
              side: const BorderSide(color: BranchColor.onHeader, width: 2),
            ),
          ),
        ),
        ReportColumn(
            'Product',
            (p, _) => ReportTitleCell(p.productName,
                state.categories.isNotEmpty ? p.categoryName : ''),
            flex: 6),
        ReportColumn('Sale price', (p, _) => ReportCell(_fmtAmt(p.salePrice)),
            right: true),
        ReportColumn('Purchase price',
            (p, _) => ReportCell(_fmtAmt(p.purchasePrice), muted: true),
            right: true),
        ReportColumn(
            'Stock',
            (p, _) => ReportCell(_fmtQty(p.inventoryStock),
                color: p.inventoryStock <= 0 ? kpiRed : null),
            flex: 2,
            right: true),
        ReportColumn('Sold', (p, _) => ReportCell(_fmtQty(p.soldQty)),
            flex: 2, right: true),
        ReportColumn('Returned',
            (p, _) => ReportCell(_fmtQty(p.returnQty), muted: true),
            flex: 2, right: true),
        ReportColumn('Net sold', (p, _) => ReportCell(_fmtQty(p.netSoldQty)),
            flex: 2, right: true),
        ReportColumn(
            'Profit / loss',
            (p, _) => ReportCell(_fmtAmt(p.netProfit),
                strong: true, color: p.netProfit < 0 ? kpiRed : null),
            right: true),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Mobile cards
// ══════════════════════════════════════════════════════════════════════════════
class _CardList extends StatelessWidget {
  final ProductProfitLossState state;
  final ProductProfitLossNotifier notifier;
  const _CardList({required this.state, required this.notifier});

  @override
  Widget build(BuildContext context) {
    final items = state.filtered;
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            Checkbox(
              value: state.allFilteredSelected,
              onChanged: (_) => notifier.toggleSelectAll(),
              activeColor: BranchColor.navy,
            ),
            Text(
              state.selectedIds.isEmpty
                  ? 'Select all (${items.length})'
                  : '${state.selectedIds.length} selected',
              style: const TextStyle(fontSize: 12, color: AppColor.textSecondary),
            ),
            const Spacer(),
            if (state.selectedIds.isNotEmpty)
              TextButton(
                  onPressed: notifier.clearSelection,
                  child: const Text('Clear', style: TextStyle(fontSize: 12))),
          ]),
        ),
        const Divider(height: 1, color: _kBorder),
        Expanded(
          child: RefreshIndicator(
            onRefresh: notifier.load,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _Card(
                item: items[i],
                showCategory: state.categories.isNotEmpty,
                selected: state.selectedIds.contains(items[i].productId),
                onToggle: () => notifier.toggleSelect(items[i].productId),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  final ProductProfitLossModel item;
  final bool showCategory;
  final bool selected;
  final VoidCallback onToggle;
  const _Card({
    required this.item,
    required this.showCategory,
    required this.selected,
    required this.onToggle,
  });

  Widget _kv(String k, String v, Color c) => Expanded(
        child: Column(children: [
          Text(v,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(k, style: const TextStyle(fontSize: 9, color: AppColor.textHint)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? BranchColor.navy.withOpacity(0.05) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: selected ? BranchColor.navy.withOpacity(0.5) : _kBorder),
        ),
        padding: const EdgeInsets.fromLTRB(4, 10, 14, 12),
        child: Column(
          children: [
            Row(children: [
              Checkbox(
                value: selected,
                onChanged: (_) => onToggle(),
                activeColor: BranchColor.navy,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700, color: _kInk)),
                    if (showCategory) ...[
                      const SizedBox(height: 2),
                      Text(item.categoryName,
                          style: const TextStyle(
                              fontSize: 11, color: AppColor.textHint)),
                    ],
                  ],
                ),
              ),
              Text(_fmtAmt(item.netProfit),
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _pnlColor(item.netProfit))),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              margin: const EdgeInsets.only(left: 10),
              decoration: BoxDecoration(
                  color: _kBg, borderRadius: BorderRadius.circular(10)),
              child: Column(children: [
                Row(children: [
                  _kv('Sale Price', _fmtAmt(item.salePrice), BranchColor.navy),
                  _kv('Purchase Price', _fmtAmt(item.purchasePrice), _kPurple),
                  _kv('Inventory', _fmtQty(item.inventoryStock),
                      item.inventoryStock <= 0 ? AppColor.error : _kInk),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  _kv('Sold', _fmtQty(item.soldQty), _kBlue),
                  _kv('Returned', _fmtQty(item.returnQty), AppColor.warningDark),
                  _kv('Net Sold', _fmtQty(item.netSoldQty), _kInk),
                ]),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon('sidebar_icons/branch_stock',
                size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text('No product found',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade500)),
            const SizedBox(height: 6),
            Text('Try a different date range or clear filters',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade400)),
          ],
        ),
      );
}
