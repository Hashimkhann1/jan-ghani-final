import 'package:flutter/material.dart';
import '../../../graph_reports/presentation/widget/report_widgets.dart';
import '../../../../../../core/color/branch_color.dart';

/// Report ka KPI card: label upar, bada number neeche. Rang sirf tab jab
/// matlab rakhta ho (munafa hara, nuqsan laal), warna number kaala.
class DashboardStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final Color color;
  final Color? valueColor;

  /// Chhota padding/fonts — mobile grids aur tang rows ke liye.
  final bool compact;
  final bool selected;
  final VoidCallback? onTap;

  // Purane call sites ke liye; card ab icon nahi dikhata.
  final IconData? icon;
  final String? iconAsset;
  final Color? bgColor;
  final bool showIcon;

  const DashboardStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.color,
    this.icon,
    this.bgColor,
    this.subtitle,
    this.iconAsset,
    this.valueColor,
    this.compact = false,
    this.showIcon = true,
    this.selected = false,
    this.onTap,
  });

  static Color _tone(Color c) {
    final hsl = HSLColor.fromColor(c);
    if (hsl.saturation < 0.3) return reportInk;
    if (hsl.hue < 15 || hsl.hue > 340) return kpiRed;
    if (hsl.hue > 85 && hsl.hue < 170) return kpiGreen;
    return reportInk;
  }

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 16, vertical: compact ? 10 : 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(reportRadius),
        // Border ki motai fix, taake select karne par card hile nahi.
        border: Border.all(
            color: selected ? BranchColor.navy : reportBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: reportMuted)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: TextStyle(
                    fontSize: compact ? 17 : 20,
                    fontWeight: FontWeight.w600,
                    fontFeatures: reportFigures,
                    color: _tone(valueColor ?? color))),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: reportMuted)),
          ],
        ],
      ),
    );
    return onTap == null ? card : GestureDetector(onTap: onTap, child: card);
  }
}
