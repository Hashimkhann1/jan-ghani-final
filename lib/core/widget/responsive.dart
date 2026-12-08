// Branch screens ko phone par theek dikhane ke mushtarka hisse.
// Desktop (chaudi screen) par yeh sab widgets purana layout hi rakhte hain.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Is se kam chaudai = phone layout.
const double kMobileBreakpoint = 700;

/// Android / iOS app (website nahi).
bool get isMobilePlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

extension ResponsiveContext on BuildContext {
  bool get isMobileWidth =>
      MediaQuery.sizeOf(this).width < kMobileBreakpoint;
}

/// Barabar chaudai wale cards ki line. Desktop par ek hi `Row`; phone par
/// har line mein [mobileColumns] cards. Children khud `Expanded` NA hon —
/// agar widget `Expanded` return karta hai (jaise `BranchStatCard`) to
/// [childrenAreExpanded] true dein.
class ResponsiveRow extends StatelessWidget {
  final List<Widget> children;
  final double spacing;
  final int mobileColumns;
  final bool childrenAreExpanded;
  final CrossAxisAlignment crossAxisAlignment;

  const ResponsiveRow({
    super.key,
    required this.children,
    this.spacing = 12,
    this.mobileColumns = 2,
    this.childrenAreExpanded = false,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  Widget _cell(Widget w) => childrenAreExpanded ? w : Expanded(child: w);

  Widget _row(List<Widget> items, int columns, double spacing) => Row(
        crossAxisAlignment: crossAxisAlignment,
        children: [
          for (var i = 0; i < columns; i++) ...[
            if (i > 0) SizedBox(width: spacing),
            i < items.length ? _cell(items[i]) : const Spacer(),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    if (!context.isMobileWidth) {
      return _row(children, children.length, this.spacing);
    }
    final columns = math.max(1, mobileColumns);
    // Stat cards ke darmiyan phone par kam jagah.
    final spacing = math.min(this.spacing, 8.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i += columns) ...[
          if (i > 0) SizedBox(height: spacing),
          _row(
            children.sublist(i, math.min(i + columns, children.length)),
            // Aakhri akela card poori line leta hai.
            math.min(columns, children.length - i),
            spacing,
          ),
        ],
      ],
    );
  }
}

/// Page ka `Column` jis mein ek `Expanded` (list) hota hai.
///
/// Desktop par bilkul aam `Column`. Phone par `Expanded` se upar wala hissa
/// (stat cards, search, filters) scroll karne par upar chala jata hai, taake
/// list ko poori screen mile.
class CollapsingColumn extends StatelessWidget {
  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;

  const CollapsingColumn({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final index = children.indexWhere((w) => w is Expanded);
    if (!context.isMobileWidth || index <= 0) {
      return Column(
          crossAxisAlignment: crossAxisAlignment, children: children);
    }
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Expanded(
          child: NestedScrollView(
            headerSliverBuilder: (_, __) => [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: crossAxisAlignment,
                  mainAxisSize: MainAxisSize.min,
                  children: children.sublist(0, index),
                ),
              ),
            ],
            body: (children[index] as Expanded).child,
          ),
        ),
        ...children.sublist(index + 1),
      ],
    );
  }
}
