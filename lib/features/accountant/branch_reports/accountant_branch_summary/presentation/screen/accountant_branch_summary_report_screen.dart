import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/graph_reports/presentation/widget/report_widgets.dart';
import '../../../common/action/report_refresh_button.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../../core/color/app_color.dart';
import '../../data/model/accountant_branch_summary_model.dart';
import '../provider/accountant_branch_summary_provider.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

class BranchSummaryReportScreen extends ConsumerStatefulWidget {
  const BranchSummaryReportScreen({required this.branchId, super.key});
  final String branchId;

  @override
  ConsumerState<BranchSummaryReportScreen> createState() =>
      _BranchSummaryReportScreenState();
}

class _BranchSummaryReportScreenState
    extends ConsumerState<BranchSummaryReportScreen> {
  final _dateFmt  = DateFormat('dd MMM yyyy');
  final _dayFmt   = DateFormat('EEE, dd MMM');
  final _amtFmt   = NumberFormat('#,##,###', 'en_IN');
  final _fromCtrl = TextEditingController();
  final _toCtrl   = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromCtrl.text = _dateFmt.format(DateTime(now.year, now.month, 1));
    _toCtrl.text   = _dateFmt.format(DateTime(now.year, now.month, now.day));
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  String _fmt(double v) => 'Rs ${_amtFmt.format(v.toInt())}';

  Future<void> _pickDate(BuildContext context, bool isFrom) async {
    final state  = ref.read(branchSummaryProvider(widget.branchId));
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
      final n = ref.read(branchSummaryProvider(widget.branchId).notifier);
      if (isFrom) {
        _fromCtrl.text = _dateFmt.format(picked);
        n.setFromDate(picked);
      } else {
        _toCtrl.text = _dateFmt.format(picked);
        n.setToDate(picked);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state    = ref.watch(branchSummaryProvider(widget.branchId));
    final notifier = ref.read(branchSummaryProvider(widget.branchId).notifier);

    ref.listen<BranchSummaryState>(
        branchSummaryProvider(widget.branchId), (prev, next) {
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
      backgroundColor: reportBackground,
      appBar: ReportAppBar(
        title: 'Branch Summary Report',
        actions: [
          ReportRefreshButton(onPressed: notifier.load),
          TextButton(
            onPressed: () {
              notifier.setThisMonth();
              final n = DateTime.now();
              _fromCtrl.text = _dateFmt.format(DateTime(n.year, n.month, 1));
              _toCtrl.text   = _dateFmt.format(DateTime(n.year, n.month, n.day));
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
      body: Column(children: [

        // ── Date Filters ──────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            SizedBox(
              width: 180,
              child: _DateField(
                label:      'Start Date',
                controller: _fromCtrl,
                onTap:      () => _pickDate(context, true),
              ),
            ),
            SizedBox(
              width: 180,
              child: _DateField(
                label:      'End Date',
                controller: _toCtrl,
                onTap:      () => _pickDate(context, false),
              ),
            ),
          ]),
        ),

        // ── Body ──────────────────────────────────────────
        Expanded(
          child: state.isLoading
              ? const Center(child: CircularProgressIndicator())
              : state.summary == null || state.summary!.days.isEmpty
              ? const _EmptyState()
              : _SummaryBody(
            summary: state.summary!,
            dayFmt:  _dayFmt,
            fmtAmt:  _fmt,
          ),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════
//  Body
// ═══════════════════════════════════════════════════════════

class _SummaryBody extends StatelessWidget {
  final BranchSummaryReport     summary;
  final DateFormat              dayFmt;
  final String Function(double) fmtAmt;

  const _SummaryBody({
    required this.summary,
    required this.dayFmt,
    required this.fmtAmt,
  });

  @override
  Widget build(BuildContext context) {
    DashboardStatCard card(String title, double value) => DashboardStatCard(
        title: title, value: fmtAmt(value), color: reportInk);
    ReportColumn<BranchSummaryDay> money(
            String label, double Function(BranchSummaryDay) value,
            {bool strong = false}) =>
        ReportColumn(
            label, (d, _) => ReportCell(fmtAmt(value(d)), strong: strong),
            right: true);

    final table = ReportPanelCard(
      child: ReportDataTable<BranchSummaryDay>(
        minWidth: 1100,
        items: summary.days,
        columns: [
          ReportColumn('Date', (d, _) => ReportCell(dayFmt.format(d.date))),
          money('Cash sale', (d) => d.totalCashSale),
          money('Card sale', (d) => d.totalCardSale),
          money('Credit sale', (d) => d.totalCreditSale),
          money('Installment', (d) => d.totalInstallment),
          money('Cash in', (d) => d.totalCashIn),
          money('Cash out', (d) => d.totalCashOut),
          money('Expense', (d) => d.totalExpense),
          money('Total sale', (d) => d.totalSale, strong: true),
          money('Total amount', (d) => d.totalAmount, strong: true),
        ],
      ),
    );

    // Chhoti screen par cards table ko daba na den: poora page scroll ho.
    return LayoutBuilder(
      builder: (_, c) => SingleChildScrollView(
        child: Column(children: [
          ReportKpiBar([
            card('Cash sale', summary.totalCashSale),
            card('Card sale', summary.totalCardSale),
            card('Credit sale', summary.totalCreditSale),
            card('Installment', summary.totalInstallment),
            card('Total sale', summary.totalSale),
          ]),
          ReportKpiBar([
            card('Cash in', summary.totalCashIn),
            card('Cash out', summary.totalCashOut),
            card('Expense', summary.totalExpense),
            card('Total amount', summary.totalAmount),
          ], padding: const EdgeInsets.fromLTRB(16, 12, 16, 0)),
          SizedBox(
            height: c.maxHeight > 520 ? c.maxHeight - 220 : 360,
            child: table,
          ),
        ]),
      ),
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label,
          style: const TextStyle(
              fontSize:   11,
              fontWeight: FontWeight.w600,
              color:      AppColor.textSecondary)),
      const SizedBox(height: 4),
      TextField(
        controller:   controller,
        readOnly:     true,
        onTap:        onTap,
        cursorHeight: 14,
        style: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.calendar_today_outlined,
              size: 16, color: BranchColor.navy),
          filled:    true,
          fillColor: AppColor.grey100,
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 10, vertical: 12),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:   BorderSide.none),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide:
              const BorderSide(color: AppColor.grey200)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                  color: BranchColor.navy, width: 1.5)),
        ),
      ),
    ],
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.summarize_outlined,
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