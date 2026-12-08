import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import '../../../common/action/report_refresh_button.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../../../core/color/app_color.dart';
import '../../../../../../core/widget/app_icon.dart';
import '../../data/model/accountant_customer_model.dart';
import '../../../common/export/branch_export_lookups.dart';
import '../../../common/export/report_excel_export.dart';
import '../../../common/export/report_export_button.dart';
import '../../data/service/accountant_customer_excel_service.dart';
import '../../data/service/customer_report_pdf_service.dart';
import '../provider/accountant_customer_provider.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';

class AccountantCustomerReportScreen extends ConsumerStatefulWidget {
  const AccountantCustomerReportScreen(
      {super.key, required this.branchId});
  final String branchId;

  @override
  ConsumerState<AccountantCustomerReportScreen> createState() =>
      _AccountantCustomerReportScreenState();
}

class _AccountantCustomerReportScreenState
    extends ConsumerState<AccountantCustomerReportScreen> {
  final _searchCtrl = TextEditingController();
  final _amtFmt     = NumberFormat('#,##,###', 'en_IN');

  String _fmt(double v) => 'Rs ${_amtFmt.format(v.toInt())}';
  String get _branchId  => widget.branchId;

  bool _isDesktop(BuildContext ctx) =>
      MediaQuery.of(ctx).size.width >= 800;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── Export PDF — hamesha current filtered list use karta hai ─────────────
  Future<void> _exportPdf(
      BuildContext context, AccountantCustomerReportState state) async {
    try {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Generating PDF...'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ));

      await AccountantCustomerReportPdfService.exportAndShare(
        items: state.filtered,
        filterType: state.filterType,
        searchQuery: state.searchQuery,
        totalCustomers: state.summary.totalCustomers,
        activeCustomers: state.summary.activeCustomers,
        totalOutstanding: state.summary.totalOutstanding,
        limitExceededCount: state.summary.limitExceededCount,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Export failed: $e'),
          backgroundColor: AppColor.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  // ── Export (Excel / PDF / CSV) — the current filtered list ──────────────
  Future<List<ExcelSheetData>> _exportSheets(
      AccountantCustomerReportState state) async {
    if (state.filtered.isEmpty) return const [];
    final branchName =
        await BranchExportLookups(branchId: _branchId).branchName();
    return AccountantCustomerExcelService.exportSheets(
      items: state.filtered,
      branchName: branchName,
      filterType: state.filterType,
      searchQuery: state.searchQuery,
    );
  }

  Widget _exportButton(AccountantCustomerReportState state,
          {bool filled = false}) =>
      ReportExportButton(
        fileNamePrefix: 'customer_report',
        filled: filled,
        loadSheets: () => _exportSheets(state),
        customPdf: () => _exportPdf(context, state),
      );

  @override
  Widget build(BuildContext context) {
    final state    = ref.watch(
        accountantCustomerReportProvider(_branchId));
    final notifier = ref.read(
        accountantCustomerReportProvider(_branchId).notifier);
    final desktop  = _isDesktop(context);

    ref.listen<AccountantCustomerReportState>(
      accountantCustomerReportProvider(_branchId),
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
        searchCtrl: _searchCtrl,
        state:      state,
        notifier:   notifier,
        fmtAmt:     _fmt,
        exportButton: ({bool filled = false}) => _exportButton(state, filled: filled),
      )
          : _MobileLayout(
        searchCtrl: _searchCtrl,
        state:      state,
        notifier:   notifier,
        fmtAmt:     _fmt,
        exportButton: ({bool filled = false}) => _exportButton(state, filled: filled),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// DESKTOP LAYOUT
// ══════════════════════════════════════════════════════════════════════════════
class _DesktopLayout extends StatelessWidget {
  final TextEditingController          searchCtrl;
  final AccountantCustomerReportState  state;
  final dynamic                        notifier;
  final String Function(double)        fmtAmt;
  final Widget Function({bool filled}) exportButton;

  const _DesktopLayout({
    required this.searchCtrl,
    required this.state,
    required this.notifier,
    required this.fmtAmt,
    required this.exportButton,
  });

  @override
  Widget build(BuildContext context) {
    final summary = state.summary;
    final kpis = [
      DashboardStatCard(
        title: 'Customers',
        value: '${summary.totalCustomers}',
        subtitle: '${summary.activeCustomers} active',
        color: reportInk,
      ),
      DashboardStatCard(
        title: 'Outstanding balance',
        value: fmtAmt(summary.totalOutstanding),
        subtitle: 'Credit limit ${fmtAmt(summary.totalCreditLimit)}',
        color: reportInk,
      ),
      DashboardStatCard(
        title: 'Over credit limit',
        value: '${summary.limitExceededCount}',
        subtitle: 'customers',
        color: summary.limitExceededCount > 0 ? kpiRed : reportInk,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Page header ──────────────────────────────────────────────────
        Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: reportBorder)),
          ),
          padding: const EdgeInsets.fromLTRB(8, 10, 11, 10),
          child: Row(children: [
            IconButton(
              onPressed: () => Navigator.pop(context),
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded,
                  size: 20, color: reportInk),
            ),
            const SizedBox(width: 4),
            const Expanded(
              child: Text('Customer Report',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: reportInk)),
            ),
            exportButton(filled: true),
            ReportRefreshButton(onPressed: notifier.load),
          ]),
        ),

        // ── KPI cards ────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Row(children: [
            for (var i = 0; i < kpis.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: kpis[i]),
            ],
          ]),
        ),

        // ── Table card: tabs + search upar ───────────────────────────────
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(16),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(reportRadius),
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(reportRadius),
              border: Border.all(color: reportBorder),
            ),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
                child: Row(children: [
                  for (final f in const [
                    (null, 'All'),
                    ('credit', 'Credit'),
                    ('petrol', 'Petrol'),
                    ('exceeded', 'Over limit'),
                  ])
                    _Tab(
                      label: f.$2,
                      selected: state.filterType == f.$1,
                      onTap: () => notifier.setFilter(f.$1),
                    ),
                  const Spacer(),
                  SizedBox(
                    width: 260,
                    height: 36,
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: notifier.search,
                      style: const TextStyle(fontSize: 13),
                      textAlignVertical: TextAlignVertical.center,
                      decoration: InputDecoration(
                        hintText: 'Search name, phone or code',
                        hintStyle: const TextStyle(
                            fontSize: 13, color: reportMuted),
                        prefixIcon: const Icon(Icons.search_rounded,
                            size: 18, color: reportMuted),
                        suffixIcon: state.searchQuery.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    size: 16),
                                onPressed: () {
                                  searchCtrl.clear();
                                  notifier.search('');
                                },
                              ),
                        contentPadding: EdgeInsets.zero,
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide:
                              const BorderSide(color: BranchColor.line),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide:
                              const BorderSide(color: BranchColor.navy),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
              Expanded(
                child: state.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : state.filtered.isEmpty
                        ? const _EmptyState()
                        : _CustomerTable(
                            items: state.filtered, fmtAmt: fmtAmt),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Tab(
      {required this.label, required this.selected, required this.onTap});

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
          child: Text(label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? reportInk : reportMuted,
              )),
        ),
      );
}

