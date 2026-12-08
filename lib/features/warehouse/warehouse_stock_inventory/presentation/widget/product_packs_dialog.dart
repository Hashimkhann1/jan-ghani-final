// Updated on 2026-11-29 12:01 PM
// =============================================================
// product_packs_dialog.dart — S33 "Pack sizes / Barcode"
// Stock ⋮ menu → is product ke pack sizes (500 g / 1 KG / 2 KG …):
//   • Naya pack: qty (product ki unit mein) → label khud bane → Add →
//     barcode khud bane ("20…" EAN-13)
//   • Har pack: label print (N copies — sab packets par WAHI barcode),
//     label / qeemat badlo, band / chalu
//   • Barcode + qty kabhi edit nahi (chhape label market mein hain)
//   • `stock.packs` na ho → sirf dekhna + print
// =============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/color/warehouse_color.dart';
import 'package:jan_ghani_final/features/warehouse/auth/presentation/provider/auth_provider.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_permissions/presentation/provider/warehouse_permissions_provider.dart';

import '../../data/datasource/product_pack_datasource.dart';
import '../../data/model/product_model.dart';
import '../../data/model/product_pack_size_model.dart';
import 'pack_label_printer.dart';

class ProductPacksDialog extends ConsumerStatefulWidget {
  final ProductModel product;
  const ProductPacksDialog({super.key, required this.product});

  static Future<void> show(BuildContext context, ProductModel product) =>
      showDialog(
        context: context,
        builder: (_) => ProductPacksDialog(product: product),
      );

  @override
  ConsumerState<ProductPacksDialog> createState() => _ProductPacksDialogState();
}

class _ProductPacksDialogState extends ConsumerState<ProductPacksDialog> {
  final _ds        = ProductPackDatasource.instance;
  final _qtyCtrl   = TextEditingController();
  final _labelCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();

  List<ProductPackSize> _packs = const [];
  bool    _loading = true;
  bool    _adding  = false;
  bool    _labelTouched = false;   // user ne label khud likha → auto band
  String? _error;
  final Set<String> _busy = {};

