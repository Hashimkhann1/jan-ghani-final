import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import '../../../common/action/report_refresh_button.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../../core/widget/app_icon.dart';
import '../../../../../../core/widget/dropwdown/app_drop_down.dart';
import '../../../common/export/report_export_button.dart';
import '../../data/service/category_sale_export_sheets.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../data/datasource/category_sale_report_datasource.dart';
import '../../data/model/category_sale_report_model.dart';
import '../provider/category_sale_report_provider.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

class CategorySaleReportScreen extends ConsumerStatefulWidget {
  const CategorySaleReportScreen({super.key, required this.branchId});
  final String branchId;

  @override
  ConsumerState<CategorySaleReportScreen> createState() => _CategorySaleReportScreenState();
}

class _CategorySaleReportScreenState extends ConsumerState<CategorySaleReportScreen> {
  final _dateFmt  = DateFormat('dd MMM yyyy');
  final _fromCtrl = TextEditingController();
  final _toCtrl   = TextEditingController();
  final _amtFmt   = NumberFormat('#,##,###', 'en_IN');

  @override
  void initState() {
    super.initState();
    final state = ref.read(categorySaleReportProvider(widget.branchId));
    _fromCtrl.text = _dateFmt.format(state.fromDate);
    _toCtrl.text   = _dateFmt.format(state.toDate);
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  String _fmtAmt(double v) => 'Rs ${_amtFmt.format(v.toInt())}';
  String _fmtQty(double q) =>
      q % 1 == 0 ? q.toInt().toString() : q.toStringAsFixed(2);

  Future<void> _pickDate(BuildContext context, bool isFrom) async {
    final state = ref.read(categorySaleReportProvider(widget.branchId));
    final init  = isFrom ? state.fromDate : state.toDate;

    final picked = await showDatePicker(
      context:     context,
      initialDate: init,
      firstDate:   DateTime(2024),
      lastDate:    DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: BranchColor.navy),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      final notifier =
      ref.read(categorySaleReportProvider(widget.branchId).notifier);
      if (isFrom) {
        _fromCtrl.text = _dateFmt.format(picked);
        notifier.setFromDate(picked);
      } else {
        _toCtrl.text = _dateFmt.format(picked);
        notifier.setToDate(picked);
      }
    }
  }

