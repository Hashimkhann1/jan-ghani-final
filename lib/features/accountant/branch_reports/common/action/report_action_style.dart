import 'package:flutter/material.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';

/// Filters / Export / Refresh ke liye ek hi look — har report mein same.
/// Wide (desktop) par labelled button, narrow par AppBar ka icon.
class ReportActionStyle {
  ReportActionStyle._();

  static const double breakpoint = 800;
  static const double radius     = 6;

  static bool isWide(BuildContext context) =>
      MediaQuery.of(context).size.width >= breakpoint;

  /// Wide layout mein buttons ke beech 10px (5 + 5).
  static const EdgeInsets wideGap = EdgeInsets.symmetric(horizontal: 5);

  static ButtonStyle outlined() => OutlinedButton.styleFrom(
        foregroundColor: BranchColor.navy,
        backgroundColor: Colors.white,
        side:            const BorderSide(color: BranchColor.line),
        minimumSize:     const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius)),
      );

  static ButtonStyle filled({bool enabled = true}) => ElevatedButton.styleFrom(
        backgroundColor:         BranchColor.navy,
        foregroundColor:         Colors.white,
        disabledBackgroundColor: Colors.grey.shade400,
        disabledForegroundColor: Colors.white,
        elevation:               0,
        minimumSize:             const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius)),
      );
}
