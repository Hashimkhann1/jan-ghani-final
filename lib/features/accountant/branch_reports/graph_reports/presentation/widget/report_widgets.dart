import 'package:flutter/material.dart';
import '../../../../../../core/color/branch_color.dart';
import '../../../common/export/report_excel_export.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../data/model/graph_report_model.dart';

const reportBorder = Color(0xFFE3E6F0);
const reportInk = Color(0xFF1A1D23);
const reportMuted = Color(0xFF8A8FA3);
const reportBackground = Color(0xFFF7F8FC);

const kpiGreen = Color(0xFF2E7D32);
const kpiBlue = BranchColor.navy;
const kpiAmber = Color(0xFFE08A00);
const kpiPink = Color(0xFFC2185B);
const kpiRed = Color(0xFFC62828);
const kpiTeal = Color(0xFF00897B);

class Kpi {
  final String label, value;
  final Color color;
  const Kpi(this.label, this.value, this.color);
}

/// Ek table: screen aur export dono isi se bante hain.
class ReportSection {
  final String title;
  final String name;
  final List<String> columns;
  final List<List<String>> rows;
  final List<String>? footer;

  /// Left-align hone wale columns (baqi numbers, right-align).
  final Set<int> textCols;

  const ReportSection({
    required this.title,
    required this.name,
    required this.columns,
    required this.rows,
    required this.textCols,
    this.footer,
    this.cellColor,
  });

  /// Kisi cell ka text rang (profit / loss, status).
  final Color? Function(int row, int col)? cellColor;

  ExcelSheetData toSheet(String reportTitle, String subtitle) =>
      ExcelSheetData(
        name: name,
        title: reportTitle,
        subtitle: subtitle,
        columns: [
          for (var i = 0; i < columns.length; i++)
            ExcelColumn(columns[i], width: textCols.contains(i) ? 24 : 16),
        ],
        rows: rows,
        totals: footer,
      );
}

/// Left rang wali patti ke saath KPI cards.
class KpiRow extends StatelessWidget {
  const KpiRow(this.kpis, {super.key});
  final List<Kpi> kpis;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final cols = c.maxWidth > 1100 ? 4 : (c.maxWidth > 560 ? 2 : 1);
        const gap = 14.0;
        final width = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final k in kpis)
              SizedBox(
                width: width,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                          left: BorderSide(color: k.color, width: 4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(k.label,
                            style: const TextStyle(
                                fontSize: 12, color: reportMuted)),
                        const SizedBox(height: 4),
                        Text(k.value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: k.color)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      });
}

/// Safed card mein table: header, zebra rows, aakhir mein total row.
class ReportTableCard extends StatelessWidget {
  const ReportTableCard({super.key, required this.section, this.onRowTap});
  final ReportSection section;
  final ValueChanged<int>? onRowTap;

  @override
  Widget build(BuildContext context) {
    TableRow row(List<String> cells,
        {bool header = false, bool total = false, int? index}) {
      return TableRow(
        decoration: BoxDecoration(
          color: header
              ? const Color(0xFFF1F2F8)
              : total
                  ? const Color(0xFFE9EDF7)
                  : (index ?? 0).isOdd
                      ? const Color(0xFFFAFAFD)
                      : Colors.white,
        ),
        children: [
          for (var i = 0; i < cells.length; i++)
            TableRowInkWell(
              onTap: index != null && onRowTap != null
                  ? () => onRowTap!(index)
                  : null,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Text(
                  cells[i],
                  textAlign: section.textCols.contains(i)
                      ? TextAlign.left
                      : TextAlign.right,
                  style: TextStyle(
                    fontSize: header ? 12 : 13,
                    fontWeight:
                        header || total ? FontWeight.w700 : FontWeight.w500,
                    color: header
                        ? const Color(0xFF4B5160)
                        : (index == null
                                ? null
                                : section.cellColor?.call(index, i)) ??
                            reportInk,
                  ),
                ),
              ),
            ),
        ],
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: reportBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(section.title,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: reportInk)),
          const SizedBox(height: 12),
          if (section.rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                  child:
                      Text('No data', style: TextStyle(color: reportMuted))),
            )
          else
            LayoutBuilder(
              builder: (_, c) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: c.maxWidth),
                  child: Table(
                    defaultColumnWidth: const IntrinsicColumnWidth(),
                    border: const TableBorder(
                      horizontalInside:
                          BorderSide(color: reportBorder, width: 0.6),
                      bottom: BorderSide(color: reportBorder),
                    ),
                    children: [
                      row(section.columns, header: true),
                      for (var i = 0; i < section.rows.length; i++)
                        row(section.rows[i], index: i),
                      if (section.footer != null)
                        row(section.footer!, total: true),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Outline wala date field — label upar, calendar icon (ya clear button).
class ReportDateField extends StatelessWidget {
  const ReportDateField(
      {super.key,
      required this.label,
      required this.value,
      required this.onTap,
      this.onClear});
  final String label;

  /// Khali = abhi koi date nahi chuni.
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 170,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: InputDecorator(
            isEmpty: value.isEmpty,
            decoration: InputDecoration(
              labelText: label,
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              suffixIcon: onClear != null && value.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: onClear,
                    )
                  : const Icon(Icons.calendar_today_outlined,
                      size: 16, color: BranchColor.navy),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: reportBorder),
              ),
            ),
            child: Text(value, style: const TextStyle(fontSize: 13)),
          ),
        ),
      );
}