// ── Customer Table ─────────────────────────────────────────────────────────

/// Header aur rows ek hi column widths use karte hain.
Widget _tableRow(List<Widget> cells) {
  const flex = [6, 3, 2, 3, 3, 2, 4, 2];
  const rightAligned = {3, 4, 5, 7};
  return Row(children: [
    for (var i = 0; i < cells.length; i++)
      Expanded(
        flex: flex[i],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Align(
            alignment: rightAligned.contains(i)
                ? Alignment.centerRight
                : Alignment.centerLeft,
            child: cells[i],
          ),
        ),
      ),
  ]);
}

class _CustomerTable extends StatelessWidget {
  final List<AccountantCustomerReportModel> items;
  final String Function(double)             fmtAmt;

  const _CustomerTable({required this.items, required this.fmtAmt});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        color: BranchColor.header,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: _tableRow([
          for (final h in const [
            'Customer', 'Phone', 'Type', 'Balance', 'Credit limit', 'Used',
            'Address', '',
          ])
            Text(h,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: BranchColor.onHeader)),
        ]),
      ),
      Expanded(
        child: ListView.separated(
          itemCount: items.length,
          separatorBuilder: (_, __) =>
              const Divider(height: 1, color: reportBorder),
          itemBuilder: (_, i) =>
              _CustomerTableRow(item: items[i], fmtAmt: fmtAmt),
        ),
      ),
    ]);
  }
}

class _CustomerTableRow extends StatelessWidget {
  final AccountantCustomerReportModel item;
  final String Function(double)       fmtAmt;

  const _CustomerTableRow({required this.item, required this.fmtAmt});

  static const _text = TextStyle(
      fontSize: 13, color: reportInk, fontFeatures: reportFigures);
  static const _muted = TextStyle(
      fontSize: 12, color: reportMuted, fontFeatures: reportFigures);

  Widget _line(String value, TextStyle style) => Text(value,
      maxLines: 1, overflow: TextOverflow.ellipsis, style: style);

