import 'package:flutter/material.dart';
import '../../../../../core/color/branch_color.dart';
import '../../graph_reports/presentation/widget/report_widgets.dart';

// Har branch report in hi hisson se banti hai: header, KPI cards, aur ek
// table card (tabs + search + navy header + rows).

/// Page header. `appBar:` mein bhi chalta hai aur Column ke andar bhi.
class ReportAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ReportAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.bottom,
    this.showBack = true,
  });

  final bool showBack;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(60 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final sub = subtitle ?? '';
    return SizedBox(
      height: preferredSize.height + MediaQuery.paddingOf(context).top,
      child: AppBar(
        toolbarHeight: 60,
        automaticallyImplyLeading: showBack,
        backgroundColor: Colors.white,
        foregroundColor: reportInk,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: showBack && Navigator.canPop(context) ? 0 : 16,
        shape: const Border(bottom: BorderSide(color: reportBorder)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: reportInk)),
            if (sub.isNotEmpty)
              Text(sub,
                  style: const TextStyle(fontSize: 12, color: reportMuted)),
          ],
        ),
        actions: [...actions, const SizedBox(width: 8)],
        bottom: bottom,
      ),
    );
  }
}

/// KPI cards barabar chaurai mein; tang screen par do do.
class ReportKpiBar extends StatelessWidget {
  const ReportKpiBar(this.cards,
      {super.key, this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 0)});
  final List<Widget> cards;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: LayoutBuilder(builder: (_, c) {
          const gap = 12.0;
          final cols = c.maxWidth >= 160.0 * cards.length ? cards.length : 2;
          // Thora sa kam, taake rounding se aakhri card neeche na gire.
          final width = (c.maxWidth - gap * (cols - 1)) / cols - 0.01;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final card in cards) SizedBox(width: width, child: card),
            ],
          );
        }),
      );
}

/// Border wala safed card — table aur us ka toolbar is ke andar.
class ReportPanelCard extends StatelessWidget {
  const ReportPanelCard(
      {super.key,
      required this.child,
      this.margin = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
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
        child: Material(type: MaterialType.transparency, child: child),
      );
}

/// Table ke upar: tabs left par, search waghera right par.
class ReportToolbar extends StatelessWidget {
  const ReportToolbar(
      {super.key, this.leading = const [], this.trailing = const []});
  final List<Widget> leading;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 8,
            children: [
              Wrap(children: leading),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: trailing,
              ),
            ],
          ),
        ),
      );
}

class ReportTab extends StatelessWidget {
  const ReportTab(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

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
                fontFeatures: reportFigures,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? reportInk : reportMuted,
              )),
        ),
      );
}

class ReportSearchField extends StatelessWidget {
  const ReportSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.submitOnly = false,
    this.hint = 'Search',
    this.width = 260,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  /// Server search: har harf par nahi, sirf Enter par.
  final bool submitOnly;
  final String hint;
  final double width;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide(color: c));
    return SizedBox(
      width: width,
      height: 36,
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (_, value, __) => TextField(
          controller: controller,
          onChanged: submitOnly ? null : onChanged,
          onSubmitted: submitOnly ? onChanged : null,
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 13),
          textAlignVertical: TextAlignVertical.center,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: reportMuted),
            prefixIcon: const Icon(Icons.search_rounded,
                size: 18, color: reportMuted),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
            contentPadding: EdgeInsets.zero,
            filled: true,
            fillColor: Colors.white,
            border: border(BranchColor.line),
            enabledBorder: border(BranchColor.line),
            focusedBorder: border(BranchColor.navy),
          ),
        ),
      ),
    );
  }
}

class ReportColumn<T> {
  const ReportColumn(this.label, this.cell,
      {this.flex = 3,
      this.right = false,
      this.header,
      this.mobileMain = false,
      this.mobileTag = false});

  /// Phone par: tile ke daayen bari raqam / us ke neeche chhota status.
  final bool mobileMain;
  final bool mobileTag;

  /// Header mein text ki jagah widget (jaise select-all checkbox).
  final Widget? header;

  /// Khali string = button wala column.
  final String label;
  final Widget Function(T item, int index) cell;
  final int flex;
  final bool right;
}

