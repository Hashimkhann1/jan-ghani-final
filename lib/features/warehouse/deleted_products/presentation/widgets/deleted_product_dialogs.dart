// Updated on 2026-12-27
// =============================================================
// deleted_product_dialogs.dart (S37)
//   • DeletedProductDetailDialog — poori detail (sirf dekhna)
//   • RestoreProductDialog       — barcode takraav check + confirm + recover
// =============================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/color/warehouse_color.dart';
import 'package:jan_ghani_final/core/extension/app_extention.dart';
import 'package:jan_ghani_final/features/warehouse/branch_returns/presentation/widgets/branch_return_parts.dart'
    show fmtReturnDate, fmtReturnQty;
import 'package:jan_ghani_final/features/warehouse/warehouse_stock_inventory/presentation/widget/product_audit_dialog.dart';

import '../../domain/deleted_product_model.dart';
import '../provider/deleted_products_provider.dart';

// Theme ke buttons ki minimumSize width infinity hai → Row mein crash (S25)
// textStyle theme wale ko poora badal deta hai → font family yahan bhi
const kDeletedBtnText = TextStyle(
    fontSize: 13, fontWeight: FontWeight.w600, fontFamily: 'Poppins');

ButtonStyle deletedPrimaryStyle() => ElevatedButton.styleFrom(
      backgroundColor: WarehouseAppColor.success,
      foregroundColor: WarehouseAppColor.white,
      elevation:   0,
      minimumSize: Size.zero,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      textStyle: kDeletedBtnText,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );

ButtonStyle deletedOutlineStyle() => OutlinedButton.styleFrom(
      foregroundColor: WarehouseAppColor.textPrimary,
      side: const BorderSide(color: WarehouseAppColor.grey300),
      minimumSize: Size.zero,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      textStyle: kDeletedBtnText,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );

// ─────────────────────────────────────────────────────────────
// DETAIL
// ─────────────────────────────────────────────────────────────
class DeletedProductDetailDialog extends StatelessWidget {
  final DeletedProduct item;
  final bool           canRestore;

  const DeletedProductDetailDialog({
    super.key,
    required this.item,
    required this.canRestore,
  });

  /// true = user ne "Recover" dabaya
  static Future<bool> show(BuildContext context, DeletedProduct item,
          {required bool canRestore}) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) =>
            DeletedProductDetailDialog(item: item, canRestore: canRestore),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final p = item.product;
    String rs(double v) => 'Rs ${v.pkrFormat}';
    String orDash(String? v) => (v == null || v.trim().isEmpty) ? '—' : v;

    final fields = <(String, String)>[
      ('SKU',             orDash(p.sku)),
      ('Barcode',         p.barcodes.isEmpty ? '—' : p.barcodes.join(', ')),
      ('Category',        orDash(p.categoryName)),
      ('Company',         orDash(p.companyName)),
      ('Purchase price',  rs(p.purchasePrice)),
      ('Sale price',      rs(p.sellingPrice)),
      ('Wholesale price', p.wholesalePrice == null ? '—' : rs(p.wholesalePrice!)),
      ('Tax',             '${fmtReturnQty(p.taxRate)}%'),
      ('Stock',           '${fmtReturnQty(p.quantity)} ${p.unitOfMeasure}'),
      ('Reserved',        fmtReturnQty(p.reservedQty)),
      ('Min / Max stock', '${p.minStockLevel} / ${p.maxStockLevel ?? '—'}'),
      ('Reorder point',   '${p.reorderPoint}'),
      ('Status',          p.isActive ? 'Active' : 'Inactive'),
      ('Track stock',     p.isTrackStock ? 'Haan' : 'Nahi'),
      ('Banaya gaya',     fmtReturnDate(p.createdAt)),
      ('Delete hua',      fmtReturnDate(item.deletedAt)),
      ('Kis ne delete kiya', orDash(item.deletedBy)),
      ('Description',     orDash(p.description)),
    ];

    return Dialog(
      backgroundColor: WarehouseAppColor.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 10, 14),
              child: Row(
                children: [
                  const _DialogIcon(Icons.auto_delete_outlined, WarehouseAppColor.error),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name,
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700,
                                color: WarehouseAppColor.textPrimary)),
                        const Text('Deleted product',
                            style: TextStyle(
                                fontSize: 12.5,
                                color: WarehouseAppColor.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Band karein',
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: WarehouseAppColor.grey200),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: LayoutBuilder(builder: (context, c) {
                  final two = c.maxWidth >= 460;
                  final w   = two ? (c.maxWidth - 16) / 2 : c.maxWidth;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 14,
                    children: [
                      for (final (label, value) in fields)
                        SizedBox(
                          width: label == 'Description' ? c.maxWidth : w,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(label,
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      color: WarehouseAppColor.textSecondary)),
                              const SizedBox(height: 2),
                              SelectableText(value,
                                  style: const TextStyle(
                                      fontSize: 14, fontWeight: FontWeight.w600,
                                      color: WarehouseAppColor.textPrimary)),
                            ],
                          ),
                        ),
                    ],
                  );
                }),
              ),
            ),
            const Divider(height: 1, color: WarehouseAppColor.grey200),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => ProductAuditDialog.show(context, p),
                    style: deletedOutlineStyle(),
                    icon: const Icon(Icons.history_rounded, size: 17),
                    label: const Text('History'),
                  ),
                  if (canRestore)
                    ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context, true),
                      style: deletedPrimaryStyle(),
                      icon: const Icon(Icons.restore_rounded, size: 17),
                      label: const Text('Recover karein'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// RECOVER — confirm
// ─────────────────────────────────────────────────────────────
class RestoreProductDialog extends ConsumerStatefulWidget {
  final DeletedProduct item;
  const RestoreProductDialog({super.key, required this.item});

  /// true = product recover ho gaya
  static Future<bool> show(BuildContext context, DeletedProduct item) async =>
      await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => RestoreProductDialog(item: item),
      ) ??
      false;

  @override
  ConsumerState<RestoreProductDialog> createState() =>
      _RestoreProductDialogState();
}

