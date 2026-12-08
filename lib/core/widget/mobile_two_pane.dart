import 'package:flutter/material.dart';
import 'package:jan_ghani_final/core/color/app_color.dart';

/// Phone: dono panel zinda rehte hain, sirf dikhne wala badalta hai.
class MobileTwoPane extends StatefulWidget {
  final Color  accent;
  final String firstLabel;
  final String secondLabel;
  final Widget first;
  final Widget second;

  const MobileTwoPane({
    super.key,
    required this.accent,
    required this.firstLabel,
    required this.secondLabel,
    required this.first,
    required this.second,
  });

  @override
  State<MobileTwoPane> createState() => _MobileTwoPaneState();
}

class _MobileTwoPaneState extends State<MobileTwoPane> {
  int _tab = 0;

  Widget _tabButton(int index, IconData icon, String label) {
    final selected = _tab == index;
    final color = selected ? widget.accent : AppColor.textSecondary;
    return Expanded(
      child: InkWell(
        onTap: () {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => _tab = index);
        },
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                  width: 2.5,
                  color: selected ? widget.accent : Colors.transparent),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: color)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Material(
            color: Colors.white,
            child: Row(children: [
              _tabButton(0, Icons.inventory_2_outlined, widget.firstLabel),
              _tabButton(1, Icons.shopping_cart_outlined, widget.secondLabel),
            ]),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              sizing: StackFit.expand,
              children: [widget.first, widget.second],
            ),
          ),
        ],
      );
}