  @override
  Widget build(BuildContext context) {
    final exceeded = item.isCreditLimitExceeded;
    final type = item.customerType;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: _tableRow([
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: item.name,
              child: _line(item.name,
                  _text.copyWith(fontWeight: FontWeight.w500)),
            ),
            _line(item.code, _muted),
          ],
        ),
        _line(item.phone.isEmpty ? '—' : item.phone, _text),
        _line(
            type.isEmpty
                ? '—'
                : '${type[0].toUpperCase()}${type.substring(1)}',
            _muted),
        _line(
            fmtAmt(item.balance),
            _text.copyWith(
                fontWeight: FontWeight.w600,
                color: exceeded ? kpiRed : reportInk)),
        _line(item.creditLimit > 0 ? fmtAmt(item.creditLimit) : '—', _muted),
        _line(
            item.creditLimit > 0
                ? '${(item.creditUsageRatio * 100).toStringAsFixed(0)}%'
                : '—',
            _text.copyWith(color: exceeded ? kpiRed : reportMuted)),
        Tooltip(
          message: item.address,
          child: _line(item.address.isEmpty ? '—' : item.address, _muted),
        ),
        // Reminder sirf jahan balance aur phone dono hon.
        item.phone.isNotEmpty && item.balance > 0
            ? TextButton(
                onPressed: () => _sendWhatsApp(context, item, fmtAmt),
                style: TextButton.styleFrom(
                  foregroundColor: BranchColor.navy,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
                child: const Text('Remind'),
              )
            : const SizedBox.shrink(),
      ]),
    );
  }
}

Future<void> _sendWhatsApp(
    BuildContext context,
    AccountantCustomerReportModel c,
    String Function(double) fmtAmt) async {
  final balance = fmtAmt(c.balance);
  final message =
      'السلام علیکم ${c.name} صاحب،\n\n'
      'امید ہے آپ بالکل ٹھیک ہوں گے۔\n\n'
      '*جان غنی اسٹور* کی طرف سے گزارش ہے کہ '
      'آپ کے اکاؤنٹ میں ابھی *Rs $balance* کا بقایا جات موجود ہے۔\n\n'
      'مہربانی فرما کر جلد از جلد کچھ رقم جمع کروائیں۔\n\n'
      'شکریہ 🙏\n*جان غنی اسٹور*';
  final phone    = c.phone.replaceAll(RegExp(r'[^0-9]'), '');
  final intlPhone =
  phone.startsWith('0') ? '92${phone.substring(1)}' : phone;
  final url      = Uri.parse(
      'https://wa.me/$intlPhone?text=${Uri.encodeComponent(message)}');
  if (await canLaunchUrl(url)) {
    await launchUrl(url, mode: LaunchMode.externalApplication);
  } else if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content:         Text('WhatsApp nahi khul raha'),
      backgroundColor: Colors.red,
      behavior:        SnackBarBehavior.floating,
    ));
  }
}


class _MobileLayout extends StatelessWidget {
  final TextEditingController         searchCtrl;
  final AccountantCustomerReportState state;
  final dynamic                       notifier;
  final String Function(double)       fmtAmt;
  final Widget Function({bool filled}) exportButton;

  const _MobileLayout({
    required this.searchCtrl,
    required this.state,
    required this.notifier,
    required this.fmtAmt,
    required this.exportButton,
  });

  @override
  Widget build(BuildContext context) {
    final summary = state.summary;
    final list = state.filtered;

    // Cards, search aur tabs list ke saath hi scroll hote hain.
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportKpiBar([
          DashboardStatCard(
              title: 'Customers',
              value: '${summary.totalCustomers}',
              color: reportInk),
          DashboardStatCard(
              title: 'Active',
              value: '${summary.activeCustomers}',
              color: reportInk),
          DashboardStatCard(
              title: 'Outstanding',
              value: fmtAmt(summary.totalOutstanding),
              color: reportInk),
          DashboardStatCard(
              title: 'Over limit',
              value: '${summary.limitExceededCount}',
              color: summary.limitExceededCount > 0 ? kpiRed : reportInk),
        ], padding: EdgeInsets.zero),
        const SizedBox(height: 12),
        ReportSearchField(
          controller: searchCtrl,
          onChanged: notifier.search,
          hint: 'Search name, phone or code',
          width: double.infinity,
        ),
        const SizedBox(height: 4),
        Row(children: [
          for (final t in const [
            (null, 'All'),
            ('credit', 'Credit'),
            ('petrol', 'Petrol'),
            ('exceeded', 'Over limit'),
          ])
            ReportTab(
              label: t.$2,
              selected: state.filterType == t.$1,
              onTap: () => notifier.setFilter(t.$1),
            ),
        ]),
      ],
    );

    return Scaffold(
      backgroundColor: reportBackground,
      appBar: ReportAppBar(
        title: 'Customer Report',
        actions: [
          exportButton(),
          ReportRefreshButton(onPressed: notifier.load),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: notifier.load,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                itemCount: list.isEmpty ? 2 : list.length + 1,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  if (i == 0) return header;
                  if (list.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: _EmptyState(),
                    );
                  }
                  return _CustomerCard(customer: list[i - 1], fmtAmt: fmtAmt);
                },
              ),
            ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Customer Card (Mobile)
