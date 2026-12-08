// Updated on 2026-12-02 10:47 AM
// =============================================================
// po_barcode_print_dialog.dart — New Purchase Invoice cart row ka
// barcode icon → yeh dialog.
//  • Product ke SAARE barcodes (productProvider se, live) — koi na ho
//    to SKU (Stock screen ke PrintBarcodeWidget jaisa).
//  • Har barcode: checkbox (chunein) + copies (default 1, max 500).
//  • "Print" — sirf chune hue, har ek apni copies ke saath (40×30 mm,
//    PrintBarcodeWidget wala hi label: JAN GHANI · naam · code128 ·
//    number · Rs).
//  • Upar search: likho → list filter. Naya barcode (kisi se na mile)
//    → "Save" → productProvider.addBarcode() → product ke barcode[]
//    mein hamesha ke liye (sync bhi). `stock.edit` ijazat zaroori.
//  • Label par qeemat: cart ki Sale Price (> 0) warna product ki.
// =============================================================


import 'package:barcode/barcode.dart' as bc;
import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/color/warehouse_color.dart';
import 'package:jan_ghani_final/features/warehouse/purchase_invoice/data/purchase_invoice_model.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_permissions/presentation/provider/warehouse_permissions_provider.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_stock_inventory/presentation/provider/product_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

const int kPoBarcodeMaxCopies = 500;

/// Naya barcode: khali-jagah ke baghair printable ASCII (code128 yahi chhapta).
final RegExp kPoBarcodePattern = RegExp(r'^[\x21-\x7E]{1,40}$');

class PoBarcodePrintDialog extends ConsumerStatefulWidget {
  final PoProduct product;
  final double    labelPrice;

  const PoBarcodePrintDialog({
    super.key,
    required this.product,
    required this.labelPrice,
  });

  static Future<void> show(BuildContext context, PoCartItem item) {
    final price = item.salePrice > 0 ? item.salePrice : item.product.salePrice;
    return showDialog(
      context: context,
      builder: (_) => PoBarcodePrintDialog(
          product: item.product, labelPrice: price),
    );
  }

  @override
  ConsumerState<PoBarcodePrintDialog> createState() =>
      _PoBarcodePrintDialogState();
}

class _PoBarcodePrintDialogState extends ConsumerState<PoBarcodePrintDialog> {
  final _searchCtrl  = TextEditingController();
  final _searchFocus = FocusNode();
  final _saveFocus   = FocusNode();

  final Map<String, TextEditingController> _qtyCtrls = {};
  final Set<String> _selected = {};
  final Set<String> _addedNow = {};   // is dialog mein save hue (NAYA tag)
  bool _initDone = false;

  bool    _saving   = false;
  bool    _printing = false;
  String? _message;
  bool    _messageIsError = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _saveFocus.dispose();
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Data ──────────────────────────────────────────────────

  /// Product ke barcodes (live). Koi na ho → SKU (agar ho).
  ({List<String> codes, bool isSkuFallback}) _codes(List<String> barcodes) {
    final clean = barcodes.map((b) => b.trim()).where((b) => b.isNotEmpty);
    final unique = <String>[];
    for (final b in clean) {
      if (!unique.contains(b)) unique.add(b);
    }
    if (unique.isNotEmpty) {
      return (codes: unique, isSkuFallback: false);
    }
    final sku = widget.product.sku.trim();
    return (
      codes: sku.isEmpty ? <String>[] : [sku],
      isSkuFallback: sku.isNotEmpty,
    );
  }

  TextEditingController _ctrlFor(String code) =>
      _qtyCtrls.putIfAbsent(code, () => TextEditingController(text: '1'));

  int _copiesOf(String code) {
    final v = int.tryParse(_ctrlFor(code).text.trim()) ?? 1;
    return v.clamp(1, kPoBarcodeMaxCopies);
  }

  // ── Save new barcode ──────────────────────────────────────

