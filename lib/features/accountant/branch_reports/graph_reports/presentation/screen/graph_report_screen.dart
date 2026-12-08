import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../common/action/report_refresh_button.dart';
import '../../../common/export/report_export_button.dart';
import '../../data/datasource/graph_report_datasource.dart';
import '../../data/model/graph_report_model.dart';
import '../provider/graph_report_provider.dart';
import '../widget/report_widgets.dart';
import '../../../common/filter/report_filter_dialog.dart';

/// Title + Start / End date + search, KPI cards aur table(s). Neeche scroll
/// karne par server se agla page aata hai.
class GraphReportScreen extends ConsumerStatefulWidget {
  const GraphReportScreen(
      {super.key, required this.branchId, required this.report});
  final String branchId;
  final BranchGraphReport report;

  @override
  ConsumerState<GraphReportScreen> createState() => _GraphReportScreenState();
}

class _GraphReportScreenState extends ConsumerState<GraphReportScreen> {
  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  // Default: is mahine ki 1 tarikh se aaj tak.
  late DateTime _start = DateTime(_today().year, _today().month, 1);
  late DateTime _end = _today();
  String _search = '';
  int? _weekday; // sirf Daily Sale Report
  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  ReportQuery _query(String kind) => (
        branchId: widget.branchId,
        kind: kind,
        from: _start,
        to: _end,
        search: _search,
        weekday: kind == 'daily' ? _weekday : null,
      );

  void _onScroll() {
    if (_scroll.position.pixels < _scroll.position.maxScrollExtent - 300) {
      return;
    }
    for (final k in widget.report.kinds) {
      ref.read(graphReportProvider(_query(k)).notifier).loadMore();
    }
  }

  void _refresh() {
    for (final k in widget.report.kinds) {
      ref.read(graphReportProvider(_query(k)).notifier).load();
    }
  }

  void _openFilters() => showRangeFilter(
        context,
        current: (from: _start, to: _end, weekday: _weekday),
        initial: (
          from: DateTime(_today().year, _today().month, 1),
          to: _today(),
          weekday: null
        ),
        showWeekday: widget.report == BranchGraphReport.dailySale,
        onApply: (f) => setState(() {
          _start = f.from;
          _end = f.to;
          _weekday = f.weekday;
        }),
      );

  String get _searchHint => switch (widget.report) {
        BranchGraphReport.hourlySale => 'Search hour (e.g. 9 AM)',
        BranchGraphReport.staffSale => 'Search staff…',
        BranchGraphReport.topCustomers => 'Search customer…',
        _ => 'Search product…',
      };

  @override
  Widget build(BuildContext context) {
    final states = {
      for (final k in widget.report.kinds)
        k: ref.watch(graphReportProvider(_query(k))),
    };
    final loading = states.values.any((s) => s.isLoading);
    final error = states.values.map((s) => s.error).nonNulls.firstOrNull;

    return Scaffold(
      backgroundColor: reportBackground,
      body: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(enabled: !loading && error == null),
            const SizedBox(height: 20),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (error != null)
              ReportError(message: error, onRetry: _refresh)
            else
              ..._content({for (final e in states.entries) e.key: e.value.data}),
            if (states.values.any((s) => s.isLoadingMore))
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(Map<String, GraphReportPage> data) {
    final (kpis, sections) = buildReport(widget.report, data);
    return [
      KpiRow(kpis),
      const SizedBox(height: 16),
      for (final s in sections) ...[
        ReportTableCard(section: s),
        const SizedBox(height: 16),
      ],
    ];
  }

  Widget _header({required bool enabled}) => Wrap(
        spacing: 16,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Mobile par report push hoti hai — wapas jane ka button.
          if (Navigator.canPop(context)) const BackButton(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.report.title,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(widget.report.subtitle,
                  style: const TextStyle(fontSize: 13, color: reportMuted)),
            ],
          ),
          if (widget.report != BranchGraphReport.dailySale)
            ReportFilterBox(
              width: 220,
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) {
                  // Har keystroke par server call na ho.
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 400), () {
                    if (mounted) setState(() => _search = v.trim());
                  });
                },
                decoration: InputDecoration(
                  hintText: _searchHint,
                  hintStyle: const TextStyle(fontSize: 13),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                ),
              ),
            ),
          ReportFilterButton(
            range: (_start, _end),
            activeCount: _weekday == null ? 0 : 1,
            onPressed: _openFilters,
          ),
          ReportExportButton(
            fileNamePrefix: widget.report.name,
            enabled: enabled,
            loadSheets: () async {
              final ds = GraphReportDatasource();
              final all = {
                for (final k in widget.report.kinds)
                  k: await ds.getAll(_query(k)),
              };
              return [
                for (final s in buildReport(widget.report, all).$2)
                  s.toSheet(
                      widget.report.title, '${day(_start)} - ${day(_end)}'),
              ];
            },
          ),
          ReportRefreshButton(onPressed: _refresh),
        ],
      );
}

