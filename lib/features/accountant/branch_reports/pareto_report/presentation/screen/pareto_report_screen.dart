import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import '../../../common/action/report_refresh_button.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../../core/widget/app_icon.dart';
import '../../../common/export/report_export_button.dart';
import '../../data/service/pareto_export_sheets.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../data/model/pareto_report_model.dart';
import '../provider/pareto_report_provider.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

const _kWideBreakpoint = 900.0;

// ── Helpers ───────────────────────────────────────────────
final _amtFmt  = NumberFormat('#,##,###', 'en_IN');
String _fmt(double v) => 'Rs ${_amtFmt.format(v.toInt())}';
String _pct(double part, double total) =>
    total > 0 ? (part / total * 100).toStringAsFixed(1) : '0.0';

// ═══════════════════════════════════════════════════════════
// MAIN SCREEN
// ═══════════════════════════════════════════════════════════
class ParetoReportScreen extends ConsumerWidget {
  final String branchId;
  const ParetoReportScreen({super.key, required this.branchId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state    = ref.watch(paretoReportProvider(branchId));
    final notifier = ref.read(paretoReportProvider(branchId).notifier);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F8FC),
        appBar: ReportAppBar(
          title: 'Pareto Report (80/20)',
          actions: [
            ReportFilterButton(
              onPressed: () => showReportFilterDialog(
                context: context,
                content: Consumer(builder: (ctx, ref, _) {
                  final st = ref.watch(paretoReportProvider(branchId));
                  return _DateFilterBar(
                    startDate: st.startDate,
                    endDate:   st.endDate,
                    onChanged: notifier.setDateRange,
                    compact:   true,
                  );
                }),
              ),
            ),
            ReportExportButton(
              fileNamePrefix: 'pareto_report',
              enabled: !state.isLoading,
              loadSheets: () async => ParetoExportSheets.build(
                data: state.data,
                startDate: state.startDate,
                endDate: state.endDate,
              ),
            ),
            ReportRefreshButton(onPressed: notifier.load),
          ],
          bottom: const _ParetoTabBar(),
        ),
        body: Column(
          children: [
            // ── Content ──────────────────────────────────
            Expanded(
              child: state.isLoading
                  ? const Center(child: CircularProgressIndicator(color: BranchColor.navy))
                  : state.errorMessage != null
                  ? _ErrorView(
                message: state.errorMessage!,
                onRetry: notifier.load,
              )
                  : LayoutBuilder(
                builder: (context, constraints) {
                  final isWide =
                      constraints.maxWidth >= _kWideBreakpoint;
                  return TabBarView(
                    children: [
                      _ProductTab(
                        products: state.data.products,
                        summary:  state.data.summary,
                        isWide:   isWide,
                      ),
                      _CustomerSalesTab(
                        customers: state.data.salesCustomers,
                        summary:   state.data.summary,
                        isWide:    isWide,
                      ),
                      _CustomerBalanceTab(
                        customers: state.data.balanceCustomers,
                        summary:   state.data.summary,
                        isWide:    isWide,
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// TAB BAR — pill segmented control, each tab keeps its own accent
// color (matches the Products / Customers / Balance color coding
// used throughout the rest of the report) instead of a single flat
// underline indicator.
// ═══════════════════════════════════════════════════════════
class _TabSpec {
  final String icon;
  final String label;
  final Color  color;
  const _TabSpec(this.icon, this.label, this.color);
}

const _paretoTabs = [
  _TabSpec('ic_total_products', 'Products', BranchColor.navy),
  _TabSpec('ic_top_customers', 'Customers', AppColor.success),
  _TabSpec('ic_net_amount', 'Balance', AppColor.error),
];

class _ParetoTabBar extends StatelessWidget implements PreferredSizeWidget {
  const _ParetoTabBar();

  @override
  Size get preferredSize => const Size.fromHeight(40);

  @override
  Widget build(BuildContext context) => TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicatorColor: BranchColor.navy,
        labelColor: reportInk,
        unselectedLabelColor: reportMuted,
        dividerHeight: 0,
        tabs: [for (final t in _paretoTabs) Tab(height: 40, text: t.label)],
      );
}

// ═══════════════════════════════════════════════════════════
// DATE FILTER BAR
// ═══════════════════════════════════════════════════════════
class _DateFilterBar extends StatelessWidget {
  final DateTime startDate;
  final DateTime endDate;
  final void Function(DateTime, DateTime) onChanged;
  final bool compact;

  const _DateFilterBar({
    required this.startDate,
    required this.endDate,
    required this.onChanged,
    this.compact = false,
  });

  Future<void> _pick(BuildContext context, bool isStart) async {
    final now    = DateTime.now();
    final picked = await showDatePicker(
      context:      context,
      initialDate:  isStart ? startDate : endDate,
      firstDate:    DateTime(2020),
      lastDate:     now,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: BranchColor.navy,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;

    if (isStart) {
      onChanged(picked, picked.isAfter(endDate) ? picked : endDate);
    } else {
      onChanged(picked.isBefore(startDate) ? picked : startDate, picked);
    }
  }

  void _applyQuick(String range) {
    final now = DateTime.now();
    DateTime start;
    switch (range) {
      case 'today':
        start = DateTime(now.year, now.month, now.day);
        break;
      case 'week':
        start = now.subtract(const Duration(days: 6));
        break;
      case 'month':
        start = DateTime(now.year, now.month, 1);
        break;
      case '3months':
        start = DateTime(now.year, now.month - 2, 1);
        break;
      case 'year':
        start = DateTime(now.year, 1, 1);
        break;
      default:
        start = DateTime(now.year, now.month, 1);
    }
    onChanged(start, now);
  }

  @override
  Widget build(BuildContext context) {
    final isWide =
        !compact && MediaQuery.of(context).size.width >= _kWideBreakpoint;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: isWide
          ? Row(
        children: [
          // Date pickers
          _DatePickerField(
            label: 'From',
            date:  startDate,
            icon:  'ic_calendar',
            onTap: () => _pick(context, true),
          ),
          const SizedBox(width: 10),
          _DatePickerField(
            label: 'To',
            date:  endDate,
            icon:  'ic_calendar',
            onTap: () => _pick(context, false),
          ),
          const SizedBox(width: 16),
          // Quick filters
          ..._quickChips(context),
        ],
      )
          : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _DatePickerField(
                  label: 'From',
                  date:  startDate,
                  icon:  'ic_calendar',
                  onTap: () => _pick(context, true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _DatePickerField(
                  label: 'To',
                  date:  endDate,
                  icon:  'ic_calendar',
                  onTap: () => _pick(context, false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: _quickChips(context)),
          ),
        ],
      ),
    );
  }

  List<Widget> _quickChips(BuildContext context) {
    final chips = [
      ('today',   'Today'),
      ('week',    'This Week'),
      ('month',   'This Month'),
      ('3months', '3 Months'),
      ('year',    'This Year'),
    ];
    return chips.map((c) {
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ActionChip(
          label: Text(c.$2,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
          backgroundColor: BranchColor.navy.withOpacity(0.06),
          side: BorderSide(color: BranchColor.navy.withOpacity(0.3)),
          labelStyle: const TextStyle(color: BranchColor.navy),
          onPressed: () => _applyQuick(c.$1),
        ),
      );
    }).toList();
  }
}

class _DatePickerField extends StatelessWidget {
  final String   label;
  final DateTime date;
  final String   icon;
  final VoidCallback onTap;

  const _DatePickerField({
    required this.label,
    required this.date,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) =>
      ReportDateField(label: label, value: DateFormat('d MMM yyyy').format(date), onTap: onTap);
}

// ═══════════════════════════════════════════════════════════
// TAB 1 — Products  (sirf TOP 20%)
// ═══════════════════════════════════════════════════════════
class _ProductTab extends StatelessWidget {
  final List<ParetoProductModel> products;
  final ParetoReportSummary      summary;
  final bool                     isWide;

  const _ProductTab({
    required this.products,
    required this.summary,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SimpleStatsBar(
          items: [
            _StatBarItem('Total Sale', _fmt(summary.totalRevenue),  BranchColor.navy),
            _StatBarItem('Revenue',    _fmt(summary.paretoRevenue), AppColor.success),
            _StatBarItem('Profit',     _fmt(summary.paretoProfit),  AppColor.warning),
          ],
        ),
        _ParetoLabel(
          label:
          'Top ${summary.paretoProductCount} products → ${_pct(summary.paretoRevenue, summary.totalRevenue)}% revenue  •  ${_pct(summary.paretoProfit, summary.totalProfit)}% profit',
          color: BranchColor.navy,
        ),
        Expanded(
          child: products.isEmpty
              ? const _EmptyState(
            icon:     'ic_total_products',
            message:  'No products found',
            subtitle: 'Try a different date range',
          )
              : isWide
              ? _ProductWebTable(products: products, summary: summary)
              : _ProductMobileList(products: products, summary: summary),
        ),
      ],
    );
  }
}

class _ProductWebTable extends StatelessWidget {
  final List<ParetoProductModel> products;
  final ParetoReportSummary      summary;

  const _ProductWebTable({required this.products, required this.summary});

  @override
  Widget build(BuildContext context) {
    String share(double v, double total) =>
        '${(total > 0 ? v / total * 100 : 0).toStringAsFixed(1)}%';
    return ReportPanelCard(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: ReportDataTable<ParetoProductModel>(
        items: products,
        columns: [
          ReportColumn('#', (p, i) => ReportCell('${i + 1}', muted: true),
              flex: 1),
          ReportColumn(
              'Product', (p, _) => ReportTitleCell(p.productName, p.sku),
              flex: 6),
          ReportColumn('Revenue',
              (p, _) => ReportCell(_fmt(p.totalRevenue), strong: true),
              right: true),
          ReportColumn(
              'Rev %',
              (p, _) => ReportCell(
                  share(p.totalRevenue, summary.totalRevenue),
                  muted: true),
              flex: 2, right: true),
          ReportColumn(
              'Profit',
              (p, _) => ReportCell(_fmt(p.totalProfit),
                  color: p.totalProfit < 0 ? kpiRed : null),
              right: true),
          ReportColumn(
              'Profit %',
              (p, _) => ReportCell(share(p.totalProfit, summary.totalProfit),
                  muted: true),
              flex: 2, right: true),
          ReportColumn(
              'Qty', (p, _) => ReportCell('${p.totalQty.toInt()}'),
              flex: 2, right: true),
        ],
      ),
    );
  }
}

class _ProductMobileList extends StatelessWidget {
  final List<ParetoProductModel> products;
  final ParetoReportSummary      summary;

  const _ProductMobileList({required this.products, required this.summary});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: products.length,
      itemBuilder: (context, i) {
        final p      = products[i];
        final revPct = summary.totalRevenue > 0
            ? p.totalRevenue / summary.totalRevenue * 100 : 0.0;

        return _MobileCard(
          rank:  i + 1,
          color: BranchColor.navy,
          bgColor: BranchColor.navy.withOpacity(0.05),
          title: p.productName,
          subtitle: p.sku,
          progress: (p.totalRevenue / (summary.totalRevenue > 0 ? summary.totalRevenue : 1)).clamp(0.0, 1.0),
          stats: [
            _StatItem('Revenue', _fmt(p.totalRevenue), AppColor.success),
            _StatItem('Profit',  _fmt(p.totalProfit),
                p.totalProfit >= 0 ? AppColor.success : AppColor.error),
            _StatItem('Qty',     p.totalQty.toInt().toString(), AppColor.textSecondary),
          ],
          badge: '${revPct.toStringAsFixed(1)}% of revenue',
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
// TAB 2 — Customer Sales  (sirf TOP 20%)
// ═══════════════════════════════════════════════════════════
class _CustomerSalesTab extends StatelessWidget {
  final List<ParetoCustomerSalesModel> customers;
  final ParetoReportSummary            summary;
  final bool                           isWide;

  const _CustomerSalesTab({
    required this.customers,
    required this.summary,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SimpleStatsBar(
          items: [
            _StatBarItem('Total Sales',   _fmt(summary.totalSalesAmount),  AppColor.success),
            _StatBarItem('Top 20% Sales', _fmt(summary.paretoSalesAmount), AppColor.info),
          ],
        ),
        _ParetoLabel(
          label:
          'Top ${summary.paretoSalesCustomerCount} customers → ${_pct(summary.paretoSalesAmount, summary.totalSalesAmount)}% of total sales',
          color: AppColor.success,
        ),
        Expanded(
          child: customers.isEmpty
              ? const _EmptyState(
            icon:     'ic_top_customers',
            message:  'No customers found',
            subtitle: 'Try a different date range',
          )
              : isWide
              ? _CustSalesWebTable(customers: customers, summary: summary)
              : _CustSalesMobileList(customers: customers, summary: summary),
        ),
      ],
    );
  }
}

class _CustSalesWebTable extends StatelessWidget {
  final List<ParetoCustomerSalesModel> customers;
  final ParetoReportSummary            summary;

  const _CustSalesWebTable({required this.customers, required this.summary});

  @override
  Widget build(BuildContext context) => ReportPanelCard(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: ReportDataTable<ParetoCustomerSalesModel>(
          minWidth: 640,
          items: customers,
          columns: [
            ReportColumn('#', (c, i) => ReportCell('${i + 1}', muted: true),
                flex: 1),
            ReportColumn('Customer', (c, _) => ReportCell(c.customerName),
                flex: 6),
            ReportColumn('Phone', (c, _) => ReportCell(c.phone, muted: true)),
            ReportColumn('Total sales',
                (c, _) => ReportCell(_fmt(c.totalSales), strong: true),
                right: true),
            ReportColumn(
                'Share',
                (c, _) => ReportCell(
                    '${(summary.totalSalesAmount > 0 ? c.totalSales / summary.totalSalesAmount * 100 : 0).toStringAsFixed(1)}%',
                    muted: true),
                flex: 2, right: true),
          ],
        ),
      );
}

class _CustSalesMobileList extends StatelessWidget {
  final List<ParetoCustomerSalesModel> customers;
  final ParetoReportSummary            summary;

  const _CustSalesMobileList({required this.customers, required this.summary});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: customers.length,
      itemBuilder: (context, i) {
        final c   = customers[i];
        final pct = summary.totalSalesAmount > 0
            ? c.totalSales / summary.totalSalesAmount * 100 : 0.0;

        return _MobileCard(
          rank:    i + 1,
          color:   AppColor.success,
          bgColor: AppColor.success.withOpacity(0.05),
          title:   c.customerName,
          subtitle: c.phone.isEmpty ? null : c.phone,
          progress: (c.totalSales / (summary.totalSalesAmount > 0 ? summary.totalSalesAmount : 1)).clamp(0.0, 1.0),
          stats: [
            _StatItem('Sales', _fmt(c.totalSales), AppColor.success),
            _StatItem('Share', '${pct.toStringAsFixed(1)}%', AppColor.info),
          ],
          badge: '${pct.toStringAsFixed(1)}% of total',
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
// TAB 3 — Pending Balance  (sirf TOP 20%)
// ═══════════════════════════════════════════════════════════
class _CustomerBalanceTab extends StatelessWidget {
  final List<ParetoCustomerBalanceModel> customers;
  final ParetoReportSummary              summary;
  final bool                             isWide;

  const _CustomerBalanceTab({
    required this.customers,
    required this.summary,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SimpleStatsBar(
          items: [
            _StatBarItem('Total Pending',   _fmt(summary.totalBalanceAmount),  AppColor.error),
            _StatBarItem('Top 20% Balance', _fmt(summary.paretoBalanceAmount), AppColor.warning),
          ],
        ),
        _ParetoLabel(
          label:
          'Top ${summary.paretoBalanceCustomerCount} customers → ${_pct(summary.paretoBalanceAmount, summary.totalBalanceAmount)}% pending balance',
          color: AppColor.error,
        ),
        Expanded(
          child: customers.isEmpty
              ? const _EmptyState(
            icon:     'ic_net_amount',
            message:  'No pending balances',
            subtitle: 'Try a different date range',
          )
              : isWide
              ? _CustBalWebTable(customers: customers, summary: summary)
              : _CustBalMobileList(customers: customers, summary: summary),
        ),
      ],
    );
  }
}

class _CustBalWebTable extends StatelessWidget {
  final List<ParetoCustomerBalanceModel> customers;
  final ParetoReportSummary              summary;

  const _CustBalWebTable({required this.customers, required this.summary});

  @override
  Widget build(BuildContext context) => ReportPanelCard(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: ReportDataTable<ParetoCustomerBalanceModel>(
          minWidth: 800,
          items: customers,
          columns: [
            ReportColumn('#', (c, i) => ReportCell('${i + 1}', muted: true),
                flex: 1),
            ReportColumn('Customer', (c, _) => ReportCell(c.customerName),
                flex: 6),
            ReportColumn('Phone', (c, _) => ReportCell(c.phone, muted: true)),
            ReportColumn(
                'Type',
                (c, _) => ReportCell(
                    c.customerType.isEmpty
                        ? ''
                        : '${c.customerType[0].toUpperCase()}${c.customerType.substring(1)}',
                    muted: true),
                flex: 2),
            // Limit se upar ho to balance laal.
            ReportColumn(
                'Balance',
                (c, _) => ReportCell(_fmt(c.balance),
                    strong: true,
                    color: c.isCreditLimitExceeded ? kpiRed : null),
                right: true),
            ReportColumn(
                'Credit limit',
                (c, _) => ReportCell(
                    c.creditLimit > 0 ? _fmt(c.creditLimit) : '',
                    muted: true),
                right: true),
            ReportColumn(
                'Share',
                (c, _) => ReportCell(
                    '${(summary.totalBalanceAmount > 0 ? c.balance / summary.totalBalanceAmount * 100 : 0).toStringAsFixed(1)}%',
                    muted: true),
                flex: 2, right: true),
          ],
        ),
      );
}

class _CustBalMobileList extends StatelessWidget {
  final List<ParetoCustomerBalanceModel> customers;
  final ParetoReportSummary              summary;

  const _CustBalMobileList({required this.customers, required this.summary});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: customers.length,
      itemBuilder: (context, i) {
        final c   = customers[i];
        final pct = summary.totalBalanceAmount > 0
            ? c.balance / summary.totalBalanceAmount * 100 : 0.0;

        return _MobileCard(
          rank:    i + 1,
          color:   AppColor.error,
          bgColor: AppColor.error.withOpacity(0.05),
          title:   c.customerName,
          subtitle: c.phone.isEmpty ? null : c.phone,
          progress: (c.balance / (summary.totalBalanceAmount > 0 ? summary.totalBalanceAmount : 1)).clamp(0.0, 1.0),
          stats: [
            _StatItem('Balance', _fmt(c.balance), AppColor.error),
            if (c.creditLimit > 0)
              _StatItem('Limit', _fmt(c.creditLimit), AppColor.textSecondary),
            _StatItem('Share', '${pct.toStringAsFixed(1)}%', AppColor.warning),
          ],
          badge: c.isCreditLimitExceeded ? 'LIMIT ×' : '${pct.toStringAsFixed(1)}%',
          badgeDanger: c.isCreditLimitExceeded,
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
// Shared Widgets
// ═══════════════════════════════════════════════════════════

class _ParetoLabel extends StatelessWidget {
  final String label;
  final Color  color;
  const _ParetoLabel({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: color.withOpacity(0.07),
      child: Row(
        children: [
          AppIcon('ic_top_products', size: 14, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: color,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

// Simple horizontal stats bar
class _StatBarItem {
  final String label;
  final String value;
  final Color  color;
  const _StatBarItem(this.label, this.value, this.color);
}

class _SimpleStatsBar extends StatelessWidget {
  final List<_StatBarItem> items;
  const _SimpleStatsBar({required this.items});

  @override
  Widget build(BuildContext context) => ReportKpiBar([
        for (final item in items)
          DashboardStatCard(
              title: item.label, value: item.value, color: reportInk),
      ], padding: const EdgeInsets.fromLTRB(16, 16, 16, 8));
}

// Mobile reusable card
class _StatItem {
  final String label;
  final String value;
  final Color  color;
  const _StatItem(this.label, this.value, this.color);
}

class _MobileCard extends StatelessWidget {
  final int          rank;
  final Color        color;
  final Color        bgColor;
  final String       title;
  final String?      subtitle;
  final double       progress;
  final List<_StatItem> stats;
  final String?      badge;
  final bool         badgeDanger;

  const _MobileCard({
    required this.rank,
    required this.color,
    required this.bgColor,
    required this.title,
    this.subtitle,
    required this.progress,
    required this.stats,
    this.badge,
    this.badgeDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: const Color(0xFFEEEEEE)),
        boxShadow: [
          BoxShadow(
              color:      Colors.black.withOpacity(0.03),
              blurRadius: 6,
              offset:     const Offset(0, 2)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width:  32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Text('$rank',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF1A1D23)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      if (subtitle != null)
                        Text(subtitle!,
                            style: const TextStyle(
                                fontSize: 11, color: AppColor.textHint)),
                    ],
                  ),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeDanger ? AppColor.error : color,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(badge!,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: stats.map((s) {
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color:        s.color.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(7),
                      border:       Border.all(color: s.color.withOpacity(0.15)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.label,
                            style: const TextStyle(
                                fontSize: 9, color: AppColor.textHint)),
                        const SizedBox(height: 2),
                        Text(s.value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize:   11,
                                fontWeight: FontWeight.w700,
                                color:      s.color)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value:           progress,
                backgroundColor: AppColor.grey200,
                valueColor:      AlwaysStoppedAnimation<Color>(color),
                minHeight:       5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String icon;
  final String message;
  final String subtitle;
  const _EmptyState({
    required this.icon,
    required this.message,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, size: 64, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        Text(
          message,
          style: TextStyle(
            fontSize:   16,
            fontWeight: FontWeight.w600,
            color:      Colors.grey.shade500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
        ),
      ],
    ),
  );
}

class _ErrorView extends StatelessWidget {
  final String       message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIcon('ic_rejected', size: 48, color: AppColor.error),
        const SizedBox(height: 12),
        Text(message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColor.textSecondary)),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: onRetry,
          style: ElevatedButton.styleFrom(
            backgroundColor: BranchColor.navy,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          icon:  const AppIcon('ic_refresh', size: 18, color: Colors.white),
          label: const Text('Retry'),
        ),
      ],
    ),
  );
}