  Future<void> _saveNew() async {
    final code = _searchCtrl.text.trim();
    if (code.isEmpty || _saving) return;
    if (!kPoBarcodePattern.hasMatch(code)) {
      setState(() {
        _message = 'Barcode mein khali jagah / Urdu huroof nahi ho sakte (max 40)';
        _messageIsError = true;
      });
      return;
    }
    setState(() {
      _saving  = true;
      _message = null;
    });
    final err = await ref
        .read(productProvider.notifier)
        .addBarcode(widget.product.id, code);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (err == null) {
        _addedNow.add(code);
        _ctrlFor(code).text = '1';
        _selected.add(code);
        _searchCtrl.clear();
        _message = "Barcode '$code' save ho gaya — print ke liye chuna hua hai";
        _messageIsError = false;
      } else {
        _message = err;
        _messageIsError = true;
      }
    });
    _searchFocus.requestFocus();
  }

  // ── Print ─────────────────────────────────────────────────

  Future<void> _print(List<String> codes) async {
    final jobs = [
      for (final c in codes)
        if (_selected.contains(c)) (code: c, copies: _copiesOf(c)),
    ];
    if (jobs.isEmpty || _printing) return;
    setState(() {
      _printing = true;
      _message  = null;
    });
    final err = await PoBarcodeLabelPrinter.printLabels(
      productName: widget.product.name,
      price:       widget.labelPrice,
      jobs:        jobs,
    );
    if (!mounted) return;
    setState(() => _printing = false);
    if (err == null) {
      final total = jobs.fold<int>(0, (s, j) => s + j.copies);
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(
        content: Text('$total barcode label print ho gaye'),
        backgroundColor: WarehouseAppColor.success,
        behavior: SnackBarBehavior.floating,
        width: 380,
      ));
    } else {
      setState(() {
        _message = err;
        _messageIsError = true;
      });
    }
  }

  // ── Build ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final productState = ref.watch(productProvider);
    final access       = ref.watch(warehouseAccessProvider);
    final canAdd       = access.can('stock.edit');

    final model = productState.allProducts
        .where((p) => p.id == widget.product.id)
        .firstOrNull;
    final data  = _codes(model?.barcodes ?? const []);
    final codes = data.codes;

    // Pehli dafa: sab chune hue (copies 1)
    if (!_initDone && (model != null || !productState.isLoading)) {
      _initDone = true;
      _selected.addAll(codes);
    }
    // Jo code ab list mein nahi (kahin aur se hata) — selection se bahar
    _selected.removeWhere((c) => !codes.contains(c));

    final query    = _searchCtrl.text.trim();
    final qLower   = query.toLowerCase();
    final visible  = query.isEmpty
        ? codes
        : codes.where((c) => c.toLowerCase().contains(qLower)).toList();
    final exactHit = codes.contains(query);
    // SKU fallback ho to SKU khud bhi barcode ke taur par save ho sakta hai
    final isNew    = query.isNotEmpty && (!exactHit || data.isSkuFallback);
    final canSave  = isNew && canAdd && !_saving && model != null;

    final selCount   = codes.where(_selected.contains).length;
    final labelCount = codes
        .where(_selected.contains)
        .fold<int>(0, (s, c) => s + _copiesOf(c));
    final allSel  = codes.isNotEmpty && selCount == codes.length;
    final someSel = selCount > 0 && !allSel;

    return Dialog(
      backgroundColor: WarehouseAppColor.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 700),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(),
              const SizedBox(height: 14),
              _searchRow(canSave: canSave),
              _hintLine(
                query: query, isNew: isNew, exactHit: exactHit,
                canAdd: canAdd, modelMissing: model == null,
              ),
              const SizedBox(height: 10),

              // Sab chunein + ginti
              Row(children: [
                SizedBox(
                  width: 32,
                  child: Checkbox(
                    tristate: true,
                    value: allSel ? true : (someSel ? null : false),
                    activeColor: WarehouseAppColor.primary,
                    onChanged: codes.isEmpty
                        ? null
                        : (_) => setState(() {
                              if (allSel) {
                                _selected.clear();
                              } else {
                                _selected.addAll(codes);
                              }
                            }),
                  ),
                ),
                const Text('Sab chunein',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: WarehouseAppColor.textPrimary)),
                const Spacer(),
                Text(
                  '${codes.length} barcode · $selCount chune · $labelCount labels',
                  style: const TextStyle(
                      fontSize: 11, color: WarehouseAppColor.textSecondary),
                ),
              ]),
              const SizedBox(height: 6),

              // List
              Flexible(
                child: Container(
                  decoration: BoxDecoration(
                    color: WarehouseAppColor.grey100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: WarehouseAppColor.grey200),
                  ),
                  child: _list(
                    visible: visible,
                    isSkuFallback: data.isSkuFallback,
                    loading: model == null && productState.isLoading,
                    query: query,
                  ),
                ),
              ),

              if (_message != null) ...[
                const SizedBox(height: 10),
                _messageBox(),
              ],
              const SizedBox(height: 14),
              _footer(
                onPrint: labelCount == 0 || _printing ? null : () => _print(codes),
                labelCount: labelCount,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(children: [
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: WarehouseAppColor.primary.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.barcode_reader,
            color: WarehouseAppColor.primary, size: 22),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Barcode print',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: WarehouseAppColor.textPrimary)),
            const SizedBox(height: 2),
            Text(
              '${widget.product.name}'
              '${widget.product.sku.isNotEmpty ? '  ·  SKU ${widget.product.sku}' : ''}'
              '  ·  Label par Rs ${widget.labelPrice.toStringAsFixed(0)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12, color: WarehouseAppColor.textSecondary),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Band karein',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.close_rounded,
            color: WarehouseAppColor.textSecondary),
      ),
    ]);
  }

  Widget _searchRow({required bool canSave}) {
    return Row(children: [
      Expanded(
        child: TextField(
          controller: _searchCtrl,
          focusNode: _searchFocus,
          autofocus: true,
          inputFormatters: [LengthLimitingTextInputFormatter(40)],
          onChanged: (_) => setState(() => _message = null),
          onSubmitted: (v) {
            final code = v.trim();
            if (code.isEmpty) return;
            final model = ref
                .read(productProvider)
                .allProducts
                .where((p) => p.id == widget.product.id)
                .firstOrNull;
            final codes = _codes(model?.barcodes ?? const []).codes;
            if (codes.contains(code)) {
              // Mojood barcode scan/likha → chun lo, search saaf
              setState(() {
                _selected.add(code);
                _searchCtrl.clear();
              });
              _searchFocus.requestFocus();
            } else if (canSave) {
              // Naya → Save par focus (dobara Enter = save). Ghalti se
              // seedha save na ho.
              _saveFocus.requestFocus();
            } else {
              _searchFocus.requestFocus();
            }
          },
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Barcode dhoondein, ya naya likhein / scan karein',
            hintStyle: const TextStyle(
                fontSize: 12, color: WarehouseAppColor.textHint),
            prefixIcon: const Icon(Icons.search,
                size: 18, color: WarehouseAppColor.textSecondary),
            suffixIcon: _searchCtrl.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Saaf karein',
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () {
                      setState(() {
                        _searchCtrl.clear();
                        _message = null;
                      });
                      _searchFocus.requestFocus();
                    },
                  ),
            filled: true,
            fillColor: WarehouseAppColor.grey100,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: WarehouseAppColor.grey200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: WarehouseAppColor.grey200),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: WarehouseAppColor.primary),
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      ElevatedButton.icon(
        focusNode: _saveFocus,
        onPressed: canSave ? _saveNew : null,
        icon: _saving
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: WarehouseAppColor.white))
            : const Icon(Icons.add_rounded, size: 18),
        label: const Text('Save',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          backgroundColor: WarehouseAppColor.primary,
          foregroundColor: WarehouseAppColor.white,
          disabledBackgroundColor: WarehouseAppColor.grey200,
          disabledForegroundColor: WarehouseAppColor.textHint,
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ),
      ),
    ]);
  }

  Widget _hintLine({
    required String query,
    required bool isNew,
    required bool exactHit,
    required bool canAdd,
    required bool modelMissing,
  }) {
    String? text;
    Color color = WarehouseAppColor.textSecondary;
    if (query.isEmpty) return const SizedBox(height: 4);
    if (exactHit && !isNew) {
      text = 'Ye barcode list mein hai — Enter se chun lein';
    } else if (isNew && !canAdd) {
      text = 'Naya barcode jodne ki ijazat nahi (Permissions → Stock → Edit info)';
      color = WarehouseAppColor.warningDark;
    } else if (isNew && modelMissing) {
      text = 'Product abhi load nahi hua — thori der baad koshish karein';
      color = WarehouseAppColor.warningDark;
    } else if (isNew) {
      text = "'$query' naya barcode hai — Save dabayein to is product ke saath "
          'hamesha ke liye jud jayega';
      color = WarehouseAppColor.primary;
    }
    if (text == null) return const SizedBox(height: 4);
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 2),
      child: Text(text,
          style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w500)),
    );
  }

  Widget _list({
    required List<String> visible,
    required bool isSkuFallback,
    required bool loading,
    required String query,
  }) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(28),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (visible.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
        child: Text(
          query.isEmpty
              ? 'Is product ka koi barcode / SKU nahi — upar naya barcode likh kar Save karein'
              : 'Koi barcode nahi mila',
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 12, color: WarehouseAppColor.textSecondary),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ListView.separated(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: visible.length,
        separatorBuilder: (_, __) =>
            const Divider(height: 1, color: WarehouseAppColor.grey200),
        itemBuilder: (_, i) {
          final code = visible[i];
          return _BarcodeTile(
            code: code,
            tag: isSkuFallback
                ? 'SKU'
                : (_addedNow.contains(code) ? 'NAYA' : null),
            selected: _selected.contains(code),
            qtyCtrl: _ctrlFor(code),
            onSelected: (v) => setState(() {
              if (v) {
                _selected.add(code);
              } else {
                _selected.remove(code);
              }
            }),
            onQtyChanged: () => setState(() => _selected.add(code)),
          );
        },
      ),
    );
  }

  Widget _messageBox() {
    final err = _messageIsError;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: err ? WarehouseAppColor.errorLight : WarehouseAppColor.successLight,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(children: [
        Icon(err ? Icons.error_outline : Icons.check_circle_outline,
            size: 16,
            color: err ? WarehouseAppColor.error : WarehouseAppColor.success),
        const SizedBox(width: 8),
        Expanded(
          child: Text(_message!,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: err ? WarehouseAppColor.error : WarehouseAppColor.success)),
        ),
      ]),
    );
  }

  Widget _footer({required VoidCallback? onPrint, required int labelCount}) {
    return Row(children: [
      const Expanded(
        child: Text('Label 40×30 mm · Xprinter / default printer',
            style: TextStyle(fontSize: 11, color: WarehouseAppColor.textHint)),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Band karein',
            style: TextStyle(color: WarehouseAppColor.textSecondary)),
      ),
      const SizedBox(width: 8),
      ElevatedButton.icon(
        onPressed: onPrint,
        icon: _printing
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: WarehouseAppColor.white))
            : const Icon(Icons.print_rounded, size: 18),
        label: Text(
          _printing ? 'Print ho raha hai...' : 'Print ($labelCount labels)',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          backgroundColor: WarehouseAppColor.primary,
          foregroundColor: WarehouseAppColor.white,
          disabledBackgroundColor: WarehouseAppColor.grey200,
          disabledForegroundColor: WarehouseAppColor.textHint,
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ),
      ),
    ]);
  }
}

