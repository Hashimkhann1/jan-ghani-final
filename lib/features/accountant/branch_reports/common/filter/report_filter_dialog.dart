import 'package:flutter/material.dart';
import '../../../../../core/color/app_color.dart';
import '../../../../../core/widget/app_icon.dart';
import '../action/report_action_style.dart';
import 'package:intl/intl.dart';
import '../../../../../core/color/branch_color.dart';

/// Har report ka "Filter" button (Safi Shoes jaisa) — saare filters isi ke
/// dialog mein. [range] diya ho to button ke saath chuni hui dates dikhti hain.
class ReportFilterButton extends StatelessWidget {
  final VoidCallback onPressed;
  final int activeCount;
  final (DateTime, DateTime)? range;

  /// null = screen width se tay hota hai; true = hamesha labelled button.
  final bool? labeled;

  const ReportFilterButton({
    super.key,
    required this.onPressed,
    this.activeCount = 0,
    this.range,
    this.labeled,
  });

  String _rangeText((DateTime, DateTime) r) {
    final fmt = DateFormat('d MMM yyyy');
    final from = fmt.format(r.$1), to = fmt.format(r.$2);
    return from == to ? from : '$from – $to';
  }

  @override
  Widget build(BuildContext context) {
    if (labeled ?? ReportActionStyle.isWide(context)) {
      return Padding(
        padding: ReportActionStyle.wideGap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Tang header mein range chhupa do, button rahe.
            if (range != null && MediaQuery.of(context).size.width >= 1200) ...[
              Text(_rangeText(range!),
                  style:
                      const TextStyle(fontSize: 13, color: Color(0xFF8A8FA3))),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: OutlinedButton.icon(
                onPressed: onPressed,
                icon: const AppIcon('ic_filter',
                    size: 18, color: BranchColor.navy),
                label:
                    Text(activeCount > 0 ? 'Filter ($activeCount)' : 'Filter'),
                style: ReportActionStyle.outlined(),
              ),
            ),
          ],
        ),
      );
    }
    return IconButton(
      onPressed: onPressed,
      tooltip: 'Filter',
      icon: Badge(
        isLabelVisible: activeCount > 0,
        label: Text('$activeCount'),
        child:
            const AppIcon('ic_filter', size: 22, color: AppColor.textSecondary),
      ),
    );
  }
}

/// Shows every filter of a report inside one alert dialog.
///
/// [content] should be a widget that rebuilds itself when the report state
/// changes (e.g. a `Consumer`), so date/dropdown changes show up live while
/// the dialog is open. By default filters apply immediately and "Apply" just
/// closes it; pass [onApply] to defer: the screen edits a draft and loads data
/// once, when "Apply" is pressed (closing with X discards the draft).
Future<void> showReportFilterDialog({
  required BuildContext context,
  required Widget content,
  VoidCallback? onReset,
  VoidCallback? onApply,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Theme(
      data: BranchColor.theme(Theme.of(ctx)),
      child: AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: const Text('Filter'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Padding(
              // Pehle field ka floating label na kate.
              padding: const EdgeInsets.only(top: 6),
              child: content,
            ),
          ),
        ),
        actions: [
          if (onReset != null)
            TextButton(onPressed: onReset, child: const Text('Clear all')),
          // Jahan filter foran lagte hain wahan Cancel ka koi matlab nahi.
          if (onApply != null)
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 40)),
            onPressed: () {
              Navigator.pop(ctx);
              onApply?.call();
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    ),
  );
}
