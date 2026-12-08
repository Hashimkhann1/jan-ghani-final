// Phone par cart ki ek line: upar naam, neeche label wale fields.
import 'package:flutter/material.dart';

import '../../../../../core/color/app_color.dart';
import '../../../../../core/widget/responsive.dart';

class MobileCartCard extends StatelessWidget {
  final String name;
  final String sku;
  final List<(String, Widget)> fields;
  final VoidCallback onDelete;
  final Color borderColor;

  const MobileCartCard({
    super.key,
    required this.name,
    required this.sku,
    required this.fields,
    required this.onDelete,
    this.borderColor = AppColor.grey200,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        decoration: BoxDecoration(
          color: AppColor.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColor.textPrimary)),
                    Text(sku,
                        style: const TextStyle(
                            fontSize: 10, color: AppColor.textHint)),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Remove',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline,
                    size: 20, color: AppColor.error),
              ),
            ]),
            const SizedBox(height: 6),
            ResponsiveRow(
              spacing: 4,
              mobileColumns: 3,
              children: [
                for (final f in fields)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 2),
                        child: Text(f.$1,
                            style: const TextStyle(
                                fontSize: 10,
                                color: AppColor.textSecondary)),
                      ),
                      f.$2,
                    ],
                  ),
              ],
            ),
          ],
        ),
      );
}
