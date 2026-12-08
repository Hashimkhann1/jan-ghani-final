import 'package:flutter/material.dart';
import '../../../../../../core/widget/app_icon.dart';

/// Branch dashboard ke SummaryCard jaisa card — white, shadow, rangeen
/// icon badge — plus ek optional [subtitle] line (e.g. Sale − Return).
class DashboardStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final IconData? icon;
  final String? iconAsset;
  final Color color;
  final Color? bgColor;
  final Color? valueColor;

  /// Chhota padding/fonts — mobile grids aur tang rows ke liye.
  final bool compact;
  final bool selected;

  /// Bohot tang jagah (4 cards phone par) mein icon chhupane ke liye.
  final bool showIcon;
  final VoidCallback? onTap;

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

  /// Safi Shoes ke ReportSummaryCard jaisa: icon box, label, rangeen value.
  @override
  Widget build(BuildContext context) {
    final iconSize = compact ? 16.0 : 20.0;
    final card = Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: selected ? color : const Color(0xFFE7E9F0),
            width: selected ? 1.5 : 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showIcon) ...[
            Container(
              padding: EdgeInsets.all(compact ? 8 : 10),
              decoration: BoxDecoration(
                color: bgColor ?? color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: iconAsset != null
                  ? AppIcon(iconAsset!, color: color, size: iconSize)
                  : Icon(icon ?? Icons.analytics_outlined,
                      color: color, size: iconSize),
            ),
            SizedBox(width: compact ? 8 : 12),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8A8FA3),
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value,
                      style: TextStyle(
                          fontSize: compact ? 15 : 17,
                          fontWeight: FontWeight.w700,
                          color: valueColor ?? color)),
                ),
                if (subtitle != null)
                  Text(subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 10.5, color: Color(0xFF9CA3AF))),
              ],
            ),
          ),
        ],
      ),
    );
    return onTap == null ? card : GestureDetector(onTap: onTap, child: card);
  }
}
