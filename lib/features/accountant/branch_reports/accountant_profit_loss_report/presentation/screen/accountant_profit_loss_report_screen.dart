import '../../../common/action/report_refresh_button.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../../core/widget/app_icon.dart';
import '../../../common/export/report_export_button.dart';
import '../../data/service/pnl_export_sheets.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../../common/pagination/branch_report_pagination_controls.dart';
import '../../data/model/accountant_profit_loss_model.dart';
import '../provider/accountant_profit_loss_provider.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

String _fmtQty(double q) => q % 1 == 0 ? q.toInt().toString() : q.toStringAsFixed(2);

/// ── Responsive breakpoint ──
const double _kWideBreakpoint = 900;

class PnlReportScreen extends ConsumerStatefulWidget {
  const PnlReportScreen({super.key, required this.branchId, this.provider});
  final String branchId;

  /// Which data source to read from. Defaults to the accountant (Supabase)
  /// provider; the branch app passes its local-database one.
  final StateNotifierProviderFamily<PnlReportNotifier, PnlReportState,
      String>? provider;

  @override
  ConsumerState<PnlReportScreen> createState() => _PnlReportScreenState();
}

class _PnlReportScreenState extends ConsumerState<PnlReportScreen>
    with SingleTickerProviderStateMixin {
  final _dateFmt  = DateFormat('dd MMM yyyy');
  final _dayFmt   = DateFormat('EEE, dd MMM');
  final _timeFmt  = DateFormat('hh:mm a');
  final _amtFmt   = NumberFormat('#,##,###', 'en_IN');
  final _fromCtrl = TextEditingController();
  final _toCtrl   = TextEditingController();
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    final now = DateTime.now();
    _fromCtrl.text = _dateFmt.format(DateTime(now.year, now.month, 1));
    _toCtrl.text   = _dateFmt.format(DateTime(now.year, now.month, now.day));
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _tabCtrl.dispose();
    super.dispose();
  }

  StateNotifierProviderFamily<PnlReportNotifier, PnlReportState, String>
      get _provider => widget.provider ?? pnlReportProvider;

  String _fmt(double v) => 'Rs ${_amtFmt.format(v.toInt())}';

  Future<void> _pickDate(BuildContext context, bool isFrom) async {
    final state  = ref.read(_provider(widget.branchId));
    final init   = isFrom ? state.fromDate : state.toDate;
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
      final n = ref.read(_provider(widget.branchId).notifier);
      if (isFrom) {
        _fromCtrl.text = _dateFmt.format(picked);
        n.setFromDate(picked);
      } else {
        _toCtrl.text = _dateFmt.format(picked);
        n.setToDate(picked);
      }
    }
  }

  void _openFilters() {
    showReportFilterDialog(
      context: context,
      onReset: () {
        ref.read(_provider(widget.branchId).notifier).setThisMonth();
        final n = DateTime.now();
        _fromCtrl.text = _dateFmt.format(DateTime(n.year, n.month, 1));
        _toCtrl.text   = _dateFmt.format(DateTime(n.year, n.month, n.day));
      },
      content: Row(children: [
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final state    = ref.watch(_provider(widget.branchId));
    final notifier = ref.read(_provider(widget.branchId).notifier);

    ref.listen<PnlReportState>(_provider(widget.branchId), (prev, next) {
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
      if (prev?.isLoading == true && !next.isLoading) {
        _fromCtrl.text = _dateFmt.format(next.fromDate);
        _toCtrl.text   = _dateFmt.format(next.toDate);
      }
    });

    final now        = DateTime.now();
    final today      = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month, 1);
    final isMonth    = state.fromDate == monthStart && state.toDate == today;
    final isToday    = state.fromDate == today && state.toDate == today;

    void quick(String period) {
      period == 'today' ? notifier.setToday() : notifier.setThisMonth();
      _fromCtrl.text =
          _dateFmt.format(period == 'today' ? today : monthStart);
      _toCtrl.text = _dateFmt.format(today);
    }

    final periods = SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'today', label: Text('Today')),
        ButtonSegment(value: 'month', label: Text('Month')),
      ],
      selected: {if (isToday) 'today' else if (isMonth) 'month'},
      emptySelectionAllowed: true,
      showSelectedIcon: false,
      onSelectionChanged: (v) => quick(v.isEmpty
          ? (isToday ? 'today' : 'month')
          : v.first),
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        side: const WidgetStatePropertyAll(
            BorderSide(color: BranchColor.line)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6))),
        textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? BranchColor.navy : Colors.white),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : BranchColor.navy),
      ),
    );

    final from = _dateFmt.format(state.fromDate);
    final to   = _dateFmt.format(state.toDate);

    return Scaffold(
      backgroundColor: reportBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation:        0,
        surfaceTintColor: Colors.transparent,
        centerTitle:      false,
        shape: const Border(bottom: BorderSide(color: reportBorder)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Profit & Loss',
                style: TextStyle(
                    fontSize:   18,
                    fontWeight: FontWeight.w600,
                    color:      reportInk)),
            Text(from == to ? from : '$from – $to',
                style: const TextStyle(fontSize: 12, color: reportMuted)),
          ],
        ),
        actions: [
          if (MediaQuery.sizeOf(context).width >= _kWideBreakpoint) ...[
            periods,
            const SizedBox(width: 8),
          ],
          ReportFilterButton(onPressed: _openFilters),
          ReportExportButton(
            fileNamePrefix: 'profit_loss_report',
            enabled: !state.isLoading,
            loadSheets: () async => PnlExportSheets.build(
              summary: state.summary,
              transactions: await notifier.fetchAllForExport(),
              fromDate: state.fromDate,
              toDate: state.toDate,
              filter: state.filter,
            ),
          ),
          ReportRefreshButton(onPressed: notifier.load),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= _kWideBreakpoint;

          return Column(children: [

            // ── Body ──────────────────────────────────────────
            Expanded(
              child: state.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : state.summary == null
                  ? const _EmptyState()
                  : _PnlBody(
                state:    state,
                notifier: notifier,
                summary:  state.summary!,
                dayFmt:   _dayFmt,
                timeFmt:  _timeFmt,
                fmtAmt:   _fmt,
                tabCtrl:  _tabCtrl,
                isWide:   isWide,
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  P&L Body
// ═══════════════════════════════════════════════════════════

class _PnlBody extends StatelessWidget {
  final PnlReportState          state;
  final PnlReportNotifier       notifier;
  final PnlSummary              summary;
  final DateFormat              dayFmt;
  final DateFormat              timeFmt;
  final String Function(double) fmtAmt;
  final TabController           tabCtrl;
  final bool                    isWide;

  const _PnlBody({
    required this.state,
    required this.notifier,
    required this.summary,
    required this.dayFmt,
    required this.timeFmt,
    required this.fmtAmt,
    required this.tabCtrl,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context) {
    if (isWide) return _buildWide(context);
    return _buildMobile(context);
  }

  List<Widget> _kpis() => [
        DashboardStatCard(
          title: 'Sale profit',
          value: fmtAmt(summary.grossSaleProfit),
          subtitle: '${summary.totalInvoices} invoices',
          color: reportInk,
        ),
        DashboardStatCard(
          title: 'Return loss',
          value: fmtAmt(summary.grossReturnProfit),
          subtitle: '${summary.totalReturns} returns',
          color: reportInk,
        ),
        DashboardStatCard(
          title: summary.netProfit >= 0 ? 'Net profit' : 'Net loss',
          value: fmtAmt(summary.netProfit.abs()),
          subtitle: '${summary.profitMargin.toStringAsFixed(1)}% margin',
          color: summary.netProfit >= 0 ? kpiGreen : kpiRed,
        ),
      ];

  // ── Web / Desktop layout: side-by-side tables ─────────────
  Widget _buildWide(BuildContext context) {
    final kpis = _kpis();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Row(children: [
          for (var i = 0; i < kpis.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: kpis[i]),
          ],
        ]),
      ),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: _DailyTab(
                daily:       summary.daily,
                dayFmt:      dayFmt,
                fmtAmt:      fmtAmt,
                selectedDay: state.selectedDay,
                onSelect:    notifier.selectDay,
              ),
            ),
            Expanded(
              flex: 6,
              child: _InvoicesTab(
                state:    state,
                notifier: notifier,
                timeFmt:  timeFmt,
                fmtAmt:   fmtAmt,
                dayFmt:   dayFmt,
              ),
            ),
          ],
        ),
      ),
    ]);
  }

  // ── Mobile layout: tabs (original) ────────────────────────
  Widget _buildMobile(BuildContext context) {
    return Column(children: [

      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: _kpis()[0]),
              const SizedBox(width: 8),
              Expanded(child: _kpis()[1]),
            ]),
            const SizedBox(height: 8),
            _kpis()[2],
          ],
        ),
      ),

      // ── Tabs ──────────────────────────────────────────
      Container(
        color: Colors.white,
        child: TabBar(
          controller:          tabCtrl,
          labelColor:          BranchColor.navy,
          unselectedLabelColor: AppColor.textSecondary,
          indicatorColor:      BranchColor.navy,
          indicatorWeight:     2,
          labelStyle: const TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600),
          tabs: const [
            Tab(text: 'Daily Breakdown'),
            Tab(text: 'Invoices'),
          ],
        ),
      ),

      Expanded(
        child: TabBarView(
          controller: tabCtrl,
          children: [
            _DailyTab(
              daily:       summary.daily,
              dayFmt:      dayFmt,
              fmtAmt:      fmtAmt,
              selectedDay: state.selectedDay,
              onSelect: (d) {
                notifier.selectDay(d);
                tabCtrl.animateTo(1);
              },
            ),
            _InvoicesTab(
              state:    state,
              notifier: notifier,
              timeFmt:  timeFmt,
              fmtAmt:   fmtAmt,
              dayFmt:   dayFmt,
            ),
          ],
        ),
      ),
    ]);
  }
}

