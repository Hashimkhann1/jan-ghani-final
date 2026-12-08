import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../common/action/report_refresh_button.dart';
import '../../../common/export/report_export_button.dart';
import '../../data/datasource/graph_report_datasource.dart';
import '../../data/model/graph_report_model.dart';
import '../provider/graph_report_provider.dart';
import '../widget/report_widgets.dart';
import '../../../accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import '../../../common/filter/report_filter_dialog.dart';

/// "Filter" button, cards, search, table
/// (50 rows per page) aur row click par side panel mein detail.
class SimpleReportScreen extends ConsumerStatefulWidget {
  const SimpleReportScreen(
      {super.key, required this.branchId, required this.report});
  final String branchId;
  final SimpleReport report;

  @override
  ConsumerState<SimpleReportScreen> createState() => _SimpleReportScreenState();
}

class _SimpleReportScreenState extends ConsumerState<SimpleReportScreen> {
  static const _pageSize = 50;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  late DateTime _from = DateTime(_today().year, _today().month, 1);
  late DateTime _to = _today();
  String _search = '';
  int _page = 0;

  ReportQuery get _query => (
        branchId: widget.branchId,
        kind: widget.report.kind,
        from: _from,
        to: _to,
        search: '',
        weekday: null,
      );

  void _openFilters() => showRangeFilter(
        context,
        current: (from: _from, to: _to, weekday: null),
        initial: (
          from: DateTime(_today().year, _today().month, 1),
          to: _today(),
          weekday: null
        ),
        onApply: (f) => setState(() {
          _from = f.from;
          _to = f.to;
          _page = 0;
        }),
      );

  List<String> _cells(Map<String, dynamic> r) {
    final date = day(DateTime.parse('${r['date']}'));
    return switch (widget.report) {
      SimpleReport.expense => [
          date,
          '${r['name']}',
          rs(numOf(r, 'amount')),
          '${r['note'] ?? '—'}',
        ],
      SimpleReport.stockReturn => [
          '${r['name']}',
          date,
          '${r['status']}',
          qty(numOf(r, 'quantity')),
          rs(numOf(r, 'cost')),
          rs(numOf(r, 'amount')),
        ],
    };
  }

  ReportSection _section(List<Map<String, dynamic>> rows) {
    final isExpense = widget.report == SimpleReport.expense;
    return ReportSection(
      name: widget.report.title,
      title: '${rows.length} records',
      columns: isExpense
          ? const ['Date', 'Expense Head', 'Amount', 'Note']
          : const [
              'Return #', 'Date', 'Status', 'Qty', 'Cost Value', 'Sale Value',
            ],
      rows: [for (final r in rows) _cells(r)],
      textCols: isExpense ? const {0, 1, 3} : const {0, 1, 2},
    );
  }

