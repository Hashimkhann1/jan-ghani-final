import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../branch/customer_ledger/data/model/customer_ledger_model.dart';
import '../../../accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import '../../../common/action/report_refresh_button.dart';
import '../../../common/pagination/branch_report_infinite_scroll.dart';
import '../provider/customer_ledger_report_provider.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';

class CustomerLedgerReportScreen extends ConsumerStatefulWidget {
  const CustomerLedgerReportScreen({super.key, required this.branchId});
  final String branchId;

  @override
  ConsumerState<CustomerLedgerReportScreen> createState() =>
      _CustomerLedgerReportScreenState();
}

class _CustomerLedgerReportScreenState
    extends ConsumerState<CustomerLedgerReportScreen> {
  final _searchCtrl = TextEditingController();
  final _amt = NumberFormat('#,##,###.##', 'en_IN');
  final _dateFmt = DateFormat('dd MMM yyyy');
  final _dateTimeFmt = DateFormat('dd MMM yyyy, hh:mm a');

  // Draft dates — "Apply" dabane par hi data load hota hai.

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _rs(double v) =>
      '${v < 0 ? '- ' : ''}Rs ${_amt.format(v.abs())}';


  Future<void> _openFilters(CustomerLedgerReportState state) async {
    var start = state.startDate;
    var end = state.endDate;
    final notifier =
        ref.read(customerLedgerReportProvider(widget.branchId).notifier);

    await showReportFilterDialog(
      context: context,
      onApply: () => notifier.applyDateFilter(start, end),
      content: StatefulBuilder(builder: (ctx, setLocal) {
        Widget field(String label, DateTime? value, bool isStart) =>
            ReportDateField(
              label: label,
              value: value == null ? '' : _dateFmt.format(value),
              onClear: () =>
                  setLocal(() => isStart ? start = null : end = null),
              onTap: () async {
                final picked = await showDatePicker(
                  context: ctx,
                  initialDate: value ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (picked != null) {
                  setLocal(() => isStart ? start = picked : end = picked);
                }
              },
            );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            field('Start date', start, true),
            const SizedBox(height: 14),
            field('End date', end, false),
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = customerLedgerReportProvider(widget.branchId);
    final state = ref.watch(p);
    final n = ref.read(p.notifier);
    final wide = MediaQuery.of(context).size.width >= 800;
    const pad = 16.0;
    final hasFilter = state.startDate != null || state.endDate != null;

    ref.listen<CustomerLedgerReportState>(p, (_, next) {
      if (next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(next.errorMessage!),
          backgroundColor: AppColor.error,
          behavior: SnackBarBehavior.floating,
        ));
        n.clearError();
      }
    });

    final searchField = ReportSearchField(
      controller: _searchCtrl,
      onChanged: n.setSearch,
      submitOnly: true,
      hint: 'Search customer, press Enter',
      width: wide ? 280 : double.infinity,
    );

    final list = BranchReportInfiniteScroll(
      hasMore: state.pagination.hasNextPage,
      isLoading: state.pagination.isLoadingPage,
      onLoadMore: n.nextPage,
      child: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.entries.isEmpty
              ? const Center(
                  child: Text('No ledger entries found',
                      style: TextStyle(color: AppColor.textHint)))
              : wide
                  ? _LedgerTable(
                      entries: state.entries,
                      rs: _rs,
                      dateFmt: _dateTimeFmt,
                      loadingMore: state.pagination.isLoadingPage,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(pad, 8, pad, 24),
                      itemCount: state.entries.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _LedgerCard(
                        e: state.entries[i],
                        rs: _rs,
                        dateFmt: _dateTimeFmt,
                      ),
                    ),
    );

    return Scaffold(
      backgroundColor: reportBackground,
      appBar: ReportAppBar(
        title: 'Customer Ledger',
        actions: [
          ReportFilterButton(
            activeCount: hasFilter ? 1 : 0,
            onPressed: () => _openFilters(state),
          ),
          ReportRefreshButton(onPressed: n.load),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportKpiBar([
            DashboardStatCard(
                title: 'Entries',
                value: '${state.totalCount}',
                color: reportInk),
            DashboardStatCard(
                title: 'Total paid',
                value: _rs(state.totalPaid),
                color: reportInk),
          ]),
          if (!wide)
            Padding(
              padding: const EdgeInsets.fromLTRB(pad, 12, pad, 0),
              child: searchField,
            ),
          Expanded(
            child: wide
                ? ReportPanelCard(
                    child: Column(children: [
                      ReportToolbar(trailing: [searchField]),
                      Expanded(child: list),
                    ]),
                  )
                : list,
          ),
        ],
      ),
    );
  }
}

// ── Desktop table ────────────────────────────────────────────────────────────
class _LedgerTable extends StatelessWidget {
  final List<CustomerLedgerModel> entries;
  final String Function(double) rs;
  final DateFormat dateFmt;
  final bool loadingMore;

  const _LedgerTable({
    required this.entries,
    required this.rs,
    required this.dateFmt,
    required this.loadingMore,
  });

  @override
  Widget build(BuildContext context) => ReportDataTable<CustomerLedgerModel>(
        minWidth: 900,
        items: entries,
        footer: loadingMore ? const BranchReportLoadMoreStrip() : null,
        columns: [
          ReportColumn('Customer', (e, _) => ReportCell(e.customerName),
              flex: 5),
          ReportColumn(
              'Date & time',
              (e, _) => ReportCell(dateFmt.format(e.createdAt.toLocal()),
                  muted: true),
              flex: 4),
          ReportColumn('Previous',
              (e, _) => ReportCell(rs(e.previousAmount), muted: true),
              right: true),
          ReportColumn(
              'Paid', (e, _) => ReportCell(rs(e.payAmount), strong: true),
              right: true),
          ReportColumn('New balance', (e, _) => ReportCell(rs(e.newAmount)),
              right: true),
          ReportColumn(
              'Method', (e, _) => _MethodChip(e.paymentMethod), flex: 2),
          ReportColumn(
              'User / notes',
              (e, _) => ReportCell(
                  [
                    if ((e.userFullName ?? '').isNotEmpty) e.userFullName!,
                    if ((e.notes ?? '').isNotEmpty) e.notes!,
                  ].join(', '),
                  muted: true),
              flex: 4),
        ],
      );
}

class _MethodChip extends StatelessWidget {
  final String method;
  const _MethodChip(this.method);

  @override
  Widget build(BuildContext context) => ReportCell(
      method.isEmpty
          ? ''
          : '${method[0].toUpperCase()}${method.substring(1).toLowerCase()}',
      muted: true);
}

// ── Mobile card ──────────────────────────────────────────────────────────────
class _LedgerCard extends StatelessWidget {
  final CustomerLedgerModel e;
  final String Function(double) rs;
  final DateFormat dateFmt;
  const _LedgerCard({required this.e, required this.rs, required this.dateFmt});

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, String value, {Color? color, bool bold = false}) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 10.5, color: AppColor.textHint)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                        color: color ?? const Color(0xFF1A1D23))),
              ),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(e.customerName.isEmpty ? '—' : e.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1A1D23))),
            ),
            _MethodChip(e.paymentMethod),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            cell('Previous', rs(e.previousAmount)),
            cell('Paid', rs(e.payAmount),
                color: const Color(0xFF10B981), bold: true),
            cell('New Balance', rs(e.newAmount), bold: true),
          ]),
          const SizedBox(height: 8),
          Text(
            dateFmt.format(e.createdAt.toLocal()) +
                ((e.userFullName ?? '').isNotEmpty ? '  •  ${e.userFullName}' : '') +
                ((e.notes ?? '').isNotEmpty ? '  •  ${e.notes}' : ''),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppColor.textHint),
          ),
        ],
      ),
    );
  }
}