// ═══════════════════════════════════════════════════════════
//  Daily Tab
// ═══════════════════════════════════════════════════════════

class _DailyTab extends StatelessWidget {
  final List<PnlDaySummary>     daily;
  final DateFormat              dayFmt;
  final String Function(double) fmtAmt;
  final DateTime?               selectedDay;
  final ValueChanged<DateTime>  onSelect;

  const _DailyTab({
    required this.daily,
    required this.dayFmt,
    required this.fmtAmt,
    required this.selectedDay,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (daily.isEmpty) return const _EmptyState();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
      children: [
        ReportTableCard(
          section: ReportSection(
            name: 'Daily',
            title: 'Daily breakdown',
            columns: const ['Date', 'Sale profit', 'Return', 'Net profit'],
            rows: [
              for (final d in daily)
                [
                  dayFmt.format(d.date),
                  fmtAmt(d.saleProfit),
                  fmtAmt(d.returnProfit),
                  '${d.netProfit < 0 ? '-' : ''}${fmtAmt(d.netProfit.abs())}',
                ],
            ],
            textCols: const {0},
            cellColor: (r, c) => c == 3
                ? (daily[r].netProfit >= 0 ? kpiGreen : kpiRed)
                : c == 0 &&
                        selectedDay != null &&
                        _sameDay(selectedDay!, daily[r].date)
                    ? BranchColor.navy
                    : null,
          ),
          onRowTap: (i) => onSelect(daily[i].date),
        ),
      ],
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;


// ═══════════════════════════════════════════════════════════
//  Invoices Tab (with Profit / Loss filter) — server-paginated,
//  server-counted. All/Profit/Loss counts and the row list come
//  straight from PnlReportState; switching filters or pages issues a
//  new query instead of re-filtering an in-memory list.
// ═══════════════════════════════════════════════════════════

class _InvoicesTab extends StatelessWidget {
  final PnlReportState          state;
  final PnlReportNotifier       notifier;
  final DateFormat              timeFmt;
  final String Function(double) fmtAmt;
  final DateFormat              dayFmt;

  const _InvoicesTab({
    required this.state,
    required this.notifier,
    required this.timeFmt,
    required this.fmtAmt,
    required this.dayFmt,
  });

  @override
  Widget build(BuildContext context) {
    final rows = state.rows;
    final sel  = state.selectedDay;

    return Column(children: [

      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Row(children: [
          for (final f in [
            (PnlInvoiceFilter.all, 'All', state.totalCount),
            (PnlInvoiceFilter.profit, 'Profit', state.profitCount),
            (PnlInvoiceFilter.loss, 'Loss', state.lossCount),
          ])
            _FilterTab(
              label:    f.$2,
              count:    f.$3,
              selected: state.filter == f.$1,
              onTap:    () => notifier.setFilter(f.$1),
            ),
          const Spacer(),
          if (sel != null)
            InputChip(
              label: Text(dayFmt.format(sel),
                  style: const TextStyle(fontSize: 12)),
              visualDensity: VisualDensity.compact,
              onDeleted: () => notifier.selectDay(sel),
              deleteButtonTooltipMessage: 'Show all days',
            ),
        ]),
      ),

      // ── List ─────────────────────────────────────────
      Expanded(
        child: state.isLoadingPage
            ? const Center(child: CircularProgressIndicator())
            : rows.isEmpty
            ? const _EmptyState()
            : ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            ReportTableCard(
              section: ReportSection(
                name: 'Invoices',
                title: sel == null
                    ? 'Invoices and returns'
                    : 'Invoices and returns · ${dayFmt.format(sel)}',
                columns: const [
                  'Number', 'Type', 'Customer', 'Time', 'Profit / loss',
                ],
                rows: [
                  for (final r in rows)
                    [
                      r.docNo,
                      r.isReturn ? 'Return' : 'Sale',
                      r.customerName ?? 'Walk In',
                      timeFmt.format(r.date),
                      '${r.totalProfit < 0 ? '-' : '+'} ${fmtAmt(r.totalProfit.abs())}',
                    ],
                ],
                textCols: const {0, 1, 2, 3},
                cellColor: (r, c) => c == 4
                    ? (rows[r].totalProfit >= 0 ? kpiGreen : kpiRed)
                    : null,
              ),
              onRowTap: (i) =>
                  _openPnlRow(context, rows[i], notifier, timeFmt, fmtAmt),
            ),
          ],
        ),
      ),
      BranchReportPaginationControls(
        page:        state.page,
        hasNextPage: state.hasNextPage,
        isLoading:   state.isLoadingPage,
        totalCount:  state.totalCount,
        totalPages:  state.totalPages,
        onNext:      notifier.nextPage,
        onPrevious:  notifier.previousPage,
      ),
    ]);
  }
}

