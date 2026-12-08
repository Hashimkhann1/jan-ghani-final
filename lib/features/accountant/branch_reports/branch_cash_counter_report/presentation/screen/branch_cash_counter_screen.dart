import '../../../common/action/report_refresh_button.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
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
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F8FC),
        elevation:        0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Cash Counter Report',
          style: TextStyle(
            fontSize:   22,
            fontWeight: FontWeight.w700,
            color:      Color(0xFF1A1D23),
          ),
        ),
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
          const SizedBox(width: 4),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [

        // ── Period Summary Card ───────────────────────────────────────
        _PeriodSummaryCard(summary: summary, fmtAmt: fmtAmt),

        const SizedBox(height: 16),

        ReportTableCard(
          section: ReportSection(
            name: 'Daily',
            title: 'Daily Breakdown — ${summary.days.length} days',
            columns: const [
              'Date', 'Cash Sale', 'Card Sale', 'Credit Sale', 'Installment',
              'Cash In', 'Cash Out', 'Total Sale', 'Total Amount',
            ],
            rows: [
              for (final d in summary.days)
                [
                  dayFmt.format(d.date),
                  fmtAmt(d.cashSale),
                  fmtAmt(d.cardSale),
                  fmtAmt(d.creditSale),
                  fmtAmt(d.installment),
                  fmtAmt(d.cashIn),
                  fmtAmt(d.cashOut),
                  fmtAmt(d.totalSale),
                  fmtAmt(d.totalAmount),
                ],
            ],
            textCols: const {0},
          ),
        ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Period Summary Card
// ══════════════════════════════════════════════════════════════════════════════
class _PeriodSummaryCard extends StatelessWidget {
  final BranchCashCounterSummary summary;
  final String Function(double)  fmtAmt;

  const _PeriodSummaryCard({
    required this.summary,
    required this.fmtAmt,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: const Color(0xFFEEEEEE)),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset:     const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [

          // ── Header ───────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: BranchColor.navy.withOpacity(0.06),
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(14)),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color:        BranchColor.navy.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const AppIcon('ic_cash_registration',
                    size: 16, color: BranchColor.navy),
              ),
              const SizedBox(width: 10),
              const Text(
                'Period Summary',
                style: TextStyle(
                  fontSize:   14,
                  fontWeight: FontWeight.w700,
                  color:      BranchColor.navy,
                ),
              ),
            ]),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [

                // ── Sales 2x2 grid ────────────────────────────────────
                Row(children: [
                  Expanded(
                    child: _SummaryGridCard(
                      icon:  'ic_cash_sale',
                      label: 'Cash Sale',
                      value: fmtAmt(summary.totalCashSale),
                      color: AppColor.success,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryGridCard(
                      icon:  'ic_card_sale',
                      label: 'Card Sale',
                      value: fmtAmt(summary.totalCardSale),
                      color: AppColor.info,
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: _SummaryGridCard(
                      icon:  'ic_credit_sale',
                      label: 'Credit Sale',
                      value: fmtAmt(summary.totalCreditSale),
                      color: AppColor.warning,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryGridCard(
                      icon:  'ic_installment',
                      label: 'Installment',
                      value: fmtAmt(summary.totalInstallment),
                      color: BranchColor.navy,
                    ),
                  ),
                ]),

                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFE5E7EB)),
                const SizedBox(height: 12),

                // ── Cash In / Out row ─────────────────────────────────
                Row(children: [
                  Expanded(
                    child: _SummaryGridCard(
                      icon:  'ic_cash_in',
                      label: 'Cash In',
                      value: fmtAmt(summary.totalCashIn),
                      color: AppColor.success,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryGridCard(
                      icon:  'ic_cash_out',
                      label: 'Cash Out',
                      value: fmtAmt(summary.totalCashOut),
                      color: AppColor.error,
                      prefix: '- ',
                    ),
                  ),
                ]),

                const SizedBox(height: 12),
                const Divider(height: 1, color: Color(0xFFE5E7EB)),
                const SizedBox(height: 12),

                // ── Totals row ────────────────────────────────────────
                Row(children: [
                  Expanded(
                    child: _SummaryGridCard(
                      icon:  'ic_cash_registration',
                      label: 'Total Sale',
                      value: fmtAmt(summary.totalSale),
                      color: BranchColor.navy,
                      large: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryGridCard(
                      icon:  'ic_bank_net',
                      label: 'Total Amount',
                      value: fmtAmt(summary.totalAmount),
                      color: const Color(0xFF8B5CF6),
                      large: true,
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Summary Grid Card ──────────────────────────────────────────────────────
class _SummaryGridCard extends StatelessWidget {
  final String   icon;
  final String   label;
  final String   value;
  final Color    color;
  final String   prefix;
  final bool     large;

  const _SummaryGridCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.prefix = '',
    this.large  = false,
  });

  @override
  Widget build(BuildContext context) =>
      DashboardStatCard(title: label, value: '$prefix$value', color: color, iconAsset: icon, compact: !large);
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