// ══════════════════════════════════════════════════════════════════════════════
class _CustomerCard extends StatelessWidget {
  final AccountantCustomerReportModel customer;
  final String Function(double)       fmtAmt;

  const _CustomerCard({
    required this.customer,
    required this.fmtAmt,
  });

  Future<void> _sendWhatsAppReminder(BuildContext context) async {
    final balance   = fmtAmt(customer.balance);
    final name      = customer.name;
    final message   =
        'السلام علیکم $name صاحب،\n\n'
        'امید ہے آپ بالکل ٹھیک ہوں گے۔\n\n'
        '*جان غنی اسٹور* کی طرف سے گزارش ہے کہ '
        'آپ کے اکاؤنٹ میں ابھی *Rs $balance* کا بقایا جات موجود ہے۔\n\n'
        'مہربانی فرما کر جلد از جلد کچھ رقم جمع کروائیں تاکہ '
        'آپ کا اکاؤنٹ درست رہے اور آپ کو مزید سہولت مل سکے۔\n\n'
        'شکریہ 🙏\n*جان غنی اسٹور*';
    final phone     =
    customer.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final intlPhone =
    phone.startsWith('0') ? '92${phone.substring(1)}' : phone;
    final url       = Uri.parse(
        'https://wa.me/$intlPhone?text=${Uri.encodeComponent(message)}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:         Text('WhatsApp nahi khul raha'),
        backgroundColor: Colors.red,
        behavior:        SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = customer;
    final over = c.isCreditLimitExceeded;
    final type = c.customerType.isEmpty
        ? ''
        : '${c.customerType[0].toUpperCase()}${c.customerType.substring(1)}';
    final canRemind = c.phone.isNotEmpty && c.balance > 0;
    const muted = TextStyle(fontSize: 12, color: reportMuted);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(reportRadius),
        border: Border.all(color: reportBorder),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: BranchColor.navy,
                borderRadius: BorderRadius.circular(reportRadius),
              ),
              child: Text(
                c.name.trim().isEmpty ? '?' : c.name.trim()[0].toUpperCase(),
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: reportInk)),
                  const SizedBox(height: 2),
                  Text(
                      [c.phone, c.code].where((v) => v.isNotEmpty).join('  ·  '),
                      style: muted),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(fmtAmt(c.balance),
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        fontFeatures: reportFigures,
                        color: over ? kpiRed : reportInk)),
                const SizedBox(height: 2),
                Text(type, style: muted),
              ],
            ),
          ]),
        ),
        const Divider(height: 1, color: reportBorder),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (c.creditLimit > 0)
                    Text(
                      over
                          ? 'Limit ${fmtAmt(c.creditLimit)}  ·  '
                              '${fmtAmt(c.balance - c.creditLimit)} over'
                          : 'Limit ${fmtAmt(c.creditLimit)}  ·  '
                              '${(c.creditUsageRatio * 100).toStringAsFixed(0)}% used',
                      style: over ? muted.copyWith(color: kpiRed) : muted,
                    ),
                  Text(c.address.isEmpty ? 'No address' : c.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted),
                ],
              ),
            ),
            // Button na ho tab bhi height barabar rahe.
            SizedBox(
              height: 40,
              child: canRemind
                  ? TextButton.icon(
                      onPressed: () => _sendWhatsAppReminder(context),
                      icon: const AppIcon('ic_message',
                          size: 15, color: BranchColor.navy),
                      label: const Text('Remind'),
                      style: TextButton.styleFrom(
                          foregroundColor: BranchColor.navy),
                    )
                  : null,
            ),
          ]),
        ),
      ]),
    );
  }
}
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon('sidebar_icons/customer',
            size: 64, color: Colors.grey.shade300),
        const SizedBox(height: 16),
        Text('Koi customer nahi mila',
            style: TextStyle(
              fontSize:   16,
              fontWeight: FontWeight.w600,
              color:      Colors.grey.shade500,
            )),
        const SizedBox(height: 6),
        Text('Search change karein ya filter hatayein',
            style: TextStyle(
                fontSize: 13, color: Colors.grey.shade400)),
      ],
    ),
  );
}
