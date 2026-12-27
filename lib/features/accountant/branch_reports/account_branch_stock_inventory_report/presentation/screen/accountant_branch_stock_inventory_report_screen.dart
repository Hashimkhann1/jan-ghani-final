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
import '../../data/model/accountant_branch_stock_inventory_model.dart';
import '../../data/service/accountant_branch_inventory_excel_service.dart';
import '../../data/service/accountant_branch_inventory_pdf_service.dart';
import '../provider/accountant_branch_stock_inventory_provider.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

class AccountantBranchInventoryReportScreen extends ConsumerStatefulWidget {
  const AccountantBranchInventoryReportScreen({super.key, required this.branchId});
  final String branchId;

  @override
  ConsumerState<AccountantBranchInventoryReportScreen> createState() =>
      _AccountantBranchInventoryReportScreenState();
}

class _AccountantBranchInventoryReportScreenState
    extends ConsumerState<AccountantBranchInventoryReportScreen> {
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _loadingMore = false;
  final _amtFmt = NumberFormat('#,##,###.##', 'en_IN');

  String _fmtAmt(double v) => 'Rs ${_amtFmt.format(v)}';
  String _fmtQty(double q) => q.toStringAsFixed(2);
  bool _isDesktop(BuildContext ctx) => MediaQuery.of(ctx).size.width >= 800;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  /// Neeche pohanchne par agle 20 products spinner ke saath load karo.
  Future<void> _onScroll() async {
    if (_loadingMore || !_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels < pos.maxScrollExtent - 200) return;
    final notifier = ref.read(accountantBranchInventoryProvider(widget.branchId).notifier);
    if (!ref.read(accountantBranchInventoryProvider(widget.branchId)).hasNextPage) return;
    setState(() => _loadingMore = true);
    await Future.delayed(const Duration(milliseconds: 400));
    notifier.nextPage();
    if (mounted) setState(() => _loadingMore = false);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openFilters() {
    final provider = accountantBranchInventoryProvider(widget.branchId);
    showReportFilterDialog(
      context: context,
      onReset: () {
        final n = ref.read(provider.notifier);
        _searchCtrl.clear();
        n.search('');
        n.setCategoryFilter(null);
        n.setStockFilter(null);
        if (ref.read(provider).deadStockOnly) n.toggleDeadStockOnly();
      },
      content: Consumer(builder: (ctx, ref, _) {
        final state    = ref.watch(provider);
        final notifier = ref.read(provider.notifier);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _searchCtrl,
              onChanged: notifier.search,
              style: const TextStyle(fontSize: 14),
              cursorHeight: 16,
              decoration: InputDecoration(
                hintText: 'Product name, SKU or barcode...',
                hintStyle: const TextStyle(fontSize: 13, color: AppColor.textHint),
                prefixIcon: const AppIcon('ic_search', size: 20, color: BranchColor.navy),
                suffixIcon: state.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const AppIcon('ic_clear', size: 18, color: AppColor.textHint),
                        onPressed: () {
                          _searchCtrl.clear();
                          notifier.search('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColor.grey100,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColor.grey200)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: BranchColor.navy, width: 1.5)),
              ),
            ),
            const SizedBox(height: 12),
            AppSearchableDropdown<String?>(
              items: _categoryDropdownItems(state.categories),
              value: state.categoryFilter,
              hint: 'Category',
              prefixIcon: Icons.category_outlined,
              fullWidth: true,
              onChanged: notifier.setCategoryFilter,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FilterChip(label: 'All', selected: state.stockFilter == null, color: BranchColor.navy, onTap: () => notifier.setStockFilter(null)),
                _FilterChip(
                  label: 'In Stock',
                  selected: state.stockFilter == StockStatus.inStock,
                  color: AppColor.success,
                  onTap: () => notifier.setStockFilter(state.stockFilter == StockStatus.inStock ? null : StockStatus.inStock),
                ),
                _FilterChip(
                  label: 'Low Stock',
                  selected: state.stockFilter == StockStatus.lowStock,
                  color: AppColor.warning,
                  onTap: () => notifier.setStockFilter(state.stockFilter == StockStatus.lowStock ? null : StockStatus.lowStock),
                ),
                _FilterChip(
                  label: 'Out of Stock',
                  selected: state.stockFilter == StockStatus.outOfStock,
                  color: AppColor.error,
                  onTap: () => notifier.setStockFilter(state.stockFilter == StockStatus.outOfStock ? null : StockStatus.outOfStock),
                ),
                _FilterChip(
                  label: 'Diet Product',
                  selected: state.deadStockOnly,
                  color: const Color(0xFF8B5CF6),
                  onTap: notifier.toggleDeadStockOnly,
                ),
              ],
            ),
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(accountantBranchInventoryProvider(widget.branchId));
    final notifier = ref.read(accountantBranchInventoryProvider(widget.branchId).notifier);
    final desktop = _isDesktop(context);

    ref.listen<AccountantBranchInventoryState>(
      accountantBranchInventoryProvider(widget.branchId),
          (_, next) {
        if (next.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(next.errorMessage!),
            backgroundColor: AppColor.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            action: SnackBarAction(
              label: 'OK',
              textColor: Colors.white,
              onPressed: notifier.clearError,
            ),
          ));
        }
      },
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: desktop
          ? _DesktopLayout(
        state: state,
        notifier: notifier,
        searchCtrl: _searchCtrl,
        fmtAmt: _fmtAmt,
        fmtQty: _fmtQty,
        onFilters: _openFilters,
        scrollCtrl: _scrollCtrl,
        loadingMore: _loadingMore,
      )
          : _MobileLayout(
        state: state,
        notifier: notifier,
        searchCtrl: _searchCtrl,
        fmtAmt: _fmtAmt,
        fmtQty: _fmtQty,
        onFilters: _openFilters,
        scrollCtrl: _scrollCtrl,
        loadingMore: _loadingMore,
      ),
    );
  }
}

// Helper: build category dropdown items (shared by desktop + mobile)
List<DropdownItem<String?>> _categoryDropdownItems(List<CategoryModel> categories) {
  return [
    const DropdownItem<String?>(value: null, label: 'All Categories', icon: Icons.apps_rounded),
    ...categories.map((c) => DropdownItem<String?>(
      value: c.id,
      label: c.name,
      icon: Icons.category_outlined,
    )),
  ];
}

// Export PDF — hamesha state.filtered (current applied filters) use karta hai
Future<void> _exportPdf(BuildContext context, AccountantBranchInventoryState state) async {
  try {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Generating PDF...'),
      duration: Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
    ));

    String? categoryName;
    if (state.categoryFilter != null) {
      final match = state.categories.where((c) => c.id == state.categoryFilter);
      categoryName = match.isNotEmpty ? match.first.name : null;
    }

    await AccountantBranchInventoryPdfService.exportAndShare(
      items: state.filtered,
      categoryName: categoryName,
      stockFilter: state.stockFilter,
      deadStockOnly: state.deadStockOnly,
      searchQuery: state.searchQuery,
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Export failed: $e'),
        backgroundColor: AppColor.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }
}

// Sheets for the export button — same rule as the PDF: state.filtered
// (what's on screen).
Future<List<ExcelSheetData>> _exportSheets(
  AccountantBranchInventoryState state,
  dynamic notifier,
) async {
  if (state.filtered.isEmpty) return const [];

  String? categoryName;
  if (state.categoryFilter != null) {
    final match = state.categories.where((c) => c.id == state.categoryFilter);
    categoryName = match.isNotEmpty ? match.first.name : null;
  }

  final branchName = await notifier.fetchBranchName() as String;
  return AccountantBranchInventoryExcelService.exportSheets(
    items: state.filtered,
    branchName: branchName,
    categoryName: categoryName,
    stockFilter: state.stockFilter,
    deadStockOnly: state.deadStockOnly,
    searchQuery: state.searchQuery,
  );
}

Widget _exportButton(
  BuildContext context,
  AccountantBranchInventoryState state,
  dynamic notifier, {
  bool filled = false,
}) =>
    ReportExportButton(
      fileNamePrefix: 'inventory_report',
      filled: filled,
      loadSheets: () => _exportSheets(state, notifier),
      customPdf: () => _exportPdf(context, state),
    );

// ══════════════════════════════════════════════════════════════════════════════
// DESKTOP LAYOUT
// ══════════════════════════════════════════════════════════════════════════════
class _DesktopLayout extends StatelessWidget {
  final AccountantBranchInventoryState state;
  final dynamic notifier;
  final TextEditingController searchCtrl;
  final String Function(double) fmtAmt;
  final String Function(double) fmtQty;
  final VoidCallback onFilters;
  final ScrollController scrollCtrl;
  final bool loadingMore;

  const _DesktopLayout({
    required this.state,
    required this.notifier,
    required this.searchCtrl,
    required this.fmtAmt,
    required this.fmtQty,
    required this.onFilters,
    required this.scrollCtrl,
    required this.loadingMore,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportAppBar(
          title: 'Inventory Report',
          actions: [
            ReportFilterButton(
              onPressed:   onFilters,
              activeCount: _activeFilterCount(state),
            ),
            _exportButton(context, state, notifier, filled: true),
            ReportRefreshButton(onPressed: notifier.load),
          ],
        ),
        // Values hamesha filtered list se
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: _ValuesRow(
            items: state.filtered,
            stockFilter: state.stockFilter,
            deadStockOnly: state.deadStockOnly,
            categoryFilter: state.categoryFilter,
            fmtAmt: fmtAmt,
            fmtQty: fmtQty,
          ),
        ),
        Expanded(
          child: ReportPanelCard(
            child: Column(children: [
              ReportToolbar(
                leading: [
                  for (final t in const [
                    (null, 'All'),
                    (StockStatus.inStock, 'In stock'),
                    (StockStatus.lowStock, 'Low stock'),
                    (StockStatus.outOfStock, 'Out of stock'),
                  ])
                    ReportTab(
                      label: t.$2,
                      selected: state.stockFilter == t.$1,
                      onTap: () => notifier.setStockFilter(t.$1),
                    ),
                  ReportTab(
                    label: 'Diet product',
                    selected: state.deadStockOnly,
                    onTap: notifier.toggleDeadStockOnly,
                  ),
                ],
                trailing: [
                  Text('${state.filtered.length} products',
                      style: const TextStyle(
                          fontSize: 12, color: reportMuted)),
                  ReportSearchField(
                    controller: searchCtrl,
                    onChanged: notifier.search,
                    hint: 'Search product, SKU or barcode',
                  ),
                ],
              ),
              Expanded(
                child: state.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : state.filtered.isEmpty
                        ? const _EmptyState()
                        : _InventoryTable(
                            items: state.pageItems,
                            fmtAmt: fmtAmt,
                            fmtQty: fmtQty,
                            controller: scrollCtrl,
                            loadingMore: loadingMore),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _InventoryTable extends StatelessWidget {
  final List<AccountantBranchInventoryModel> items;
  final String Function(double) fmtAmt;
  final String Function(double) fmtQty;
  final ScrollController controller;
  final bool loadingMore;

  const _InventoryTable(
      {required this.items,
      required this.fmtAmt,
      required this.fmtQty,
      required this.controller,
      required this.loadingMore});

  @override
  Widget build(BuildContext context) =>
      ReportDataTable<AccountantBranchInventoryModel>(
        minWidth: 900,
        items: items,
        controller: controller,
        footer: loadingMore ? const _LoadMoreSpinner() : null,
        columns: [
          ReportColumn('Product',
              (p, _) => ReportTitleCell(p.productName, p.categoryName),
              flex: 6),
          ReportColumn('SKU', (p, _) => ReportCell(p.sku, muted: true)),
          ReportColumn(
              'Stock',
              (p, _) => ReportCell('${fmtQty(p.stock)} ${p.unit}',
                  strong: true),
              right: true),
          ReportColumn(
              'Min / max',
              (p, _) => ReportCell(
                  '${fmtQty(p.minStock)} / ${fmtQty(p.maxStock)}',
                  muted: true),
              right: true),
          ReportColumn('Purchase',
              (p, _) => ReportCell(fmtAmt(p.purchasePrice)), right: true),
          ReportColumn(
              'Sale', (p, _) => ReportCell(fmtAmt(p.salePrice)), right: true),
          ReportColumn('Wholesale',
              (p, _) => ReportCell(fmtAmt(p.wholesalePrice)), right: true),
          ReportColumn(
              'Status',
              (p, _) => switch (p.stockStatus) {
                    StockStatus.inStock =>
                      const ReportCell('In stock', muted: true),
                    StockStatus.lowStock =>
                      const ReportCell('Low stock', color: kpiAmber),
                    StockStatus.outOfStock =>
                      const ReportCell('Out of stock', color: kpiRed),
                  }),
        ],
      );
}

// ══════════════════════════════════════════════════════════════════════════════
// MOBILE LAYOUT
// ══════════════════════════════════════════════════════════════════════════════
int _activeFilterCount(AccountantBranchInventoryState s) =>
    (s.searchQuery.isNotEmpty ? 1 : 0) +
    (s.categoryFilter != null ? 1 : 0) +
    (s.stockFilter != null ? 1 : 0) +
    (s.deadStockOnly ? 1 : 0);

class _MobileLayout extends StatelessWidget {
  final AccountantBranchInventoryState state;
  final dynamic notifier;
  final TextEditingController searchCtrl;
  final String Function(double) fmtAmt;
  final String Function(double) fmtQty;
  final VoidCallback onFilters;
  final ScrollController scrollCtrl;
  final bool loadingMore;

  const _MobileLayout({
    required this.state,
    required this.notifier,
    required this.searchCtrl,
    required this.fmtAmt,
    required this.fmtQty,
    required this.onFilters,
    required this.scrollCtrl,
    required this.loadingMore,
  });

  @override
  Widget build(BuildContext context) {
    final s = state.summary;
    final items = state.filtered.isEmpty ? const [] : state.pageItems;

    void only(StockStatus? status) {
      if (state.deadStockOnly) notifier.toggleDeadStockOnly();
      notifier.setStockFilter(status);
    }

    ReportTab tab(String label, int count, StockStatus? status) => ReportTab(
          label: '$label $count',
          selected: !state.deadStockOnly && state.stockFilter == status,
          onTap: () => only(status),
        );

    // Cards, search aur tabs list ke saath hi scroll hote hain.
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Values hamesha filtered list se
        _ValuesRow(
          items: state.filtered,
          stockFilter: state.stockFilter,
          deadStockOnly: state.deadStockOnly,
          categoryFilter: state.categoryFilter,
          fmtAmt: fmtAmt,
          fmtQty: fmtQty,
        ),
        const SizedBox(height: 12),
        ReportSearchField(
          controller: searchCtrl,
          onChanged: notifier.search,
          hint: 'Search product, SKU or barcode',
          width: double.infinity,
        ),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            tab('All', s.totalProducts, null),
            tab('In stock', s.inStock, StockStatus.inStock),
            tab('Low', s.lowStock, StockStatus.lowStock),
            tab('Out', s.outOfStock, StockStatus.outOfStock),
            ReportTab(
              label: 'Diet product ${s.deadStock}',
              selected: state.deadStockOnly,
              onTap: () {
                notifier.setStockFilter(null);
                if (!state.deadStockOnly) notifier.toggleDeadStockOnly();
              },
            ),
          ]),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: reportBackground,
      appBar: ReportAppBar(
        title: 'Inventory Report',
        actions: [
          ReportFilterButton(
            onPressed:   onFilters,
            activeCount: _activeFilterCount(state),
          ),
          _exportButton(context, state, notifier),
          ReportRefreshButton(onPressed: notifier.load),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: notifier.load,
                    child: ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      itemCount: items.isEmpty ? 2 : items.length + 1 + (loadingMore ? 1 : 0),
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        if (i == 0) return header;
                        if (items.isNotEmpty && i > items.length) {
                          return const _LoadMoreSpinner();
                        }
                        if (items.isEmpty) {
                          return const Padding(
                            padding: EdgeInsets.only(top: 40),
                            child: _EmptyState(),
                          );
                        }
                        return _InventoryCard(
                          key: PageStorageKey<Object>(items[i - 1]),
                          item: items[i - 1],
                          fmtAmt: fmtAmt,
                          fmtQty: fmtQty,
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Values Row (shared)
// ══════════════════════════════════════════════════════════════════════════════
class _ValuesRow extends StatelessWidget {
  final List<AccountantBranchInventoryModel> items;
  final StockStatus? stockFilter;
  final bool deadStockOnly;
  final String? categoryFilter;
  final String Function(double) fmtAmt;
  final String Function(double) fmtQty;

  const _ValuesRow({
    required this.items,
    required this.stockFilter,
    required this.deadStockOnly,
    required this.categoryFilter,
    required this.fmtAmt,
    required this.fmtQty,
  });

  @override
  Widget build(BuildContext context) {
    final qty      = items.fold<double>(0, (s, i) => s + i.stock);
    final saleVal  = items.fold<double>(0, (s, i) => s + (i.stock * i.salePrice));
    final purchaseVal = items.fold<double>(0, (s, i) => s + (i.stock * i.purchasePrice));

    final prefix = deadStockOnly
        ? 'Diet product'
        : switch (stockFilter) {
            StockStatus.inStock    => 'In stock',
            StockStatus.lowStock   => 'Low stock',
            StockStatus.outOfStock => 'Out of stock',
            _ => categoryFilter != null ? 'Category' : 'Total',
          };

    DashboardStatCard card(String title, String value) =>
        DashboardStatCard(title: title, value: value, color: reportInk);

    return ReportKpiBar([
      card('$prefix products', '${items.length}'),
      card('$prefix quantity', fmtQty(qty)),
      card('Purchase value', fmtAmt(purchaseVal)),
      card('Sale value', fmtAmt(saleVal)),
    ], padding: EdgeInsets.zero);
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Inventory Card (Mobile)
// ══════════════════════════════════════════════════════════════════════════════
class _InventoryCard extends StatelessWidget {
  final AccountantBranchInventoryModel item;
  final String Function(double) fmtAmt;
  final String Function(double) fmtQty;

  const _InventoryCard(
      {super.key,
      required this.item,
      required this.fmtAmt,
      required this.fmtQty});

  @override
  Widget build(BuildContext context) {
    final (status, color) = switch (item.stockStatus) {
      StockStatus.inStock => ('In stock', reportMuted),
      StockStatus.lowStock => ('Low stock', kpiAmber),
      StockStatus.outOfStock => ('Out of stock', kpiRed),
    };

    return ReportPanelCard(
      margin: EdgeInsets.zero,
      child: ReportExpandTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: BranchColor.navy,
            borderRadius: BorderRadius.circular(reportRadius),
          ),
          child: const AppIcon('ic_total_products',
              size: 20, color: Colors.white),
        ),
        title: Text(item.productName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: reportInk)),
        subtitle: item.sku,
        value: ReportCell('${fmtQty(item.stock)} ${item.unit}', strong: true),
        caption: Text(status, style: TextStyle(fontSize: 11, color: color)),
        details: [
          ('Category', ReportCell(item.categoryName)),
          if (item.minStock > 0 || item.maxStock > 0)
            (
              'Min / max',
              ReportCell(
                  '${fmtQty(item.minStock)} / ${fmtQty(item.maxStock)}')
            ),
          ('Purchase price', ReportCell(fmtAmt(item.purchasePrice))),
          ('Sale price', ReportCell(fmtAmt(item.salePrice))),
          ('Wholesale price', ReportCell(fmtAmt(item.wholesalePrice))),
          if (item.isDeadStock)
            ('Diet product', const ReportCell('No sale today')),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.selected, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? color : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: selected ? color : AppColor.grey200, width: 1.5),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: selected ? Colors.white : AppColor.textSecondary)),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon('sidebar_icons/branch_stock', size: 64, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        Text('No product found',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.grey.shade500)),
        const SizedBox(height: 6),
        Text('Try a different search or clear filters',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade400)),
      ],
    ),
  );
}


class _LoadMoreSpinner extends StatelessWidget {
  const _LoadMoreSpinner();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5)),
        ),
      );
}