class _RestoreProductDialogState extends ConsumerState<RestoreProductDialog> {
  List<BarcodeConflict>? _conflicts;   // null = abhi check ho raha hai
  bool    _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final c = await ref
          .read(deletedProductsProvider.notifier)
          .conflicts(widget.item.id);
      if (mounted) setState(() => _conflicts = c);
    } catch (e) {
      if (mounted) setState(() => _error = 'Barcode check nahi ho saka: $e');
    }
  }

  Future<void> _restore() async {
    setState(() { _saving = true; _error = null; });
    final err = await ref.read(deletedProductsProvider.notifier).restore(
        widget.item, _conflicts!.map((c) => c.barcode).toSet());
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() { _saving = false; _error = err; _conflicts = null; });
    _check();   // is dauran barcode kisi aur par lag gaya ho to taaza list
  }

  @override
  Widget build(BuildContext context) {
    final p         = widget.item.product;
    final conflicts = _conflicts;
    final hasClash  = conflicts != null && conflicts.isNotEmpty;

    return PopScope(
      canPop: !_saving,
      child: Dialog(
        backgroundColor: WarehouseAppColor.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  const _DialogIcon(Icons.restore_rounded, WarehouseAppColor.success),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('"${p.name}" recover karein?',
                        maxLines: 3, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700,
                            color: WarehouseAppColor.textPrimary)),
                  ),
                ]),
                const SizedBox(height: 14),
                Text(
                  'Product Stock mein wapas aa jayega: stock '
                  '${fmtReturnQty(p.quantity)} ${p.unitOfMeasure}, sale price '
                  'Rs ${p.sellingPrice.pkrFormat}.'
                  '${p.isActive ? '' : ' Yeh product delete se pehle Inactive tha, Inactive hi aayega.'}',
                  style: const TextStyle(
                      fontSize: 13.5, height: 1.5,
                      color: WarehouseAppColor.textSecondary),
                ),
                if (conflicts == null && _error == null) ...[
                  const SizedBox(height: 14),
                  const Row(children: [
                    SizedBox(width: 15, height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 10),
                    Text('Barcode check ho raha hai...',
                        style: TextStyle(
                            fontSize: 12.5,
                            color: WarehouseAppColor.textSecondary)),
                  ]),
                ],
                if (hasClash) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color:        WarehouseAppColor.warningLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                            'Yeh barcode ab kisi aur ke paas hain. Recover par '
                            'is product se hat jayenge:',
                            style: TextStyle(
                                fontSize: 12.5, height: 1.4,
                                fontWeight: FontWeight.w600,
                                color: WarehouseAppColor.warningDark)),
                        const SizedBox(height: 6),
                        for (final c in conflicts)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text('${c.barcode} (${c.usedBy})',
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    color: WarehouseAppColor.textPrimary)),
                          ),
                      ],
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(_error!,
                      style: const TextStyle(
                          fontSize: 13, color: WarehouseAppColor.error)),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed:
                          _saving ? null : () => Navigator.pop(context, false),
                      style: deletedOutlineStyle(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed:
                          (_saving || conflicts == null) ? null : _restore,
                      style: deletedPrimaryStyle(),
                      icon: _saving
                          ? const SizedBox(
                              width: 15, height: 15,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: WarehouseAppColor.white))
                          : const Icon(Icons.restore_rounded, size: 17),
                      label: const Text('Recover karein'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogIcon extends StatelessWidget {
  final IconData icon;
  final Color    color;
  const _DialogIcon(this.icon, this.color);

  @override
  Widget build(BuildContext context) => Container(
        width: 40, height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color:        color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: color),
      );
}