/// Server data → KPI cards aur tables. Rows sirf load hui pages ki; totals
/// aur counts poore filtered data ke.
(List<Kpi>, List<ReportSection>) buildReport(
    BranchGraphReport report, Map<String, GraphReportPage> data) {
  String shown(GraphReportPage p) => '${p.rows.length} of ${p.total} rows';

  switch (report) {
    case BranchGraphReport.dailySale:
      final p = data['daily']!;
      final invoices = p.t('invoices'), net = p.t('net_sale');
      List<String> cells(Map<String, dynamic> r) => [
            qty(numOf(r, 'invoices')),
            qty(numOf(r, 'quantity')),
            rs(numOf(r, 'discount')),
            rs(numOf(r, 'return_amount')),
            qty(numOf(r, 'returns')),
            rs(numOf(r, 'expense')),
            rs(numOf(r, 'net_sale')),
            rs(numOf(r, 'invoices') <= 0
                ? 0
                : numOf(r, 'net_sale') / numOf(r, 'invoices')),
          ];
      return (
        [
          Kpi('Net Sale', rs(net), kpiGreen),
          Kpi('Qty Sold', qty(p.t('quantity')), kpiBlue),
          Kpi('Invoices', qty(invoices), kpiAmber),
          Kpi('Returns', rs(p.t('return_amount')), kpiPink),
          Kpi('Discount', rs(p.t('discount')), kpiAmber),
          Kpi('Expense', rs(p.t('expense')), kpiRed),
        ],
        [
          ReportSection(
            name: 'Day by Day',
            title: 'Day by Day (newest first) — ${shown(p)}',
            columns: const [
              'Date', 'Day', 'Invoices', 'Qty', 'Discount', 'Return Amt',
              'Returns', 'Expense', 'Net Sale', 'Avg / Invoice',
            ],
            rows: [
              for (final r in p.rows)
                () {
                  final d = DateTime.parse('${r['name']}');
                  return [day(d), reportWeekdays[d.weekday - 1], ...cells(r)];
                }(),
            ],
            footer: ['Total', '', ...cells(p.totals)],
            textCols: const {0, 1},
          ),
        ],
      );

    case BranchGraphReport.hourlySale:
      final p = data['hourly']!;
      final total = p.t('amount');
      Map<String, dynamic>? peak;
      for (final r in p.rows) {
        if (peak == null || numOf(r, 'amount') > numOf(peak, 'amount')) {
          peak = r;
        }
      }
      String range(Object? h) {
        final x = int.parse('$h');
        return '${hourLabel(x)} - ${hourLabel(x + 1)}';
      }
      return (
        [
          Kpi('Total Sale', rs(total), kpiGreen),
          Kpi('Peak Hour', peak == null ? '—' : range(peak['name']), kpiBlue),
          Kpi('Peak Hour Sale',
              peak == null ? '—' : rs(numOf(peak, 'amount')), kpiAmber),
        ],
        [
          ReportSection(
            name: 'Hourly',
            title: 'Sale by Hour — ${shown(p)}',
            columns: const ['Hour', 'Invoices', 'Sale', 'Share'],
            rows: [
              for (final r in p.rows)
                [
                  range(r['name']),
                  qty(numOf(r, 'invoices')),
                  rs(numOf(r, 'amount')),
                  share(numOf(r, 'amount'), total),
                ],
            ],
            footer: [
              'Total', qty(p.t('invoices')), rs(total),
              total <= 0 ? '' : '100%',
            ],
            textCols: const {0},
          ),
        ],
      );

    case BranchGraphReport.topProducts:
      final p = data['top_products']!;
      final amount = p.t('amount'), sold = p.t('quantity');
      return (
        [
          Kpi('Products', '${p.total}', kpiBlue),
          Kpi('Qty Sold', qty(sold), kpiAmber),
          Kpi('Amount', rs(amount), kpiGreen),
        ],
        [
          ReportSection(
            name: 'Top Selling',
            title: 'Top Selling Products (${shown(p)})',
            columns: const [
              '#', 'Product', 'Qty Sold', 'Amount', 'Avg Price', 'Share',
            ],
            rows: [
              for (var i = 0; i < p.rows.length; i++)
                [
                  '${i + 1}',
                  '${p.rows[i]['name']}',
                  qty(numOf(p.rows[i], 'quantity')),
                  rs(numOf(p.rows[i], 'amount')),
                  rs(numOf(p.rows[i], 'quantity') <= 0
                      ? 0
                      : numOf(p.rows[i], 'amount') /
                          numOf(p.rows[i], 'quantity')),
                  share(numOf(p.rows[i], 'amount'), amount),
                ],
            ],
            footer: [
              '', 'Total', qty(sold), rs(amount),
              rs(sold <= 0 ? 0 : amount / sold), p.total == 0 ? '' : '100%',
            ],
            textCols: const {0, 1},
          ),
        ],
      );

    case BranchGraphReport.stockAlert:
      final low = data['low_stock']!, dead = data['dead_stock']!;
      return (
        [
          Kpi('Low Stock Products', '${low.total}', kpiRed),
          Kpi('Dead Stock Products', '${dead.total}', kpiBlue),
          Kpi('Dead Stock Value', rs(dead.t('value')), kpiAmber),
        ],
        [
          ReportSection(
            name: 'Low Stock',
            title: 'High Sale, Low Stock — restock these (${shown(low)})',
            columns: const ['#', 'Product', 'Qty Sold', 'Stock Left', 'Status'],
            rows: [
              for (var i = 0; i < low.rows.length; i++)
                [
                  '${i + 1}',
                  '${low.rows[i]['name']}',
                  qty(numOf(low.rows[i], 'quantity')),
                  qty(numOf(low.rows[i], 'stock')),
                  numOf(low.rows[i], 'stock') <= 0
                      ? 'Out of stock'
                      : 'Low stock',
                ],
            ],
            textCols: const {0, 1, 4},
          ),
          ReportSection(
            name: 'Dead Stock',
            title: 'Dead Stock — no sale in this period (${shown(dead)})',
            columns: const ['#', 'Product', 'Stock', 'Stock Value'],
            rows: [
              for (var i = 0; i < dead.rows.length; i++)
                [
                  '${i + 1}',
                  '${dead.rows[i]['name']}',
                  qty(numOf(dead.rows[i], 'stock')),
                  rs(numOf(dead.rows[i], 'value')),
                ],
            ],
            footer: ['', 'Total', qty(dead.t('stock')), rs(dead.t('value'))],
            textCols: const {0, 1},
          ),
        ],
      );

    case BranchGraphReport.staffSale:
    case BranchGraphReport.topCustomers:
      final isStaff = report == BranchGraphReport.staffSale;
      final p = data[isStaff ? 'staff' : 'top_customers']!;
      final amount = p.t('amount'), invoices = p.t('invoices');
      return (
        [
          Kpi(isStaff ? 'Staff' : 'Customers', '${p.total}', kpiBlue),
          Kpi('Invoices', qty(invoices), kpiAmber),
          Kpi('Amount', rs(amount), kpiGreen),
          Kpi('Avg / Invoice', rs(invoices <= 0 ? 0 : amount / invoices),
              kpiTeal),
        ],
        [
          ReportSection(
            name: isStaff ? 'Staff' : 'Customers',
            title:
                '${isStaff ? 'Sale by Staff' : 'Top Customers'} (${shown(p)})',
            columns: [
              '#', isStaff ? 'Staff' : 'Customer', 'Invoices', 'Amount',
              'Avg / Invoice', 'Share',
            ],
            rows: [
              for (var i = 0; i < p.rows.length; i++)
                [
                  '${i + 1}',
                  '${p.rows[i]['name']}',
                  qty(numOf(p.rows[i], 'invoices')),
                  rs(numOf(p.rows[i], 'amount')),
                  rs(numOf(p.rows[i], 'invoices') <= 0
                      ? 0
                      : numOf(p.rows[i], 'amount') /
                          numOf(p.rows[i], 'invoices')),
                  share(numOf(p.rows[i], 'amount'), amount),
                ],
            ],
            footer: [
              '', 'Total', qty(invoices), rs(amount),
              rs(invoices <= 0 ? 0 : amount / invoices),
              p.total == 0 ? '' : '100%',
            ],
            textCols: const {0, 1},
          ),
        ],
      );
  }
}
