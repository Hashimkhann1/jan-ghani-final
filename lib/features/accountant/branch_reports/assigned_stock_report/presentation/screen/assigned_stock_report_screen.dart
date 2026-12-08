import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../../core/widget/app_icon.dart';
import '../../../accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import '../../../common/action/report_refresh_button.dart';
import '../../../common/pagination/branch_report_pagination.dart';
import '../../../common/pagination/branch_report_pagination_controls.dart';
import '../../data/model/assigned_stock_model.dart';
import '../provider/assigned_stock_provider.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';
import '../../../common/filter/report_filter_dialog.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

final _numFmt  = NumberFormat('#,##0.##');
final _dateFmt = DateFormat('dd MMM yyyy');
final _dtFmt   = DateFormat('dd MMM yyyy, hh:mm a');

Color _statusColor(String s) {
  switch (s) {
    case 'accepted': return AppColor.success;
    case 'rejected': return AppColor.error;
    default:         return const Color(0xFFD97706);
  }
}

String _statusLabel(String s) =>
    s.isEmpty ? '—' : s[0].toUpperCase() + s.substring(1);

/// Stock the warehouse assigned to this branch (stock transfers), with the
/// products inside each transfer.
class AssignedStockReportScreen extends ConsumerStatefulWidget {
  const AssignedStockReportScreen({super.key, required this.branchId});
  final String branchId;

  @override
  ConsumerState<AssignedStockReportScreen> createState() =>
      _AssignedStockReportScreenState();
}