  void _openFilters() {
    final provider = categorySaleReportProvider(widget.branchId);
    showReportFilterDialog(
      context: context,
      onReset: () {
        final n = ref.read(provider.notifier);
        n.setToday();
        n.setCategory(null);
        final t = DateTime.now();
        final c = DateTime(t.year, t.month, t.day);
        _fromCtrl.text = _dateFmt.format(c);
        _toCtrl.text   = _dateFmt.format(c);
      },
      content: Consumer(builder: (ctx, ref, _) {
        final state    = ref.watch(provider);
        final notifier = ref.read(provider.notifier);
        final categoryItems = [
          DropdownItem<String?>(
            value: null,
            label: 'All Categories',
            icon:  Icons.category_outlined,
          ),
          ...state.categories.map((c) => DropdownItem<String?>(
                value: c.id,
                label: c.name,
                icon:  Icons.label_outline_rounded,
              )),
        ];
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: _DateField(
                  label:      'Start Date',
                  controller: _fromCtrl,
                  onTap:      () => _pickDate(context, true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DateField(
                  label:      'End Date',
                  controller: _toCtrl,
                  onTap:      () => _pickDate(context, false),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            AppSearchableDropdown<String?>(
              items:      categoryItems,
              value:      state.selectedCategoryId,
              hint:       'All Categories',
              fullWidth:  true,
              prefixIcon: Icons.category_outlined,
              onChanged:  (v) => notifier.setCategory(v),
            ),
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state    = ref.watch(categorySaleReportProvider(widget.branchId));
    final notifier =
    ref.read(categorySaleReportProvider(widget.branchId).notifier);
    final summary  = state.summary;

    ref.listen<CategorySaleReportState>(
        categorySaleReportProvider(widget.branchId), (_, next) {
      if (next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:         Text(next.errorMessage!),
          backgroundColor: AppColor.error,
          behavior:        SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
          action: SnackBarAction(
            label:     'OK',
            textColor: Colors.white,
            onPressed: notifier.clearError,
          ),
        ));
      }
    });

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: ReportAppBar(
        title: 'Category Sale Report',
        actions: [
          ReportFilterButton(range: (state.fromDate, state.toDate), 
            onPressed:   _openFilters,
            activeCount: state.selectedCategoryId != null ? 1 : 0,
          ),
          ReportExportButton(
            fileNamePrefix: 'category_sale_report',
            enabled: state.visibleReports.isNotEmpty,
            loadSheets: () async {
              String? categoryName;
              if (state.selectedCategoryId != null) {
                final m = state.categories
                    .where((c) => c.id == state.selectedCategoryId);
                categoryName = m.isNotEmpty ? m.first.name : null;
              }
              return CategorySaleExportSheets.build(
                reports: state.visibleReports,
                fromDate: state.fromDate,
                toDate: state.toDate,
                categoryName: categoryName,
              );
            },
          ),
          ReportRefreshButton(onPressed: notifier.load),
          TextButton(
            onPressed: () {
              notifier.setToday();
              final today      = DateTime.now();
              final todayClean = DateTime(today.year, today.month, today.day);
              _fromCtrl.text   = _dateFmt.format(todayClean);
              _toCtrl.text     = _dateFmt.format(todayClean);
            },
            child: const Text('Today'),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportKpiBar([
            DashboardStatCard(
                title: 'Categories',
                value: '${summary.totalCategories}',
                color: reportInk),
            DashboardStatCard(
                title: 'Total sale',
                value: _fmtAmt(summary.totalSales),
                color: reportInk),
            DashboardStatCard(
                title: 'Profit',
                value: _fmtAmt(summary.totalProfit),
                color: summary.totalProfit >= 0 ? kpiGreen : kpiRed),
            DashboardStatCard(
                title: 'Quantity',
                value: _fmtQty(summary.totalQuantity),
                color: reportInk),
          ]),
          Expanded(
            child: ReportPanelCard(
              child: state.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : state.visibleReports.isEmpty
                      ? const _EmptyState()
                      : ReportDataTable<CategorySaleReport>(
                          items: state.visibleReports,
                          onTap: (r) => _openCategory(
                            context,
                            report:   r,
                            branchId: widget.branchId,
                            fromDate: state.fromDate,
                            toDate:   state.toDate,
                            fmtAmt:   _fmtAmt,
                            fmtQty:   _fmtQty,
                          ),
                          columns: [
                            ReportColumn('Category',
                                (r, _) => ReportCell(r.categoryName),
                                flex: 6),
                            ReportColumn('Invoices',
                                (r, _) => ReportCell('${r.invoiceCount}'),
                                flex: 2, right: true),
                            ReportColumn(
                                'Quantity',
                                (r, _) =>
                                    ReportCell(_fmtQty(r.totalQuantity)),
                                flex: 2, right: true),
                            ReportColumn(
                                'Sales',
                                (r, _) => ReportCell(_fmtAmt(r.totalSales),
                                    strong: true),
                                right: true, mobileMain: true),
                            ReportColumn(
                                'Profit',
                                (r, _) => ReportCell(_fmtAmt(r.totalProfit),
                                    color:
                                        r.totalProfit < 0 ? kpiRed : null),
                                right: true),
                            ReportColumn(
                                'Margin',
                                (r, _) => ReportCell(
                                    '${(r.totalSales > 0 ? r.totalProfit / r.totalSales * 100 : 0).toStringAsFixed(1)}%',
                                    muted: true),
                                flex: 2, right: true),
                          ],
                        ),
            ),
          ),
        ],
      ),
    );
  }
}


// ═══════════════════════════════════════════════════════════
//  Shared Widgets (same as sale report)
// ═══════════════════════════════════════════════════════════

class _DateField extends StatelessWidget {
  final String                label;
  final TextEditingController controller;
  final VoidCallback          onTap;

  const _DateField({
    required this.label,
    required this.controller,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) =>
      ReportDateField(label: label, value: controller.text, onTap: onTap);
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon('ic_top_products',
            size: 64, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        Text('Koi category nahi mili',
            style: TextStyle(
                fontSize:   16,
                fontWeight: FontWeight.w600,
                color:      Colors.grey.shade500)),
        const SizedBox(height: 6),
        Text('Date range ya category filter change karein',
            style: TextStyle(
                fontSize: 13, color: Colors.grey.shade400)),
      ],
    ),
  );
}

void _openCategory(
  BuildContext context, {
  required CategorySaleReport report,
  required String branchId,
  required DateTime fromDate,
  required DateTime toDate,
  required String Function(double) fmtAmt,
  required String Function(double) fmtQty,
}) {
  showReportPanel(
    context,
    title: report.categoryName,
    children: [
      ReportDetailField('Invoices', '${report.invoiceCount}'),
      ReportDetailField('Qty', fmtQty(report.totalQuantity)),
      ReportDetailField('Sales', fmtAmt(report.totalSales)),
      ReportDetailField('Profit', fmtAmt(report.totalProfit)),
      const SizedBox(height: 14),
      ReportAsyncTable<CategoryProductSale>(
        load: () => CategorySaleReportDatasource(branchId: branchId)
            .getCategoryProducts(
                categoryId: report.categoryId,
                fromDate: fromDate,
                toDate: toDate),
        section: (products) => ReportSection(
          name: 'Products',
          title: 'Products',
          columns: const ['Product', 'Qty', 'Sales', 'Profit'],
          rows: [
            for (final p in products)
              [
                p.productName,
                fmtQty(p.totalQuantity),
                fmtAmt(p.totalSales),
                fmtAmt(p.totalProfit),
              ],
          ],
          textCols: const {0},
        ),
      ),
    ],
  );
}