  List<Kpi> _kpis(GraphReportPage data) {
    switch (widget.report) {
      case SimpleReport.expense:
        final byHead = <String, num>{};
        for (final r in data.rows) {
          final head = '${r['name']}';
          byHead[head] = (byHead[head] ?? 0) + numOf(r, 'amount');
        }
        final top = byHead.entries.fold<MapEntry<String, num>?>(
            null, (a, b) => a == null || b.value > a.value ? b : a);
        return [
          Kpi('Total Expense', rs(data.t('amount')), kpiRed),
          Kpi('Entries', '${data.total}', kpiBlue),
          Kpi('Expense Heads Used', '${byHead.length}', kpiAmber),
          Kpi('Highest Head',
              top == null ? '—' : '${top.key} • ${rs(top.value)}', kpiGreen),
        ];
      case SimpleReport.stockReturn:
        final pending =
            data.rows.where((r) => r['status'] == 'Pending').length;
        return [
          Kpi('Returns', '${data.total}', kpiBlue),
          Kpi('Qty', qty(data.t('quantity')), kpiGreen),
          Kpi('Value', rs(data.t('amount')), kpiAmber),
          Kpi('Pending', '$pending', kpiRed),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(simpleReportProvider(_query));
    final data = async.valueOrNull;
    final term = _search.trim().toLowerCase();
    final filtered = [
      for (final r in data?.rows ?? const <Map<String, dynamic>>[])
        if (term.isEmpty ||
            _cells(r).any((c) => c.toLowerCase().contains(term)))
          r,
    ];
    final pages = filtered.isEmpty ? 1 : (filtered.length / _pageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final shown = filtered.skip(page * _pageSize).take(_pageSize).toList();
    void refresh() => ref.invalidate(simpleReportProvider(_query));

    return Scaffold(
      backgroundColor: reportBackground,
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(children: [
            if (Navigator.canPop(context)) const BackButton(),
            Expanded(
              child: Text(widget.report.title,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
            ),
            ReportFilterButton(
              range: (_from, _to),
              onPressed: _openFilters,
            ),
            ReportExportButton(
              fileNamePrefix: widget.report.kind,
              enabled: data != null,
              loadSheets: () async => [
                _section(filtered).toSheet(
                    widget.report.title, '${day(_from)} - ${day(_to)}'),
              ],
            ),
            ReportRefreshButton(onPressed: refresh),
          ]),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: TextField(
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                hintText: widget.report.searchHint,
                prefixIcon: const Icon(Icons.search, size: 18),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: (v) => setState(() {
                _search = v;
                _page = 0;
              }),
            ),
          ),
          const SizedBox(height: 14),
          ...async.when(
            loading: () => const [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (e, _) =>
                [ReportError(message: 'Error: $e', onRetry: refresh)],
            data: (d) => [
              LayoutBuilder(builder: (_, c) {
                final cols = c.maxWidth >= 700 ? 4 : 2;
                final width = (c.maxWidth - 14 * (cols - 1)) / cols;
                return Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    for (final k in _kpis(d))
                      SizedBox(
                        width: width,
                        child: DashboardStatCard(
                          title: k.label,
                          value: k.value,
                          color: k.color,
                          icon: widget.report == SimpleReport.expense
                              ? Icons.payments_outlined
                              : Icons.inventory_2_outlined,
                        ),
                      ),
                  ],
                );
              }),
              const SizedBox(height: 14),
              ReportTableCard(
                section: _section(shown),
                onRowTap: (i) => _openDetail(shown[i]),
              ),
              Row(children: [
                Text('${filtered.length} records',
                    style: const TextStyle(color: reportMuted)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: page > 0
                      ? () => setState(() => _page = page - 1)
                      : null,
                ),
                Text('${page + 1} / $pages'),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: page < pages - 1
                      ? () => setState(() => _page = page + 1)
                      : null,
                ),
              ]),
            ],
          ),
        ],
      ),
    );
  }

  void _openDetail(Map<String, dynamic> row) {
    final isReturn = widget.report == SimpleReport.stockReturn;
    final labels = _section(const []).columns;
    final cells = _cells(row);

    showReportPanel(
      context,
      title: isReturn ? 'Return ${cells[0]}' : 'Expense',
      children: [
        for (var i = 0; i < labels.length; i++)
          ReportDetailField(labels[i], cells[i]),
        if (isReturn) ...[
          const SizedBox(height: 14),
          ReportAsyncTable<Map<String, dynamic>>(
            load: () => GraphReportDatasource().getReturnItems('${row['id']}'),
            section: (items) => ReportSection(
              name: 'Items',
              title: 'Products',
              columns: const ['Product', 'Qty', 'Cost Value', 'Sale Value'],
              rows: [
                for (final r in items)
                  [
                    '${r['product_name']}',
                    '${qty(numOf(r, 'quantity_returned'))} ${r['unit']}',
                    rs(numOf(r, 'total_cost')),
                    rs(numOf(r, 'total_sale_price')),
                  ],
              ],
              textCols: const {0},
            ),
          ),
        ],
      ],
    );
  }
}