  ProductModel get p => widget.product;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _labelCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _ds.getForProduct(p.id);
      if (mounted) setState(() { _packs = list; _loading = false; _error = null; });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = 'Load nahi hua: $e'; });
    }
  }

  String _clean(Object e) => e.toString().replaceFirst('Exception: ', '');

  void _snack(String msg, {bool error = false}) {
    final width = MediaQuery.of(context).size.width;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.only(
            left: width > 460 ? width - 440 : 16, right: 20, bottom: 20),
        backgroundColor: error ? WarehouseAppColor.error : WarehouseAppColor.success,
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
      ));
  }

  void _onQtyChanged(String v) {
    if (_labelTouched) return;
    final q = double.tryParse(v);
    _labelCtrl.text =
        (q == null || q <= 0) ? '' : PackSizeHelper.autoLabel(q, p.unitOfMeasure);
    setState(() {});
  }

  Future<void> _add() async {
    final qty = double.tryParse(_qtyCtrl.text.trim());
    if (qty == null || qty <= 0) {
      setState(() => _error = 'Qty likhein (misaal: 0.5, 1, 2)');
      return;
    }
    final label = _labelCtrl.text.trim().isEmpty
        ? PackSizeHelper.autoLabel(qty, p.unitOfMeasure)
        : _labelCtrl.text.trim();
    final price = _priceCtrl.text.trim().isEmpty
        ? null : double.tryParse(_priceCtrl.text.trim());
    final me = ref.read(authProvider).user;
    setState(() { _adding = true; _error = null; });
    try {
      final pack = await _ds.add(
        productId: p.id, packLabel: label, packQty: qty,
        salePrice: price, userId: me?.id, userName: me?.fullName,
      );
      _qtyCtrl.clear(); _labelCtrl.clear(); _priceCtrl.clear();
      _labelTouched = false;
      await _load();
      if (mounted) _snack('${pack.packLabel} ka barcode ban gaya: ${pack.barcode}');
    } catch (e) {
      if (mounted) setState(() => _error = _clean(e));
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _toggle(ProductPackSize pk) async {
    setState(() => _busy.add(pk.id));
    try {
      await _ds.setActive(pk.id, !pk.isActive);
      await _load();
    } catch (e) {
      if (mounted) _snack(_clean(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(pk.id));
    }
  }

  Future<void> _edit(ProductPackSize pk) async {
    final res = await showDialog<(String, double?)>(
      context: context,
      builder: (_) => _EditPackDialog(pack: pk, product: p),
    );
    if (res == null) return;
    setState(() => _busy.add(pk.id));
    try {
      await _ds.update(pk.id, packLabel: res.$1, salePrice: res.$2);
      await _load();
      if (mounted) _snack('${res.$1} update ho gaya');
    } catch (e) {
      if (mounted) _snack(_clean(e), error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(pk.id));
    }
  }

  Future<void> _print(ProductPackSize pk) async {
    final copies = await showDialog<int>(
      context: context,
      builder: (_) => _CopiesDialog(pack: pk),
    );
    if (copies == null) return;
    setState(() => _busy.add(pk.id));
    final err = await PackLabelPrinter.printLabels(
        product: p, pack: pk, copies: copies);
    if (!mounted) return;
    setState(() => _busy.remove(pk.id));
    err == null
        ? _snack('✅ $copies label print — ${pk.packLabel}')
        : _snack(err, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final canManage = ref.watch(warehouseAccessProvider).can('stock.packs');
    final unit = p.unitOfMeasure;
    final active = _packs.where((x) => x.isActive).length;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header ─────────────────────────────────────
            Container(
              padding: const EdgeInsets.fromLTRB(22, 18, 12, 14),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: WarehouseAppColor.grey200)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      color: WarehouseAppColor.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(Icons.qr_code_2_rounded,
                        size: 22, color: WarehouseAppColor.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pack sizes / Barcode — ${p.name}',
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(
                          'Unit: $unit · Rs ${p.sellingPrice.toStringAsFixed(0)} / $unit'
                          ' · $active active pack',
                          style: const TextStyle(
                              fontSize: 12, color: WarehouseAppColor.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),

            // ── Info ───────────────────────────────────────
            Container(
              margin: const EdgeInsets.fromLTRB(22, 14, 22, 0),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: WarehouseAppColor.infoLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Har pack size ka EK barcode — us size ke SAB packets par wahi '
                'lagta hai. Store par scan karte hi ${p.name} utni qty ($unit) '
                'cart mein aa jayegi. Stock $unit mein hi rehta hai.',
                style: const TextStyle(fontSize: 12, height: 1.4,
                    color: WarehouseAppColor.textPrimary),
              ),
            ),

            // ── Add form ───────────────────────────────────
            if (canManage)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 120,
                      child: _field(
                        controller: _qtyCtrl,
                        label: 'Qty ($unit) *',
                        hint: unit == 'kg' ? '0.5 / 1 / 2' : '1',
                        decimal: true,
                        onChanged: _onQtyChanged,
                        onSubmitted: (_) => _add(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _field(
                        controller: _labelCtrl,
                        label: 'Label (packet par)',
                        hint: '1 KG',
                        onChanged: (_) => _labelTouched = true,
                        onSubmitted: (_) => _add(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 130,
                      child: _field(
                        controller: _priceCtrl,
                        label: 'Qeemat (optional)',
                        hint: _autoPriceHint(),
                        decimal: true,
                        onSubmitted: (_) => _add(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(top: 22),
                      child: ElevatedButton.icon(
                        onPressed: _adding ? null : _add,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: WarehouseAppColor.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: _adding
                            ? const SizedBox(
                                width: 14, height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ),

            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
                child: Text(_error!,
                    style: const TextStyle(
                        fontSize: 12.5, color: WarehouseAppColor.error)),
              ),

            // ── List ───────────────────────────────────────
            Flexible(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _packs.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            canManage
                                ? 'Abhi koi pack size nahi — upar qty likh kar Add karein'
                                : 'Is product ka koi pack size nahi',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 13, color: WarehouseAppColor.textSecondary),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
                          itemCount: _packs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) => _PackRow(
                            pack:      _packs[i],
                            product:   p,
                            busy:      _busy.contains(_packs[i].id),
                            canManage: canManage,
                            onPrint:   () => _print(_packs[i]),
                            onEdit:    () => _edit(_packs[i]),
                            onToggle:  () => _toggle(_packs[i]),
                            onCopy: () {
                              Clipboard.setData(
                                  ClipboardData(text: _packs[i].barcode));
                              _snack('Barcode copy: ${_packs[i].barcode}');
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  String _autoPriceHint() {
    final q = double.tryParse(_qtyCtrl.text.trim());
    if (q == null || q <= 0) return 'Auto';
    return 'Auto: ${(p.sellingPrice * q).roundToDouble().toStringAsFixed(0)}';
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    bool decimal = false,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          keyboardType: decimal
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          inputFormatters: decimal
              ? [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}'))]
              : null,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
                fontSize: 13, color: WarehouseAppColor.textHint),
            isDense: true,
            filled: true,
            fillColor: WarehouseAppColor.grey100,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Ek pack ki row ────────────────────────────────────────────
class _PackRow extends StatelessWidget {
  final ProductPackSize pack;
  final ProductModel    product;
  final bool            busy;
  final bool            canManage;
  final VoidCallback    onPrint;
  final VoidCallback    onEdit;
  final VoidCallback    onToggle;
  final VoidCallback    onCopy;

  const _PackRow({
    required this.pack,
    required this.product,
    required this.busy,
    required this.canManage,
    required this.onPrint,
    required this.onEdit,
    required this.onToggle,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final on    = pack.isActive;
    final price = pack.effectivePrice(product.sellingPrice);

    return Opacity(
      opacity: on ? 1 : 0.55,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: WarehouseAppColor.grey200),
        ),
        child: Row(
          children: [
            Container(
              width: 74,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: WarehouseAppColor.primary.withOpacity(on ? 0.1 : 0.04),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Text(pack.packLabel,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800,
                      color: WarehouseAppColor.primary)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: SelectableText(pack.barcode,
                            maxLines: 1,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700,
                                letterSpacing: 1.1)),
                      ),
                      IconButton(
                        tooltip: 'Copy',
                        visualDensity: VisualDensity.compact,
                        onPressed: onCopy,
                        icon: const Icon(Icons.copy_rounded, size: 15,
                            color: WarehouseAppColor.textSecondary),
                      ),
                    ],
                  ),
                  Text(
                    '= ${PackSizeHelper.trimQty(pack.packQty)} ${product.unitOfMeasure}'
                    ' · Rs ${price.toStringAsFixed(0)}'
                    '${pack.salePrice == null ? ' (auto)' : ''}'
                    '${on ? '' : ' · BAND'}',
                    style: const TextStyle(
                        fontSize: 12, color: WarehouseAppColor.textSecondary),
                  ),
                ],
              ),
            ),
            if (busy)
              const Padding(
                padding: EdgeInsets.all(12),
                child: SizedBox(
                    width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else ...[
              if (on)
                OutlinedButton.icon(
                  onPressed: onPrint,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: WarehouseAppColor.primary,
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    side: BorderSide(
                        color: WarehouseAppColor.primary.withOpacity(0.4)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.print_rounded, size: 16),
                  label: const Text('Label print',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                ),
              if (canManage)
                PopupMenuButton<String>(
                  tooltip: 'Aur',
                  icon: const Icon(Icons.more_vert_rounded,
                      color: WarehouseAppColor.textSecondary),
                  onSelected: (v) => v == 'edit' ? onEdit() : onToggle(),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                        value: 'edit', child: Text('Label / qeemat badlein')),
                    PopupMenuItem(
                        value: 'toggle',
                        child: Text(on ? 'Band karein' : 'Dobara chalu karein',
                            style: TextStyle(
                                color: on ? WarehouseAppColor.error : null))),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Kitne label? ──────────────────────────────────────────────
class _CopiesDialog extends StatefulWidget {
  final ProductPackSize pack;
  const _CopiesDialog({required this.pack});

  @override
  State<_CopiesDialog> createState() => _CopiesDialogState();
}

class _CopiesDialogState extends State<_CopiesDialog> {
  final _ctrl = TextEditingController(text: '1');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _ok() {
    final n = int.tryParse(_ctrl.text.trim()) ?? 0;
    if (n < 1) return;
    Navigator.pop(context, n.clamp(1, 500));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('${widget.pack.packLabel} — kitne label?',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onSubmitted: (_) => _ok(),
              decoration: const InputDecoration(
                  labelText: 'Copies (jitne packets bane)', isDense: true),
            ),
            const SizedBox(height: 8),
            Text('Sab par wahi barcode: ${widget.pack.barcode} (max 500)',
                style: const TextStyle(
                    fontSize: 12, color: WarehouseAppColor.textSecondary)),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        TextButton(onPressed: _ok, child: const Text('Print')),
      ],
    );
  }
}

// ── Label / qeemat badlein ────────────────────────────────────
class _EditPackDialog extends StatefulWidget {
  final ProductPackSize pack;
  final ProductModel    product;
  const _EditPackDialog({required this.pack, required this.product});

  @override
  State<_EditPackDialog> createState() => _EditPackDialogState();
}

class _EditPackDialogState extends State<_EditPackDialog> {
  late final _label = TextEditingController(text: widget.pack.packLabel);
  late final _price = TextEditingController(
      text: widget.pack.salePrice == null
          ? '' : widget.pack.salePrice!.toStringAsFixed(0));

  @override
  void dispose() {
    _label.dispose();
    _price.dispose();
    super.dispose();
  }

  void _save() {
    if (_label.text.trim().isEmpty) return;
    final price = _price.text.trim().isEmpty
        ? null : double.tryParse(_price.text.trim());
    Navigator.pop(context, (_label.text.trim(), price));
  }

  @override
  Widget build(BuildContext context) {
    final auto = (widget.product.sellingPrice * widget.pack.packQty)
        .roundToDouble().toStringAsFixed(0);
    return AlertDialog(
      title: const Text('Label / qeemat badlein',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _label,
              decoration: const InputDecoration(
                  labelText: 'Label (packet par)', isDense: true),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))
              ],
              decoration: InputDecoration(
                  labelText: 'Qeemat (khaali = auto Rs $auto)', isDense: true),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 10),
            Text(
              'Barcode (${widget.pack.barcode}) aur qty '
              '(${PackSizeHelper.trimQty(widget.pack.packQty)} '
              '${widget.product.unitOfMeasure}) nahi badalte — '
              'chhape label market mein hain. Size badalna ho to yeh pack band '
              'karke naya banayein.',
              style: const TextStyle(
                  fontSize: 11.5, color: WarehouseAppColor.textSecondary),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
