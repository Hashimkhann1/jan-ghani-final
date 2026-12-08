import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import '../../../common/action/report_refresh_button.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../common/export/report_export_button.dart';
import '../../data/service/customer_logs_export_sheets.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../../core/widget/app_icon.dart';
import '../../../common/pagination/branch_report_infinite_scroll.dart';
import '../../data/model/customer_logs_model.dart';
import '../provider/customer_logs_provider.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

class CustomerLogsScreen extends ConsumerStatefulWidget {
  const CustomerLogsScreen({super.key, required this.branchId});
  final String branchId;

  @override
  ConsumerState<CustomerLogsScreen> createState() =>
      _CustomerLogsScreenState();
}

class _CustomerLogsScreenState extends ConsumerState<CustomerLogsScreen> {
  final _startCtrl = TextEditingController();
  final _endCtrl   = TextEditingController();
  final _dateFmt   = DateFormat('dd MMM yyyy');
  final _amtFmt    = NumberFormat('#,##,###', 'en_IN');

  bool _isDesktop(BuildContext ctx) =>
      MediaQuery.of(ctx).size.width >= 800;

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final state  = ref.read(customerLogsProvider(widget.branchId));
    final picked = await showDatePicker(
      context:     context,
      initialDate: state.startDate ?? DateTime.now(),
      firstDate:   DateTime(2020),
      lastDate:    DateTime.now().add(const Duration(days: 1)),
      builder:     _dateTheme,
    );
    if (picked == null) return;
    _startCtrl.text = _dateFmt.format(picked);
    final endDate   = state.endDate;
    final newEnd    = (endDate != null && endDate.isBefore(picked))
        ? null
        : endDate;
    if (newEnd == null) _endCtrl.clear();
    await ref
        .read(customerLogsProvider(widget.branchId).notifier)
        .applyDateFilter(picked, newEnd);
  }

  Future<void> _pickEndDate() async {
    final state  = ref.read(customerLogsProvider(widget.branchId));
    final picked = await showDatePicker(
      context:     context,
      initialDate: state.endDate ?? state.startDate ?? DateTime.now(),
      firstDate:   state.startDate ?? DateTime(2020),
      lastDate:    DateTime.now().add(const Duration(days: 1)),
      builder:     _dateTheme,
    );
    if (picked == null) return;
    _endCtrl.text = _dateFmt.format(picked);
    await ref
        .read(customerLogsProvider(widget.branchId).notifier)
        .applyDateFilter(state.startDate, picked);
  }

  Widget _dateTheme(BuildContext ctx, Widget? child) => Theme(
    data: Theme.of(ctx).copyWith(
      colorScheme: const ColorScheme.light(
        primary:   BranchColor.navy,
        onPrimary: Colors.white,
        onSurface: Color(0xFF1A1D23),
      ),
    ),
    child: child!,
  );

  void _clearFilter() {
    _startCtrl.clear();
    _endCtrl.clear();
    ref.read(customerLogsProvider(widget.branchId).notifier).clearFilter();
  }

  void _openFilters() {
    final provider = customerLogsProvider(widget.branchId);
    showReportFilterDialog(
      context: context,
      onReset: _clearFilter,
      content: Consumer(builder: (ctx, ref, _) {
        final state = ref.watch(provider);
        final n     = ref.read(provider.notifier);
        return Row(
          children: [
            Expanded(
              child: _DateField(
                controller: _startCtrl,
                hint:       'Start Date',
                icon:       'ic_calendar',
                onTap:      _pickStartDate,
                onClear:    _startCtrl.text.isNotEmpty
                    ? () {
                        _startCtrl.clear();
                        n.applyDateFilter(null, state.endDate);
                      }
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('—',
                  style: TextStyle(
                      color:      Colors.grey.shade400,
                      fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: _DateField(
                controller: _endCtrl,
                hint:       'End Date',
                icon:       'ic_calendar',
                onTap:      _pickEndDate,
                onClear:    _endCtrl.text.isNotEmpty
                    ? () {
                        _endCtrl.clear();
                        n.applyDateFilter(state.startDate, null);
                      }
                    : null,
              ),
            ),
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state    = ref.watch(customerLogsProvider(widget.branchId));
    final notifier = ref.read(customerLogsProvider(widget.branchId).notifier);
    final desktop   = _isDesktop(context);
    final hasFilter = state.startDate != null || state.endDate != null;

    ref.listen<CustomerLogsState>(
      customerLogsProvider(widget.branchId),
          (_, next) {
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
      },
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: desktop
          ? _DesktopLayout(
        state:      state,
        notifier:   notifier,
        amtFmt:     _amtFmt,
        hasFilter:  hasFilter,
        onFilters:  _openFilters,
      )
          : _MobileLayout(
        state:      state,
        notifier:   notifier,
        amtFmt:     _amtFmt,
        hasFilter:  hasFilter,
        onFilters:  _openFilters,
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// DESKTOP LAYOUT
// ══════════════════════════════════════════════════════════════════════════════
class _DesktopLayout extends StatelessWidget {
  final CustomerLogsState     state;
  final dynamic               notifier;
  final NumberFormat          amtFmt;
  final bool                  hasFilter;
  final VoidCallback onFilters;

  const _DesktopLayout({
    required this.state,
    required this.notifier,
    required this.amtFmt,
    required this.hasFilter,
    required this.onFilters,
  });

  @override
  Widget build(BuildContext context) {
    String money(double v) => 'Rs ${amtFmt.format(v.toInt())}';
    final dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportAppBar(
          title: 'Customer Logs',
          actions: [
            ReportFilterButton(
              onPressed:   onFilters,
              activeCount: hasFilter ? 1 : 0,
            ),
            ReportExportButton(
              fileNamePrefix: 'customer_logs',
              filled: true,
              enabled: state.entries.isNotEmpty,
              loadSheets: () async => CustomerLogsExportSheets.build(
                entries: await notifier.fetchAllForExport(),
                startDate: state.startDate,
                endDate: state.endDate,
              ),
            ),
            ReportRefreshButton(onPressed: notifier.load),
          ],
        ),
        ReportKpiBar([
          DashboardStatCard(
              title: 'Entries',
              value: '${state.totalCount}',
              color: reportInk),
          DashboardStatCard(
              title: 'Total increase',
              value: money(state.totalIncrease),
              color: reportInk),
          DashboardStatCard(
              title: 'Total decrease',
              value: money(state.totalDecrease),
              color: reportInk),
          DashboardStatCard(
              title: 'Net change',
              value: money(state.netChange),
              color: reportInk),
        ]),
        Expanded(
          child: ReportPanelCard(
            child: Column(children: [
              Expanded(
                child: BranchReportInfiniteScroll(
                  hasMore:    state.pagination.hasNextPage,
                  isLoading:  state.pagination.isLoadingPage,
                  onLoadMore: notifier.nextPage,
                  child: state.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : state.entries.isEmpty
                          ? const _EmptyState()
                          : ReportDataTable<CustomerLogEntry>(
                              items: state.entries,
                              columns: [
                                ReportColumn('Customer',
                                    (e, _) => ReportCell(e.customerName),
                                    flex: 6),
                                ReportColumn(
                                    'Date & time',
                                    (e, _) => ReportCell(
                                        dateFmt.format(e.createdAt.toLocal()),
                                        muted: true),
                                    flex: 4),
                                ReportColumn(
                                    'Old balance',
                                    (e, _) => ReportCell(money(e.oldBalance),
                                        muted: true),
                                    right: true),
                                ReportColumn(
                                    'Change',
                                    (e, _) => ReportCell(
                                        '${e.isIncrease ? '+' : '-'}'
                                        '${money(e.changeAmount.abs())}',
                                        strong: true),
                                    right: true),
                                ReportColumn(
                                    'New balance',
                                    (e, _) => ReportCell(money(e.newBalance)),
                                    right: true),
                              ],
                            ),
                ),
              ),
              if (state.pagination.isLoadingPage)
                const BranchReportLoadMoreStrip(),
            ]),
          ),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// MOBILE LAYOUT
// ══════════════════════════════════════════════════════════════════════════════
class _MobileLayout extends StatelessWidget {
  final CustomerLogsState     state;
  final dynamic               notifier;
  final NumberFormat          amtFmt;
  final bool                  hasFilter;
  final VoidCallback onFilters;

  const _MobileLayout({
    required this.state,
    required this.notifier,
    required this.amtFmt,
    required this.hasFilter,
    required this.onFilters,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F8FC),
        elevation:        0,
        surfaceTintColor: Colors.transparent,
        title: const Text('Customer Logs',
            style: TextStyle(
              fontSize:   22,
              fontWeight: FontWeight.w800,
              color:      Color(0xFF1A1D23),
            )),
        actions: [
          ReportFilterButton(
            onPressed:   onFilters,
            activeCount: hasFilter ? 1 : 0,
          ),
          ReportExportButton(
            fileNamePrefix: 'customer_logs',
            enabled: state.entries.isNotEmpty,
            loadSheets: () async => CustomerLogsExportSheets.build(
              entries: await notifier.fetchAllForExport(),
              startDate: state.startDate,
              endDate: state.endDate,
            ),
          ),
          ReportRefreshButton(onPressed: notifier.load),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Container(height: 1, color: const Color(0xFFE5E7EB)),

          if (!state.isLoading)
            Container(
              color:   Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      _MobileSummaryCard(
                        label: 'Entries',
                        value: '${state.totalCount}',
                        icon:  'ic_total_sale',
                        color: BranchColor.navy,
                      ),
                      const SizedBox(width: 10),
                      _MobileSummaryCard(
                        label: 'Increase',
                        value:
                        'Rs ${amtFmt.format(state.totalIncrease.toInt())}',
                        icon:  'ic_cash_in',
                        color: const Color(0xFF10B981),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _MobileSummaryCard(
                        label: 'Decrease',
                        value:
                        'Rs ${amtFmt.format(state.totalDecrease.toInt())}',
                        icon:  'ic_cash_out',
                        color: const Color(0xFFF97316),
                      ),
                      const SizedBox(width: 10),
                      _MobileSummaryCard(
                        label: 'Net Change',
                        value:
                        'Rs ${amtFmt.format(state.netChange.toInt())}',
                        icon:  'sidebar_icons/difference',
                        color: state.netChange >= 0
                            ? const Color(0xFF10B981)
                            : AppColor.error,
                      ),
                    ],
                  ),
                ],
              ),
            ),

          Container(height: 6, color: const Color(0xFFF7F8FC)),

          if (!state.isLoading && state.entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Row(children: [
                Text('${state.totalCount} entries',
                    style: const TextStyle(
                        fontSize: 12, color: AppColor.textHint)),
              ]),
            ),

          Expanded(
            child: BranchReportInfiniteScroll(
              hasMore:    state.pagination.hasNextPage,
              isLoading:  state.pagination.isLoadingPage,
              onLoadMore: notifier.nextPage,
              child: state.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : state.entries.isEmpty
                  ? const _EmptyState()
                  : RefreshIndicator(
                onRefresh: notifier.load,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: state.entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _LogCard(
                    entry:  state.entries[i],
                    amtFmt: amtFmt,
                  ),
                ),
              ),
            ),
          ),
          if (state.pagination.isLoadingPage)
            const BranchReportLoadMoreStrip(),
        ],
      ),
    );
  }
}

class _MobileSummaryCard extends StatelessWidget {
  final String   label;
  final String   value;
  final String   icon;
  final Color    color;

  const _MobileSummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: DashboardStatCard(
      title:     label,
      value:     value,
      iconAsset: icon,
      color:     color,
      compact:   true,
    ),
  );
}

class _LogCard extends StatelessWidget {
  final CustomerLogEntry entry;
  final NumberFormat     amtFmt;

  const _LogCard({required this.entry, required this.amtFmt});

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('dd MMM yyyy  •  hh:mm a');
    final color   = entry.isIncrease
        ? const Color(0xFF10B981)
        : const Color(0xFFF97316);

    return Container(
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: const Color(0xFFEEEEEE)),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset:     const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width:  46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        color.withOpacity(0.15),
                        color.withOpacity(0.05),
                      ],
                      begin: Alignment.topLeft,
                      end:   Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: AppIcon(
                    entry.isIncrease ? 'ic_cash_in' : 'ic_cash_out',
                    color: color,
                    size:  20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.customerName.isNotEmpty
                            ? entry.customerName
                            : '—',
                        style: const TextStyle(
                          fontSize:   14,
                          fontWeight: FontWeight.w700,
                          color:      Color(0xFF1A1D23),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(children: [
                        const AppIcon('ic_calendar',
                            size: 10, color: AppColor.textHint),
                        const SizedBox(width: 3),
                        Text(
                          dateFmt.format(entry.createdAt.toLocal()),
                          style: const TextStyle(
                              fontSize: 10, color: AppColor.textHint),
                        ),
                      ]),
                    ],
                  ),
                ),
                Text(
                  '${entry.isIncrease ? '+' : '-'}Rs '
                      '${amtFmt.format(entry.changeAmount.abs().toInt())}',
                  style: TextStyle(
                    fontSize:   15,
                    fontWeight: FontWeight.w800,
                    color:      color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color:        const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFEEEEEE)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _AmountBlock(
                      label: 'Old Balance',
                      value:
                      'Rs ${amtFmt.format(entry.oldBalance.toInt())}',
                    ),
                  ),
                  Container(width: 1, height: 28, color: const Color(0xFFE5E7EB)),
                  Expanded(
                    child: _AmountBlock(
                      label: 'New Balance',
                      value:
                      'Rs ${amtFmt.format(entry.newBalance.toInt())}',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountBlock extends StatelessWidget {
  final String label;
  final String value;

  const _AmountBlock({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize:   12,
          fontWeight: FontWeight.w700,
          color:      Color(0xFF1A1D23),
        ),
      ),
      const SizedBox(height: 2),
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 10,
          color:    AppColor.textHint,
        ),
      ),
    ],
  );
}

// ══════════════════════════════════════════════════════════════════════════════
// Shared Widgets
// ══════════════════════════════════════════════════════════════════════════════
class _DateField extends StatelessWidget {
  final TextEditingController controller;
  final String                hint;
  final String                icon;
  final VoidCallback          onTap;
  final VoidCallback?         onClear;

  const _DateField({
    required this.controller,
    required this.hint,
    required this.icon,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) =>
      ReportDateField(label: hint, value: controller.text, onTap: onTap, onClear: onClear);
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon('sidebar_icons/customer_account', size: 64, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        Text('No customer logs found',
            style: TextStyle(
              fontSize:   16,
              fontWeight: FontWeight.w600,
              color:      Colors.grey.shade500,
            )),
        const SizedBox(height: 6),
        Text('Try changing the date filter',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade400)),
      ],
    ),
  );
}
