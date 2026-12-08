import 'package:flutter/material.dart';
import '../../../../../../core/color/branch_color.dart';
import '../../../common/export/report_excel_export.dart';
import '../../../common/filter/report_filter_dialog.dart';
import '../../data/model/graph_report_model.dart';
import '../../../accountant_dashboard/presentation/widget/dashboard_stat_card.dart';

const reportBorder = Color(0xFFE4E7EC);
const reportInk = Color(0xFF101828);
const reportMuted = Color(0xFF667085);
const reportBackground = Color(0xFFF7F8FA);
const reportRadius = 8.0;

/// Numbers ek jaisi chaurai ke, taake columns seedhe rahein.
const reportFigures = [FontFeature.tabularFigures()];

const kpiGreen = Color(0xFF067647);
const kpiBlue = BranchColor.navy;
const kpiAmber = Color(0xFFE08A00);
const kpiPink = Color(0xFFC2185B);
const kpiRed = Color(0xFFB42318);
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
    this.mainCol,
  });

  /// Phone par tile ke daayen dikhne wala column (null = aakhri number).
  final int? mainCol;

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

/// KPI cards ek row mein; jagah kam ho to wrap.
class KpiRow extends StatelessWidget {
  const KpiRow(this.kpis, {super.key});
  final List<Kpi> kpis;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        // Phone par bhi ek row mein do card.
        final cols = c.maxWidth > 1100 ? 4 : 2;
        const gap = 12.0;
        final width = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final k in kpis)
              SizedBox(
                width: width,
                child: DashboardStatCard(
                    title: k.label, value: k.value, color: k.color),
              ),
          ],
        );
      });
}

/// Card mein table: title, navy header, patli lines, aakhir mein total row.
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
              ? BranchColor.header
              : total
                  ? reportBackground
                  : Colors.white,
        ),
        children: [
          for (var i = 0; i < cells.length; i++)
            TableRowInkWell(
              onTap: index != null && onRowTap != null
                  ? () => onRowTap!(index)
                  : null,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    i == 0 ? 16 : 12,
                    header ? 9 : 10,
                    i == cells.length - 1 ? 16 : 12,
                    header ? 9 : 10),
                child: Text(
                  cells[i],
                  textAlign: section.textCols.contains(i)
                      ? TextAlign.left
                      : TextAlign.right,
                  style: TextStyle(
                    fontSize: header ? 12 : 13,
                    fontFeatures: reportFigures,
                    fontWeight: header || total
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: header
                        ? BranchColor.onHeader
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

    final narrow = isNarrowReport(context);

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(reportRadius),
      ),
      // Border upar se, taake navy header usay dhaanp na de.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(reportRadius),
        border: Border.all(color: reportBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Text(section.title,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: reportInk)),
          ),
          if (section.rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                  child:
                      Text('No data', style: TextStyle(color: reportMuted))),
            )
          else if (narrow)
            ..._tiles()
          else
            LayoutBuilder(
              builder: (_, c) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: c.maxWidth),
                  child: Table(
                    defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
                    border: const TableBorder(
                      horizontalInside: BorderSide(color: reportBorder),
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

  List<Widget> _tiles() {
    final cols = section.columns;
    final visible = [
      for (var i = 0; i < cols.length; i++)
        if (cols[i] != '#') i,
    ];
    final title = visible.first;
    final second = visible.length > 1 ? visible[1] : null;
    final subtitle =
        second != null && section.textCols.contains(second) ? second : null;
    final numbers = visible.where((i) => !section.textCols.contains(i));
    final main = section.mainCol ?? (numbers.isEmpty ? null : numbers.last);

    Widget text(List<String> cells, int col, int? row, {bool strong = false}) =>
        Text(cells[col],
            style: TextStyle(
              fontSize: 13,
              fontFeatures: reportFigures,
              fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
              color:
                  (row == null ? null : section.cellColor?.call(row, col)) ??
                      reportInk,
            ));

    Widget tile(List<String> cells, int? row) => ReportExpandTile(
          key: PageStorageKey<String>('${section.name}-${row ?? 'total'}'),
          title: row == null
              ? const Text('Total',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: reportInk))
              : text(cells, title, row),
          subtitle: row == null || subtitle == null ? null : cells[subtitle],
          value: main == null ? null : text(cells, main, row, strong: true),
          caption: main == null
              ? null
              : Text(cols[main],
                  style: const TextStyle(fontSize: 11, color: reportMuted)),
          details: [
            for (final i in visible)
              if (i != title &&
                  i != main &&
                  (row == null || i != subtitle) &&
                  cells[i].isNotEmpty &&
                  !(row == null && cells[i] == 'Total'))
                (cols[i], text(cells, i, row)),
          ],
          onView:
              row != null && onRowTap != null ? () => onRowTap!(row) : null,
        );

    return [
      for (var i = 0; i < section.rows.length; i++) ...[
        const Divider(height: 1, color: reportBorder),
        tile(section.rows[i], i),
      ],
      if (section.footer != null) ...[
        const Divider(height: 1, color: reportBorder),
        ColoredBox(color: reportBackground, child: tile(section.footer!, null)),
      ],
    ];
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

/// Is se tang screen par tables ki jagah expansion tiles.
bool isNarrowReport(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 600;

/// Phone par table ki ek row: band ho to naam aur ahem raqam, kholne par
/// baqi columns.
class ReportExpandTile extends StatelessWidget {
  const ReportExpandTile({
    super.key,
    required this.title,
    required this.details,
    this.subtitle,
    this.value,
    this.caption,
    this.leading,
    this.onView,
  });

  final Widget title;
  final String? subtitle;
  final Widget? value;
  final Widget? caption;
  final Widget? leading;
  final List<(String, Widget)> details;
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            leading: leading,
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            iconColor: reportInk,
            collapsedIconColor: reportMuted,
            title: Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title,
                    if ((subtitle ?? '').isNotEmpty)
                      Text(subtitle!,
                          style: const TextStyle(
                              fontSize: 12, color: reportMuted)),
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [value!, if (caption != null) caption!],
                ),
              ],
            ]),
            children: [
              for (final (label, child) in details)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Text(label,
                        style: const TextStyle(
                            fontSize: 12, color: reportMuted)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Align(
                          alignment: Alignment.centerRight, child: child),
                    ),
                  ]),
                ),
              if (onView != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                      onPressed: onView, child: const Text('View details')),
                ),
            ],
          ),
        ),
      );
}

/// Invoice ka ek item: naam, "qty × price", aur total. Table ke baghair.
class ReportItemLine extends StatelessWidget {
  const ReportItemLine(
      {super.key,
      required this.name,
      required this.detail,
      required this.total});
  final String name;
  final String detail;
  final String total;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(fontSize: 13, color: reportInk)),
                Text(detail,
                    style: const TextStyle(
                        fontSize: 12,
                        fontFeatures: reportFigures,
                        color: reportMuted)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(total,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  fontFeatures: reportFigures,
                  color: reportInk)),
        ]),
      );
}