class ReportFilterBox extends StatelessWidget {
  const ReportFilterBox({super.key, required this.child, this.width = 140});
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: reportBorder),
        ),
        child: child,
      );
}

class ReportError extends StatelessWidget {
  const ReportError({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(30),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kpiRed)),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      );
}

/// Row ki detail right side se slide hone wale panel mein.
Future<void> showReportPanel(
  BuildContext context, {
  required String title,
  required List<Widget> children,
}) =>
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: const Color(0x33101223),
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOut)),
        child: child,
      ),
      pageBuilder: (context, _, __) {
        final screen = MediaQuery.sizeOf(context).width;
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: reportBackground,
            elevation: 12,
            child: SizedBox(
              width: screen < 720 ? screen : 640,
              height: double.infinity,
              child: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(title,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

/// Panel ke andar "label  value" wali line.
class ReportDetailField extends StatelessWidget {
  const ReportDetailField(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 150,
              child: Text(label, style: const TextStyle(color: reportMuted)),
            ),
            Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

/// Panel mein server se aane wali table (loading / error ke saath).
class ReportAsyncTable<T> extends StatefulWidget {
  const ReportAsyncTable(
      {super.key, required this.load, required this.section});
  final Future<List<T>> Function() load;
  final ReportSection Function(List<T> rows) section;

  @override
  State<ReportAsyncTable<T>> createState() => _ReportAsyncTableState<T>();
}

class _ReportAsyncTableState<T> extends State<ReportAsyncTable<T>> {
  late final Future<List<T>> _future = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<T>>(
        future: _future,
        builder: (_, snap) {
          if (snap.hasError) {
            return Text('Error: ${snap.error}',
                style: const TextStyle(color: kpiRed));
          }
          if (!snap.hasData) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return ReportTableCard(section: widget.section(snap.data!));
        },
      );
}

typedef RangeFilter = ({DateTime from, DateTime to, int? weekday});

const reportWeekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Filter" button ka dialog: jaldi wale periods, Start / End date aur
/// (Daily report mein) din. Apply par [onApply] ko nayi values milti hain.
Future<void> showRangeFilter(
  BuildContext context, {
  required RangeFilter current,
  required RangeFilter initial,
  required ValueChanged<RangeFilter> onApply,
  bool showWeekday = false,
}) {
  var value = current;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final periods = {
    'Today': today,
    'This Month': DateTime(today.year, today.month, 1),
    'This Year': DateTime(today.year, 1, 1),
  };

  return showReportFilterDialog(
    context: context,
    onApply: () => onApply(value),
    content: StatefulBuilder(builder: (ctx, setLocal) {
      Future<void> pick(bool isStart) async {
        final picked = await showDatePicker(
          context: ctx,
          initialDate: isStart ? value.from : value.to,
          firstDate: DateTime(2020),
          lastDate: today,
        );
        if (picked == null) return;
        setLocal(() {
          var from = isStart ? picked : value.from;
          var to = isStart ? value.to : picked;
          if (from.isAfter(to)) isStart ? to = from : from = to;
          value = (from: from, to: to, weekday: value.weekday);
        });
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in periods.entries)
                ChoiceChip(
                  label: Text(p.key),
                  showCheckmark: false,
                  selected: value.from == p.value && value.to == today,
                  onSelected: (_) => setLocal(() => value =
                      (from: p.value, to: today, weekday: value.weekday)),
                ),
              ActionChip(
                label: const Text('Reset'),
                onPressed: () => setLocal(() => value = initial),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ReportDateField(
              label: 'Start date',
              value: day(value.from),
              onTap: () => pick(true)),
          const SizedBox(height: 14),
          ReportDateField(
              label: 'End date',
              value: day(value.to),
              onTap: () => pick(false)),
          if (showWeekday) ...[
            const SizedBox(height: 14),
            DropdownButtonFormField<int?>(
              initialValue: value.weekday,
              decoration: const InputDecoration(
                  labelText: 'Day', isDense: true),
              items: [
                const DropdownMenuItem<int?>(
                    value: null, child: Text('All days')),
                for (var i = 0; i < 7; i++)
                  DropdownMenuItem<int?>(
                      value: i + 1, child: Text(reportWeekdays[i])),
              ],
              onChanged: (v) => setLocal(
                  () => value = (from: value.from, to: value.to, weekday: v)),
            ),
          ],
        ],
      );
    }),
  );
}