// ─── Ek barcode ki row ────────────────────────────────────────

class _BarcodeTile extends StatelessWidget {
  final String                code;
  final String?               tag;
  final bool                  selected;
  final TextEditingController qtyCtrl;
  final ValueChanged<bool>    onSelected;
  final VoidCallback          onQtyChanged;

  const _BarcodeTile({
    required this.code,
    required this.tag,
    required this.selected,
    required this.qtyCtrl,
    required this.onSelected,
    required this.onQtyChanged,
  });

  void _step(int d) {
    final v = (int.tryParse(qtyCtrl.text.trim()) ?? 1) + d;
    qtyCtrl.text = '${v.clamp(1, kPoBarcodeMaxCopies)}';
    onQtyChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? WarehouseAppColor.primary.withOpacity(0.05)
          : WarehouseAppColor.white,
      child: InkWell(
        onTap: () => onSelected(!selected),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 10, 12, 10),
          child: Row(children: [
            SizedBox(
              width: 36,
              child: Checkbox(
                value: selected,
                activeColor: WarehouseAppColor.primary,
                onChanged: (v) => onSelected(v ?? false),
              ),
            ),
            const SizedBox(width: 4),
            // Preview (label jaisa code128)
            Container(
              width: 168,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: WarehouseAppColor.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: WarehouseAppColor.grey200),
              ),
              child: BarcodeWidget(
                barcode: Barcode.code128(),
                data: code,
                height: 34,
                drawText: false,
                color: WarehouseAppColor.black,
                backgroundColor: WarehouseAppColor.white,
                errorBuilder: (_, __) => const SizedBox(
                  height: 34,
                  child: Center(
                    child: Text('Preview nahi',
                        style: TextStyle(
                            fontSize: 10, color: WarehouseAppColor.textHint)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(code,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                          color: WarehouseAppColor.textPrimary)),
                  if (tag != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: tag == 'NAYA'
                            ? WarehouseAppColor.successLight
                            : WarehouseAppColor.infoLight,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(tag!,
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: tag == 'NAYA'
                                  ? WarehouseAppColor.success
                                  : WarehouseAppColor.info)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Copies stepper
            _StepBtn(icon: Icons.remove, onTap: () => _step(-1)),
            const SizedBox(width: 4),
            SizedBox(
              width: 52,
              child: TextField(
                controller: qtyCtrl,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ],
                onChanged: (_) => onQtyChanged(),
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: WarehouseAppColor.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide:
                        const BorderSide(color: WarehouseAppColor.grey300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide:
                        const BorderSide(color: WarehouseAppColor.grey300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide:
                        const BorderSide(color: WarehouseAppColor.primary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            _StepBtn(icon: Icons.add, onTap: () => _step(1)),
          ]),
        ),
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  final IconData     icon;
  final VoidCallback onTap;
  const _StepBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: WarehouseAppColor.primary.withOpacity(0.10),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 15, color: WarehouseAppColor.primary),
      ),
    );
  }
}

// ─── Printer (PrintBarcodeWidget wala hi 40×30 mm label) ──────

class PoBarcodeLabelPrinter {
  PoBarcodeLabelPrinter._();

  static pw.Widget _barcode(String data) {
    final svg = bc.Barcode.code128().toSvg(
      data,
      width:  34 * PdfPageFormat.mm,
      height: 11 * PdfPageFormat.mm,
      drawText: false,
    );
    return pw.SvgImage(svg: svg);
  }

  /// PDF bytes — har job ke `copies` pages (test / preview ke liye bhi).
  static Future<Uint8List> buildPdf({
    required String productName,
    required double price,
    required List<({String code, int copies})> jobs,
  }) async {
    final fontRegular = await PdfGoogleFonts.nunitoRegular();
    final fontBold    = await PdfGoogleFonts.nunitoBold();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: fontRegular, bold: fontBold),
    );

    const labelW = 40 * PdfPageFormat.mm;
    const labelH = 30 * PdfPageFormat.mm;
    const margin =  2 * PdfPageFormat.mm;

    final name = productName.length > 26
        ? '${productName.substring(0, 24)}...'
        : productName;

    for (final job in jobs) {
      final copies = job.copies.clamp(1, kPoBarcodeMaxCopies);
      for (var i = 0; i < copies; i++) {
        doc.addPage(pw.Page(
          pageFormat: const PdfPageFormat(labelW, labelH, marginAll: margin),
          build: (_) => pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text('JAN GHANI',
                  style: pw.TextStyle(
                      font: fontBold, fontSize: 7, letterSpacing: 1.2)),
              pw.SizedBox(height: 0.5 * PdfPageFormat.mm),
              pw.Text(name,
                  maxLines: 1,
                  style: pw.TextStyle(font: fontRegular, fontSize: 6.5)),
              pw.SizedBox(height: 0.5 * PdfPageFormat.mm),
              pw.SizedBox(
                width:  34 * PdfPageFormat.mm,
                height: 9 * PdfPageFormat.mm,
                child:  _barcode(job.code),
              ),
              pw.SizedBox(height: 0.5 * PdfPageFormat.mm),
              pw.Text(job.code,
                  style: pw.TextStyle(
                      font: fontRegular, fontSize: 6, letterSpacing: 1.2)),
              pw.SizedBox(height: 0.5 * PdfPageFormat.mm),
              pw.Text('Rs. ${price.toStringAsFixed(0)}',
                  style: pw.TextStyle(
                      font: fontBold, fontSize: 8,
                      fontWeight: pw.FontWeight.bold)),
            ],
          ),
        ));
      }
    }
    return doc.save();
  }

  /// Seedha printer par. Return: null = kamyab, warna error message.
  static Future<String?> printLabels({
    required String productName,
    required double price,
    required List<({String code, int copies})> jobs,
  }) async {
    try {
      final bytes = await buildPdf(
          productName: productName, price: price, jobs: jobs);
      final printers = await Printing.listPrinters()
          .timeout(const Duration(seconds: 5), onTimeout: () => []);
      if (printers.isEmpty) return 'Koi printer nahi mila — USB check karo';
      final printer = printers.firstWhere(
        (p) => p.name.toLowerCase().contains('xprint') ||
            p.name.toLowerCase().contains('420'),
        orElse: () => printers.firstWhere((p) => p.isDefault,
            orElse: () => printers.first),
      );
      final ok = await Printing.directPrintPdf(
        printer: printer,
        onLayout: (_) async => bytes,
        name: '${productName}_Barcode',
      );
      return ok ? null : 'Print fail hua (${printer.name})';
    } catch (e) {
      return 'Print error: $e';
    }
  }
}