/// Poori chaurai wali table: navy header fix, rows scroll hoti hain.
/// [minWidth] se tang jagah par table side par scroll hoti hai.
class ReportDataTable<T> extends StatelessWidget {
  const ReportDataTable({
    super.key,
    required this.columns,
    required this.items,
    this.onTap,
    this.minWidth = 760,
    this.controller,
    this.footer,
    this.isSelected,
  });

  final bool Function(T item)? isSelected;

  final List<ReportColumn<T>> columns;
  final List<T> items;
  final void Function(T item)? onTap;
  final double minWidth;
  final ScrollController? controller;

  /// Rows ke aakhir mein (jaise "load more" loader).
  final Widget? footer;

  Widget _line(List<Widget> cells) => Row(children: [
        for (var i = 0; i < columns.length; i++)
          Expanded(
            flex: columns[i].flex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Align(
                alignment: columns[i].right
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: cells[i],
              ),
            ),
          ),
      ]);

  Widget _tiles() {
    final visible = [
      for (final c in columns)
        if (c.label != '#' && c.header == null) c,
    ];
    final check = columns.where((c) => c.header != null).firstOrNull;
    final title = visible.first;
    final second = visible.length > 1 ? visible[1] : null;
    final subtitle =
        second != null && !second.right && !second.mobileTag ? second : null;
    final tag = visible.where((c) => c.mobileTag).firstOrNull;
    final main = visible.where((c) => c.mobileMain).firstOrNull ??
        visible.where((c) => c.right && !c.mobileTag).lastOrNull;

    return ListView.separated(
      controller: controller,
      itemCount: items.length + (footer == null ? 0 : 1),
      separatorBuilder: (_, __) =>
          const Divider(height: 1, color: reportBorder),
      itemBuilder: (_, i) {
        if (i >= items.length) return footer!;
        final item = items[i];
        return ReportExpandTile(
          key: PageStorageKey<Object?>(item),
          leading: check?.cell(item, i),
          title: subtitle == null
              ? title.cell(item, i)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title.cell(item, i), subtitle.cell(item, i)],
                ),
          details: [
            for (final c in visible)
              if (c != title && c != subtitle && c != main && c != tag)
                (c.label, c.cell(item, i)),
          ],
          value: main?.cell(item, i),
          caption: tag != null
              ? tag.cell(item, i)
              : main == null
                  ? null
                  : Text(main.label,
                      style:
                          const TextStyle(fontSize: 11, color: reportMuted)),
          onView: onTap == null ? null : () => onTap!(item),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        if (isNarrowReport(context)) return _tiles();
        final width = c.maxWidth < minWidth ? minWidth : c.maxWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            height: c.maxHeight,
            child: Column(children: [
              Container(
                color: BranchColor.header,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                child: _line([
                  for (final col in columns)
                    col.header ??
                    Text(col.label,
                        textAlign:
                            col.right ? TextAlign.right : TextAlign.left,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: BranchColor.onHeader)),
                ]),
              ),
              Expanded(
                child: ListView.separated(
                  controller: controller,
                  itemCount: items.length + (footer == null ? 0 : 1),
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: reportBorder),
                  itemBuilder: (_, i) {
                    if (i >= items.length) return footer!;
                    final item = items[i];
                    final row = Container(
                      color: isSelected?.call(item) == true
                          ? BranchColor.navy.withValues(alpha: 0.05)
                          : null,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 10),
                      child: _line(
                          [for (final col in columns) col.cell(item, i)]),
                    );
                    return onTap == null
                        ? row
                        : InkWell(onTap: () => onTap!(item), child: row);
                  },
                ),
              ),
            ]),
          ),
        );
      });
}

// ── Cell text ───────────────────────────────────────────────

/// Table cell ka text: ek line, lamba ho to "..." aur hover par poora.
class ReportCell extends StatelessWidget {
  const ReportCell(this.text,
      {super.key, this.muted = false, this.strong = false, this.color});
  final String text;
  final bool muted;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final value = text.isEmpty ? '—' : text;
    final child = Text(value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: muted ? 12 : 13,
          fontFeatures: reportFigures,
          fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
          color: color ?? (muted ? reportMuted : reportInk),
        ));
    return value.length > 18 ? Tooltip(message: value, child: child) : child;
  }
}

/// Naam upar, chhoti detail (code, SKU) neeche.
class ReportTitleCell extends StatelessWidget {
  const ReportTitleCell(this.title, this.detail, {super.key});
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ReportCell(title),
          if (detail.isNotEmpty) ReportCell(detail, muted: true),
        ],
      );
}
