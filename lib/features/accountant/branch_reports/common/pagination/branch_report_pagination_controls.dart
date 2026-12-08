import 'package:flutter/material.dart';
import '../action/report_action_style.dart';

/// Reusable Previous / Next page control bar for branch report list screens.
class BranchReportPaginationControls extends StatelessWidget {
  final int page; // 0-based
  final bool hasNextPage;
  final bool isLoading;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// Optional exact total (from `count: CountOption.exact`). When provided,
  /// the center label becomes "Page N of M · X records" instead of just
  /// "Page N" — screens that don't pass these keep the old label.
  final int? totalCount;
  final int? totalPages;

  const BranchReportPaginationControls({
    super.key,
    required this.page,
    required this.hasNextPage,
    required this.onPrevious,
    required this.onNext,
    this.isLoading = false,
    this.totalCount,
    this.totalPages,
  });

  @override
  Widget build(BuildContext context) {
    Widget button(String label, bool enabled, VoidCallback? onTap) => Padding(
          padding: const EdgeInsets.only(left: 8),
          child: OutlinedButton(
            onPressed: enabled && !isLoading ? onTap : null,
            // App theme ka minimumSize infinite width hai — Row mein crash.
            style: ReportActionStyle.outlined(),
            child: Text(label),
          ),
        );

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE4E7EC))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              totalPages != null
                  ? 'Page ${page + 1} of $totalPages'
                      '${totalCount != null ? ' · $totalCount records' : ''}'
                  : 'Page ${page + 1}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0xFF667085)),
            ),
          ),
          if (isLoading)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          button('Previous', page > 0, onPrevious),
          button('Next', hasNextPage, onNext),
        ],
      ),
    );
  }
}
