import '../../../common/action/report_refresh_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../common/export/report_export_button.dart';
import '../../data/service/branch_stock_inventory_logs_export_sheets.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../../core/widget/app_icon.dart';
import '../../../common/pagination/branch_report_pagination_controls.dart';
import '../../data/model/branch_stock_inventory_logs_model.dart';
import '../provider/branch_stock_inventory_logs_provider.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

class BranchStockInventoryLogsScreen extends ConsumerStatefulWidget {
  const BranchStockInventoryLogsScreen({super.key, required this.branchId});
  final String branchId;

  @override
  ConsumerState<BranchStockInventoryLogsScreen> createState() =>
      _BranchStockInventoryLogsScreenState();
}

class _BranchStockInventoryLogsScreenState
    extends ConsumerState<BranchStockInventoryLogsScreen> {
  final _startCtrl = TextEditingController();
  final _endCtrl   = TextEditingController();
  final _dateFmt   = DateFormat('dd MMM yyyy');

  bool _isDesktop(BuildContext ctx) =>
      MediaQuery.of(ctx).size.width >= 800;

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final state  = ref.read(
        branchStockInventoryLogsProvider(widget.branchId));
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
        .read(branchStockInventoryLogsProvider(widget.branchId).notifier)
        .applyDateFilter(picked, newEnd);
  }

  Future<void> _pickEndDate() async {
    final state  = ref.read(
        branchStockInventoryLogsProvider(widget.branchId));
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
        .read(branchStockInventoryLogsProvider(widget.branchId).notifier)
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
    ref
        .read(branchStockInventoryLogsProvider(widget.branchId).notifier)
        .clearFilter();
  }

  void _openFilters() {
    final provider = branchStockInventoryLogsProvider(widget.branchId);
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
    final state = ref.watch(
        branchStockInventoryLogsProvider(widget.branchId));
    final notifier = ref.read(
        branchStockInventoryLogsProvider(widget.branchId).notifier);
    final desktop   = _isDesktop(context);
    final hasFilter = state.startDate != null || state.endDate != null;

    ref.listen<BranchStockInventoryLogsState>(
      branchStockInventoryLogsProvider(widget.branchId),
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
          ? _Layout(
        desktop:    true,
        state:      state,
        notifier:   notifier,
        hasFilter:  hasFilter,
        onFilters:  _openFilters,
      )
          : _Layout(
        desktop:    false,
        state:      state,
        notifier:   notifier,
        hasFilter:  hasFilter,
        onFilters:  _openFilters,
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Shared layout — a header bar + date filter + count card + expandable log
// list. The number of changed fields per entry varies, so a fixed table
// doesn't fit this data well; both desktop and mobile use the same
// expandable-card list, just with different chrome/padding.
// ══════════════════════════════════════════════════════════════════════════════
class _Layout extends StatelessWidget {
  final bool                   desktop;
  final BranchStockInventoryLogsState state;
  final dynamic                notifier;
  final bool                   hasFilter;
  final VoidCallback onFilters;

  const _Layout({
    required this.desktop,
    required this.state,
    required this.notifier,
    required this.hasFilter,
    required this.onFilters,
  });

  @override
  Widget build(BuildContext context) {
    final hPad = desktop ? 28.0 : 16.0;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          color:   Colors.white,
          padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 16),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_rounded,
                    color: Color(0xFF1A1D23)),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFFF7F8FC),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text('Stock Inventory Logs',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize:   22,
                      fontWeight: FontWeight.w700,
                      color:      Color(0xFF1A1D23),
                    )),
              ),
              ReportFilterButton(
                onPressed:   onFilters,
                activeCount: hasFilter ? 1 : 0,
              ),
              ReportExportButton(
                fileNamePrefix: 'stock_inventory_logs',
                filled: true,
                enabled: state.entries.isNotEmpty,
                loadSheets: () async => BranchStockInventoryLogsExportSheets.build(
                  entries: await notifier.fetchAllForExport(),
                  startDate: state.startDate,
                  endDate: state.endDate,
                ),
              ),
              ReportRefreshButton(onPressed: notifier.load),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFEEEEEE)),

        Container(
          color:   Colors.white,
          padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 14),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 10,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color:        BranchColor.navy.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: BranchColor.navy.withOpacity(0.15)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppIcon('ic_calendar',
                        size: 14, color: BranchColor.navy),
                    const SizedBox(width: 8),
                    Text('${state.totalCount} changes',
                        style: const TextStyle(
                          fontSize:   13,
                          fontWeight: FontWeight.w700,
                          color:      BranchColor.navy,
                        )),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFEEEEEE)),

        Expanded(
          child: state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : state.entries.isEmpty
              ? const _EmptyState()
              : ListView(
            padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 16),
            children: [
              ReportTableCard(
                section: _section(state.entries),
                onRowTap: (i) => _openLog(context, state.entries[i]),
              ),
            ],
          ),
        ),
        if (!state.isLoading && state.entries.isNotEmpty)
          BranchReportPaginationControls(
            page:        state.pagination.page,
            hasNextPage: state.pagination.hasNextPage,
            isLoading:   state.pagination.isLoadingPage,
            onNext:      notifier.nextPage,
            onPrevious:  notifier.previousPage,
          ),
      ],
    );

    if (desktop) return body;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: SafeArea(child: body),
    );
  }
}



class _ChangeRow extends StatelessWidget {
  final StockLogFieldChange change;
  const _ChangeRow({required this.change});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(change.label,
              style: const TextStyle(
                fontSize:   12,
                fontWeight: FontWeight.w600,
                color:      AppColor.textSecondary,
              )),
        ),
        Expanded(
          child: Text(change.oldValue,
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontSize: 12,
                  color: AppColor.textHint,
                  decoration: TextDecoration.lineThrough)),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Icon(Icons.arrow_forward_rounded,
              size: 13, color: AppColor.textHint),
        ),
        Expanded(
          child: Text(change.newValue,
              textAlign: TextAlign.left,
              style: const TextStyle(
                fontSize:   12,
                fontWeight: FontWeight.w700,
                color:      Color(0xFF1A1D23),
              )),
        ),
      ],
    ),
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
        AppIcon('ic_total_products',
            size: 64, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        Text('No stock changes found',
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

final _logDateFmt = DateFormat('dd MMM yyyy, hh:mm a');

ReportSection _section(List<BranchStockInventoryLogEntry> entries) =>
    ReportSection(
      name: 'Stock Logs',
      title: 'Stock and price changes',
      columns: const ['Date', 'Product', 'Change', 'Fields Changed'],
      rows: [
        for (final e in entries)
          [
            _logDateFmt.format(e.createdAt.toLocal()),
            e.productName.isEmpty ? '—' : e.productName,
            e.changeTypeLabel,
            '${e.changes.length}',
          ],
      ],
      textCols: const {0, 1, 2},
    );

void _openLog(BuildContext context, BranchStockInventoryLogEntry e) {
  showReportPanel(
    context,
    title: e.productName.isEmpty ? 'Stock Log' : e.productName,
    children: [
      ReportDetailField('Date', _logDateFmt.format(e.createdAt.toLocal())),
      ReportDetailField('Change', e.changeTypeLabel),
      const SizedBox(height: 10),
      for (final c in e.changes) _ChangeRow(change: c),
    ],
  );
}
