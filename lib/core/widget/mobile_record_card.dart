// Phone par table ke bajaye cards (Branch Stock jaisa design).
import 'package:flutter/material.dart';
import 'package:jan_ghani_final/core/color/app_color.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';
import 'package:jan_ghani_final/core/widget/responsive.dart';

/// Card ki ek value: upar chhota label, neeche value.
class RecordField {
  final String label;
  final Widget value;

  /// Lambi likhai (address, note) poori line leti hai.
  final bool fullWidth;

  const RecordField(this.label, this.value, {this.fullWidth = false});
}

class MobileRecordCard extends StatelessWidget {
  final Widget title;
  final List<RecordField> fields;

  /// Title ke saath daayein (1-2 chhote buttons ya badge).
  final Widget? trailing;

  /// Neeche daayein (zyada buttons).
  final Widget? actions;

  final VoidCallback? onTap;
  final bool selected;
  final int columns;

  const MobileRecordCard({
    super.key,
    required this.title,
    required this.fields,
    this.trailing,
    this.actions,
    this.onTap,
    this.selected = false,
    this.columns = 3,
  });

  static const _valueStyle = TextStyle(
      fontSize: 13, fontWeight: FontWeight.w600, color: AppColor.textPrimary);

  /// Chauri value (badge, badi raqam) card se bahar jane ke bajaye sikurti hai.
  static Widget _fit(Widget child) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: child,
      );

  Widget _field(RecordField f) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(f.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 10, color: AppColor.textSecondary)),
          DefaultTextStyle.merge(
            style: _valueStyle,
            child: f.fullWidth ? f.value : _fit(f.value),
          ),
        ],
      );

  /// Chhoti values [columns] wali lines mein, lambi values apni line mein.
  List<Widget> _rows() {
    final rows = <Widget>[];
    var line = <RecordField>[];
    void flush() {
      if (line.isEmpty) return;
      final items = line;
      line = [];
      rows.add(Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < columns; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: i < items.length ? _field(items[i]) : const SizedBox(),
            ),
          ],
        ],
      ));
    }

    // Lambi values aakhir mein, taake chhoti values ki lines poori bharein.
    final ordered = [
      ...fields.where((f) => !f.fullWidth),
      ...fields.where((f) => f.fullWidth),
    ];
    for (final f in ordered) {
      if (f.fullWidth) {
        flush();
        rows.add(SizedBox(width: double.infinity, child: _field(f)));
      } else {
        line.add(f);
        if (line.length == columns) flush();
      }
    }
    flush();
    return rows;
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: selected
              ? Color.alphaBlend(
                  BranchColor.navy.withValues(alpha: 0.08), Colors.white)
              : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
                color: selected ? BranchColor.navy : BranchColor.line),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [
                    Expanded(
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColor.textPrimary),
                        child: _fit(title),
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      trailing!,
                    ],
                  ]),
                  for (final r in _rows()) ...[const SizedBox(height: 5), r],
                  if (actions != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                          fit: BoxFit.scaleDown, child: actions!),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
}

/// Desktop: scroll hone wali `DataTable`. Phone: har row ek card —
/// pehla column title, `Actions` column ke buttons card par.
class AdaptiveDataTable extends StatelessWidget {
  /// Desktop par table ki kam se kam chaudai.
  final double minWidth;
  final DataTable Function(BuildContext context, double tableWidth) builder;

  /// Header ke sort teer ka rang.
  final Color? headerIconColor;

  const AdaptiveDataTable({
    super.key,
    required this.minWidth,
    required this.builder,
    this.headerIconColor,
  });

  @override
  Widget build(BuildContext context) {
    if (context.isMobileWidth) {
      final table = builder(context, MediaQuery.sizeOf(context).width);
      return ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: table.rows.length,
        itemBuilder: (_, i) => _card(table.columns, table.rows[i]),
      );
    }

    return LayoutBuilder(builder: (context, constraints) {
      final tableWidth =
          constraints.maxWidth > minWidth ? constraints.maxWidth : minWidth;
      Widget table = builder(context, tableWidth);
      if (headerIconColor != null) {
        table = IconTheme.merge(
            data: IconThemeData(color: headerIconColor), child: table);
      }
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: tableWidth),
          child: SingleChildScrollView(child: table),
        ),
      );
    });
  }

  Widget _card(List<DataColumn> columns, DataRow row) {
    String labelOf(int i) {
      final l = columns[i].label;
      return l is Text ? (l.data ?? '') : '';
    }

    // '#' (serial) card par nahi chahiye.
    final indexes = [
      for (var i = 0; i < columns.length; i++)
        if (labelOf(i) != '#') i
    ];
    final titleIndex = indexes.first;

    Widget? actions;
    final fields = <RecordField>[];
    for (final i in indexes.skip(1)) {
      final child = row.cells[i].child;
      if (labelOf(i) == 'Actions') {
        actions = child;
      } else if (child is SizedBox && (child.width ?? 0) >= 150) {
        // Table ki chauri text cell → card par poori line.
        fields.add(
            RecordField(labelOf(i), child.child ?? child, fullWidth: true));
      } else {
        fields.add(RecordField(labelOf(i), child));
      }
    }

    // 1-2 buttons title ke saath, zyada hon to neeche.
    final a = actions;
    final inline =
        a is Row && a.children.where((w) => w is! SizedBox).length <= 2;

    return MobileRecordCard(
      title: row.cells[titleIndex].child,
      fields: fields,
      trailing: inline ? actions : null,
      actions: inline ? null : actions,
      selected: row.color != null,
      onTap: row.onSelectChanged == null
          ? null
          : () => row.onSelectChanged!(true),
    );
  }
}