// ── All / Profit / Loss tab ──────────────────────────────
class _FilterTab extends StatelessWidget {
  final String       label;
  final int          count;
  final bool         selected;
  final VoidCallback onTap;

  const _FilterTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                  color: selected ? BranchColor.navy : Colors.transparent,
                  width: 2),
            ),
          ),
          child: Text(
            '$label  $count',
            style: TextStyle(
              fontSize: 13,
              fontFeatures: reportFigures,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? reportInk : reportMuted,
            ),
          ),
        ),
      );
}

// ═══════════════════════════════════════════════════════════
//  Shared Widgets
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
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      AppIcon('ic_sale_price_trend',
          size: 64, color: Colors.grey.shade300),
      const SizedBox(height: 16),
      Text('Koi data nahi mila',
          style: TextStyle(
              fontSize:   16,
              fontWeight: FontWeight.w600,
              color:      Colors.grey.shade500)),
      const SizedBox(height: 6),
      Text('Date range change karein',
          style: TextStyle(
              fontSize: 13, color: Colors.grey.shade400)),
    ]),
  );
}

void _openPnlRow(
  BuildContext context,
  PnlTransactionRow row,
  PnlReportNotifier notifier,
  DateFormat timeFmt,
  String Function(double) fmtAmt,
) {
  String signed(double v) => '${v < 0 ? '-' : '+'} ${fmtAmt(v.abs())}';

  showReportPanel(
    context,
    title: row.docNo,
    children: [
      ReportDetailField('Type', row.isReturn ? 'Return' : 'Sale'),
      ReportDetailField('Customer', row.customerName ?? 'Walk In'),
      ReportDetailField('Time', timeFmt.format(row.date)),
      ReportDetailField(row.isReturn ? 'Return Loss' : 'Invoice Profit',
          signed(row.totalProfit)),
      const SizedBox(height: 14),
      ReportAsyncTable<PnlItem>(
        load: () => notifier.loadItems(row),
        section: (items) => ReportSection(
          name: 'Items',
          title: 'Profit per item',
          columns: const [
            'Product', 'Sale Price', 'Purchase Price', 'Qty', 'Discount',
            'Profit',
          ],
          rows: [
            for (final i in items)
              [
                i.productName,
                i.salePrice.toStringAsFixed(1),
                i.purchasePrice.toStringAsFixed(1),
                _fmtQty(i.quantity),
                i.discount.toStringAsFixed(1),
                '${i.profit < 0 ? '-' : '+'} Rs ${i.profit.abs().toStringAsFixed(1)}',
              ],
          ],
          textCols: const {0},
          cellColor: (r, c) =>
              c == 5 ? (items[r].profit >= 0 ? kpiGreen : kpiRed) : null,
        ),
      ),
    ],
  );
}