class _AssignedStockReportScreenState
    extends ConsumerState<AssignedStockReportScreen> {
  Future<void> _pickDate({required bool isFrom}) async {
    final provider = assignedStockProvider(widget.branchId);
    final state    = ref.read(provider);
    final notifier = ref.read(provider.notifier);
    final picked = await showDatePicker(
      context:     context,
      initialDate: isFrom ? state.fromDate : state.toDate,
      firstDate:   DateTime(2020),
      lastDate:    DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null) return;
    isFrom ? notifier.setFromDate(picked) : notifier.setToDate(picked);
  }

  void _openFilters() {
    final provider = assignedStockProvider(widget.branchId);
    showReportFilterDialog(
      context: context,
      content: Consumer(builder: (_, ref, __) {
        final state    = ref.watch(provider);
        final notifier = ref.read(provider.notifier);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in const [null, 'pending', 'accepted', 'rejected'])
                  _StatusChip(
                    label:    s == null ? 'All' : _statusLabel(s),
                    color:    s == null ? BranchColor.navy : _statusColor(s),
                    selected: state.status == s,
                    onTap:    () => notifier.setStatus(s),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _DateButton(
              label: 'Start date',
              value: _dateFmt.format(state.fromDate),
              onTap: () => _pickDate(isFrom: true),
            ),
            const SizedBox(height: 14),
            _DateButton(
              label: 'End date',
              value: _dateFmt.format(state.toDate),
              onTap: () => _pickDate(isFrom: false),
            ),
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = assignedStockProvider(widget.branchId);
    final state    = ref.watch(provider);
    final notifier = ref.read(provider.notifier);

    ref.listen<AssignedStockState>(provider, (_, next) {
      if (next.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:         Text(next.errorMessage!),
          backgroundColor: AppColor.error,
          behavior:        SnackBarBehavior.floating,
        ));
        notifier.clearError();
      }
    });

    final rows = state.pageRows;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: ReportAppBar(
        title: 'Assigned Stock',
        actions: [
          ReportFilterButton(
            range: (state.fromDate, state.toDate),
            activeCount: state.status == null ? 0 : 1,
            onPressed: _openFilters,
          ),
          ReportRefreshButton(onPressed: notifier.load),
        ],
      ),
      body: Column(
        children: [
          ReportKpiBar([
            DashboardStatCard(
                title: 'Transfers',
                value: '${state.filtered.length}',
                color: reportInk),
            DashboardStatCard(
                title: 'Total units',
                value: _numFmt.format(state.totalUnits),
                color: reportInk),
            DashboardStatCard(
                title: 'Cost value',
                value: _numFmt.format(state.totalCost),
                color: reportInk),
            DashboardStatCard(
                title: 'Sale value',
                value: _numFmt.format(state.totalSale),
                color: reportInk),
          ]),
          Expanded(
            child: ReportPanelCard(
              child: Column(children: [
                Expanded(
                  child: state.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : rows.isEmpty
                          ? const _EmptyState()
                          : ReportDataTable<AssignedStockTransfer>(
                              minWidth: 900,
                              items: rows,
                              onTap: (t) => _openTransfer(context, t),
                              columns: [
                                ReportColumn(
                                    'Transfer #',
                                    (t, _) => ReportCell(t.transferNumber,
                                        strong: true)),
                                ReportColumn(
                                    'Date',
                                    (t, _) => ReportCell(
                                        _dtFmt.format(t.assignedAt),
                                        muted: true),
                                    flex: 4),
                                ReportColumn(
                                    'Assigned by',
                                    (t, _) =>
                                        ReportCell(t.assignedByName ?? ''),
                                    flex: 4),
                                ReportColumn(
                                    'Status',
                                    (t, _) => ReportCell(
                                        _statusLabel(t.status),
                                        color: _statusColor(t.status)),
                                    mobileTag: true),
                                ReportColumn('Products',
                                    (t, _) => ReportCell('${t.items.length}'),
                                    flex: 2, right: true),
                                ReportColumn(
                                    'Units',
                                    (t, _) => ReportCell(
                                        _numFmt.format(t.totalUnits)),
                                    flex: 2, right: true),
                                ReportColumn(
                                    'Cost',
                                    (t, _) => ReportCell(
                                        _numFmt.format(t.totalCost)),
                                    right: true),
                                ReportColumn(
                                    'Sale',
                                    (t, _) => ReportCell(
                                        _numFmt.format(t.totalSale)),
                                    right: true),
                              ],
                            ),
                ),
                if (!state.isLoading && rows.isNotEmpty)
                  BranchReportPaginationControls(
                    page:        state.page,
                    hasNextPage: state.hasNextPage,
                    onNext:      notifier.nextPage,
                    onPrevious:  notifier.previousPage,
                    totalCount:  state.filtered.length,
                    totalPages:  (state.filtered.length /
                            BranchReportPagination.pageSize).ceil(),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}


class _StatusChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  const _StatusChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(20),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? color : color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(
            fontSize:   12,
            fontWeight: FontWeight.w600,
            color:      selected ? Colors.white : color,
          )),
    ),
  );
}

class _DateButton extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  const _DateButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) =>
      ReportDateField(label: label, value: value, onTap: onTap);
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon('ic_total_products', size: 64, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        Text('No assigned stock found',
            style: TextStyle(
              fontSize:   16,
              fontWeight: FontWeight.w600,
              color:      Colors.grey.shade500,
            )),
        const SizedBox(height: 6),
        Text('Try changing the date range or status',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade400)),
      ],
    ),
  );
}

void _openTransfer(BuildContext context, AssignedStockTransfer t) {
  showReportPanel(
    context,
    title: 'Transfer ${t.transferNumber}',
    children: [
      ReportDetailField('Date', _dtFmt.format(t.assignedAt)),
      ReportDetailField('Assigned By', t.assignedByName ?? '—'),
      ReportDetailField('Status', _statusLabel(t.status)),
      if (t.notes.isNotEmpty) ReportDetailField('Notes', t.notes),
      const SizedBox(height: 14),
      ReportTableCard(
        section: ReportSection(
          name: 'Items',
          title: 'Products',
          columns: const ['Product', 'Quantity'],
          rows: [
            for (final i in t.items)
              [i.productName, '${_numFmt.format(i.quantitySent)} ${i.unit}'],
          ],
          textCols: const {0},
        ),
      ),
    ],
  );
}
