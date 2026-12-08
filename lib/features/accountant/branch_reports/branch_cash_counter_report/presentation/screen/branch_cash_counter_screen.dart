import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import '../../../accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import '../../../common/action/report_refresh_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../../core/widget/app_icon.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../data/model/branch_cash_counter_model.dart';
import '../../../common/export/report_excel_export.dart';
import '../../../common/export/report_export_button.dart';
import '../../data/service/branch_cash_counter_excel_service.dart';
import '../provider/branch_cash_counter_provider.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

class BranchCashCounterReportScreen extends ConsumerStatefulWidget {
  const BranchCashCounterReportScreen(
      {required this.branchId, super.key});
  final String branchId;

  @override
  ConsumerState<BranchCashCounterReportScreen> createState() =>
      _BranchCashCounterReportScreenState();
}

class _BranchCashCounterReportScreenState
    extends ConsumerState<BranchCashCounterReportScreen> {
  final _dateFmt  = DateFormat('dd MMM yyyy');
  final _dayFmt   = DateFormat('EEE, dd MMM');
  final _amtFmt   = NumberFormat('#,##,###', 'en_IN');
  final _fromCtrl = TextEditingController();
  final _toCtrl   = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromCtrl.text =
        _dateFmt.format(DateTime(now.year, now.month, 1));
    _toCtrl.text =
        _dateFmt.format(DateTime(now.year, now.month, now.day));
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  String _fmt(double v) => 'Rs ${_amtFmt.format(v.toInt())}';

  // ── Export (Excel / PDF / CSV) — one row per day for the current range ──
  Future<List<ExcelSheetData>> _exportSheets() async {
    final provider = branchCashCounterProvider(widget.branchId);
    final state    = ref.read(provider);
    final summary  = state.summary;
    if (summary == null || summary.days.isEmpty) return const [];

    final branchName = await ref.read(provider.notifier).fetchBranchName();
    return BranchCashCounterExcelService.exportSheets(
      summary:    summary,
      branchName: branchName,
      fromDate:   state.fromDate,
      toDate:     state.toDate,
    );
  }

  Future<void> _pickDate(BuildContext context, bool isFrom) async {
    final state  = ref.read(branchCashCounterProvider(widget.branchId));
    final init   = isFrom ? state.fromDate : state.toDate;
    final picked = await showDatePicker(
      context:     context,
      initialDate: init,
      firstDate:   DateTime(2024),
      lastDate:    DateTime.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme:
          const ColorScheme.light(primary: BranchColor.navy),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      final n =
      ref.read(branchCashCounterProvider(widget.branchId).notifier);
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
        ref.read(branchCashCounterProvider(widget.branchId).notifier)
            .setThisMonth();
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
    final state    = ref.watch(branchCashCounterProvider(widget.branchId));
    final notifier =
    ref.read(branchCashCounterProvider(widget.branchId).notifier);

    ref.listen<BranchCashCounterState>(
        branchCashCounterProvider(widget.branchId), (prev, next) {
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

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      appBar: ReportAppBar(
        title: 'Cash Counter Report',
        actions: [
          ReportFilterButton(range: (state.fromDate, state.toDate), onPressed: _openFilters),
          ReportExportButton(
            fileNamePrefix: 'cash_counter_report',
            loadSheets: _exportSheets,
          ),
          ReportRefreshButton(onPressed: notifier.load),
          TextButton(
            onPressed: () {
              notifier.setThisMonth();
              final n = DateTime.now();
              _fromCtrl.text =
                  _dateFmt.format(DateTime(n.year, n.month, 1));
              _toCtrl.text =
                  _dateFmt.format(DateTime(n.year, n.month, n.day));
            },
            child: const Text('Month'),
          ),
          TextButton(
            onPressed: () {
              notifier.setToday();
              final d = DateTime.now();
              final c = DateTime(d.year, d.month, d.day);
              _fromCtrl.text = _dateFmt.format(c);
              _toCtrl.text   = _dateFmt.format(c);
            },
            child: const Text('Today'),
          ),
        ],
      ),
      body: Column(
        children: [

          // ── Body ─────────────────────────────────────────────────────
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : state.summary == null ||
                state.summary!.days.isEmpty
                ? const _EmptyState()
                : _CounterBody(
              summary: state.summary!,
              dayFmt:  _dayFmt,
              fmtAmt:  _fmt,
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Body
// ══════════════════════════════════════════════════════════════════════════════
class _CounterBody extends StatelessWidget {
  final BranchCashCounterSummary summary;
  final DateFormat               dayFmt;
  final String Function(double)  fmtAmt;

  const _CounterBody({
    required this.summary,
    required this.dayFmt,
    required this.fmtAmt,
  });

  @override
  Widget build(BuildContext context) {
    final days = summary.days;
    DashboardStatCard card(String title, double value) => DashboardStatCard(
        title: title, value: fmtAmt(value), color: reportInk);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportKpiBar([
          card('Total sale', days.fold(0, (s, d) => s + d.totalSale)),
          card('Total amount', days.fold(0, (s, d) => s + d.totalAmount)),
          card('Cash in', days.fold(0, (s, d) => s + d.cashIn)),
          card('Cash out', days.fold(0, (s, d) => s + d.cashOut)),
        ]),
        Expanded(
          child: ReportPanelCard(
            child: ReportDataTable<BranchCashCounterDay>(
              minWidth: 1000,
              items: days,
              columns: [
                ReportColumn(
                    'Date', (d, _) => ReportCell(dayFmt.format(d.date))),
                ReportColumn(
                    'Cash sale', (d, _) => ReportCell(fmtAmt(d.cashSale)),
                    right: true),
                ReportColumn(
                    'Card sale', (d, _) => ReportCell(fmtAmt(d.cardSale)),
                    right: true),
                ReportColumn(
                    'Credit sale', (d, _) => ReportCell(fmtAmt(d.creditSale)),
                    right: true),
                ReportColumn('Installment',
                    (d, _) => ReportCell(fmtAmt(d.installment)),
                    right: true),
                ReportColumn(
                    'Cash in', (d, _) => ReportCell(fmtAmt(d.cashIn)),
                    right: true),
                ReportColumn(
                    'Cash out', (d, _) => ReportCell(fmtAmt(d.cashOut)),
                    right: true),
                ReportColumn('Total sale',
                    (d, _) => ReportCell(fmtAmt(d.totalSale), strong: true),
                    right: true),
                ReportColumn('Total amount',
                    (d, _) => ReportCell(fmtAmt(d.totalAmount), strong: true),
                    right: true),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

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
        AppIcon('ic_cash_registration',
            size: 64, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        Text(
          'Koi data nahi mila',
          style: TextStyle(
            fontSize:   16,
            fontWeight: FontWeight.w600,
            color:      Colors.grey.shade500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Date range change karein',
          style: TextStyle(
              fontSize: 13, color: Colors.grey.shade400),
        ),
      ],
    ),
  );
}