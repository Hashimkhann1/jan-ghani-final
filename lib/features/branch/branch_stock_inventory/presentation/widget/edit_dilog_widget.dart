import 'package:jan_ghani_final/core/widget/app_toast.dart';
import 'package:jan_ghani_final/core/widget/responsive.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/color/app_color.dart';
import 'package:jan_ghani_final/features/branch/branch_stock_inventory/presentation/provider/branch_stock_inventory_provider.dart';

import '../../data/datasource/branch_stock_remote_datasource.dart';
import '../../data/datasource/ground_stock_datasource.dart';
import '../../data/model/branch_stock_model.dart';

class EditStockDialog extends ConsumerStatefulWidget {
  final BranchStockModel product;
  final dynamic          auth; // AuthState

  const EditStockDialog({
    super.key,
    required this.product,
    required this.auth,
  });

  @override
  ConsumerState<EditStockDialog> createState() => _EditStockDialogState();
}

class _EditStockDialogState extends ConsumerState<EditStockDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameCtrl;
  late TextEditingController _skuCtrl;
  late TextEditingController _barcodeCtrl;
  late TextEditingController _costPriceCtrl;
  late TextEditingController _salePriceCtrl;
  late TextEditingController _wholesalePriceCtrl;
  late TextEditingController _taxRateCtrl;
  late TextEditingController _discountCtrl;
  late TextEditingController _quantityCtrl;
  late TextEditingController _minStockCtrl;
  late TextEditingController _maxStockCtrl;
  late TextEditingController _descriptionCtrl;
  late TextEditingController _shelfNameCtrl; // ✅ NEW
  late TextEditingController _availableCtrl; // Stock Officer: ground stock
  late String _selectedUnit;
  bool _savingGround = false;

  static const _units = ['pcs', 'kg', 'g', 'ltr', 'ml', 'box', 'dozen', 'pair'];

  // ✅ Role helpers
  bool get _isOwner   => widget.auth.isOwner   == true;
  bool get _isManager => widget.auth.isManager == true;
  bool get _isStock   => widget.auth.isStock   == true && !_isOwner;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameCtrl           = TextEditingController(text: p.name);
    _skuCtrl            = TextEditingController(text: p.sku);
    _barcodeCtrl        = TextEditingController(
        text: BranchStockDataSource().parseBarcode(p.barcode) ?? '');
    _costPriceCtrl      = TextEditingController(text: p.costPrice.toStringAsFixed(0));
    _salePriceCtrl      = TextEditingController(text: p.sellingPrice.toStringAsFixed(0));
    _wholesalePriceCtrl = TextEditingController(
        text: p.wholesalePrice?.toStringAsFixed(0) ?? '');
    _taxRateCtrl        = TextEditingController(text: p.taxRate.toStringAsFixed(1));
    _discountCtrl       = TextEditingController(text: p.discount.toStringAsFixed(1));
    _quantityCtrl       = TextEditingController(text: p.quantity.toStringAsFixed(0));
    _minStockCtrl       = TextEditingController(text: p.minStockLevel.toString());
    _maxStockCtrl       = TextEditingController(text: p.maxStockLevel.toString());
    _descriptionCtrl    = TextEditingController(text: p.description ?? '');
    _shelfNameCtrl      = TextEditingController(text: p.shelfName ?? ''); // ✅ NEW
    _availableCtrl      = TextEditingController();
    _selectedUnit       = _units.contains(p.unitOfMeasure) ? p.unitOfMeasure : 'pcs';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _costPriceCtrl.dispose();
    _salePriceCtrl.dispose();
    _wholesalePriceCtrl.dispose();
    _taxRateCtrl.dispose();
    _discountCtrl.dispose();
    _quantityCtrl.dispose();
    _minStockCtrl.dispose();
    _maxStockCtrl.dispose();
    _descriptionCtrl.dispose();
    _shelfNameCtrl.dispose(); // ✅ NEW
    _availableCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final notifier = ref.read(inventoryPageProvider.notifier);
    bool success   = false;

    if (_isStock) {
      // ── Stock Officer: sirf available (ground) stock → ground table ──
      setState(() => _savingGround = true);
      try {
        await GroundStockDataSource().save(
          storeId:        widget.product.storeId,
          productId:      widget.product.productId,
          availableStock: double.parse(_availableCtrl.text.trim()),
          userId:         widget.auth.userId   as String,
          userName:       widget.auth.fullName as String,
        );
        success = true;
      } catch (e) {
        AppToast.error('Save failed: $e');
      }
      if (!mounted) return;
      setState(() => _savingGround = false);
      if (success) {
        notifier.refresh(); // list mein naya stock
        Navigator.pop(context);
        AppToast.success('${widget.product.name}: available stock saved');
      }
      return;
    }

    if (_isOwner) {
      // ── Owner: full update ─────────────────────────────────
      final updated = BranchStockInventory(
        id:             widget.product.id,
        storeId:        widget.product.storeId,
        productId:      widget.product.productId,
        barcode:        _barcodeCtrl.text.trim().isEmpty
            ? []
            : [_barcodeCtrl.text.trim()],
        sku:            _skuCtrl.text.trim(),
        productName:    _nameCtrl.text.trim(),
        purchasePrice:  double.tryParse(_costPriceCtrl.text)      ?? 0,
        salePrice:      double.tryParse(_salePriceCtrl.text)      ?? 0,
        wholesalePrice: double.tryParse(_wholesalePriceCtrl.text) ?? 0,
        stock:          double.tryParse(_quantityCtrl.text)       ?? 0,
        minStock:       double.tryParse(_minStockCtrl.text)       ?? 0,
        maxStock:       double.tryParse(_maxStockCtrl.text)       ?? 0,
        unit:           _selectedUnit,
        shelfName:      _shelfNameCtrl.text.trim().isEmpty
            ? null
            : _shelfNameCtrl.text.trim(),
      );
      success = await notifier.updateProduct(updated);
    } else {
      // ── Manager + Cashier: shelf name + min/max stock update ──
      success = await notifier.updateShelfOnly(
        productId:   widget.product.id,
        storeId:     widget.product.storeId,
        productName: widget.product.name,
        shelfName:   _shelfNameCtrl.text.trim().isEmpty
            ? null
            : _shelfNameCtrl.text.trim(),
        minStock: double.tryParse(_minStockCtrl.text) ??
            widget.product.minStockLevel.toDouble(),
        maxStock: double.tryParse(_maxStockCtrl.text) ??
            widget.product.maxStockLevel.toDouble(),
      );
    }

    if (mounted) {
      Navigator.pop(context);
      if (success) {
        AppToast.success('${widget.product.name} updated successfully');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSaving =
        ref.watch(inventoryPageProvider.select((s) => s.isMutating)) ||
            _savingGround;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding:
      const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          // Manager/Cashier: shelf + min/max stock fields
          maxWidth: _isOwner ? 700 : 460,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [

            // ── Header ─────────────────────────────────────────
            Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: BranchColor.navy.withValues(alpha: 0.06),
                borderRadius:
                const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(children: [
                const Icon(Icons.edit_outlined,
                    size: 20, color: BranchColor.navy),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _isOwner
                        ? 'Edit Product'
                        : _isStock
                            ? 'Available Stock'
                            : 'Edit Shelf & Stock Levels',
                    style: const TextStyle(
                        fontSize:   16,
                        fontWeight: FontWeight.w700,
                        color:      AppColor.textPrimary),
                  ),
                ),
                IconButton(
                  onPressed:
                  isSaving ? null : () => Navigator.pop(context),
                  icon:  const Icon(Icons.close_rounded, size: 20),
                  style: IconButton.styleFrom(
                      foregroundColor: AppColor.textSecondary),
                ),
              ]),
            ),

            // ── Form Body ───────────────────────────────────────
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: _isOwner
                      ? _buildOwnerForm()   // full form
                      : _isStock
                          ? _buildStockOfficerForm() // sirf available stock
                          : _buildManagerForm(), // sirf shelf
                ),
              ),
            ),

            // ── Footer ──────────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 24, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(
                    top: BorderSide(color: AppColor.grey200, width: 1)),
              ),
              child: MediaQuery.of(context).size.width < 600
                  // Mobile: buttons ek ke neeche ek (column), full width.
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _saveButton(isSaving),
                        const SizedBox(height: 10),
                        _cancelButton(isSaving),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Flexible(
                            child: SizedBox(
                                width: 100, child: _cancelButton(isSaving))),
                        const SizedBox(width: 12),
                        Flexible(
                            child: SizedBox(
                                width: 150, child: _saveButton(isSaving))),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cancelButton(bool isSaving) => OutlinedButton(
        onPressed: isSaving ? null : () => Navigator.pop(context),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColor.textSecondary,
          side: const BorderSide(color: BranchColor.line),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        child: const Text('Cancel'),
      );

  Widget _saveButton(bool isSaving) => ElevatedButton.icon(
        onPressed: isSaving ? null : _save,
        style: ElevatedButton.styleFrom(
          backgroundColor: BranchColor.navy,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        icon: isSaving
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2))
            : const Icon(Icons.save_rounded, size: 18),
        label: Text(isSaving ? 'Saving...' : 'Save Changes'),
      );

  // ── Stock Officer Form: sirf Available Stock ──────────────────
  Widget _buildStockOfficerForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color:        AppColor.grey100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(children: [
            const Icon(Icons.inventory_2_outlined,
                size: 16, color: AppColor.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.product.name,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 14),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        _Field(
          label:    'Available Stock',
          ctrl:     _availableCtrl,
          hint:     'Ground par jitna stock maujood hai',
          isNumber: true,
          validator: (v) => double.tryParse((v ?? '').trim()) == null
              ? 'Available stock likhein'
              : null,
        ),
      ],
    );
  }

  // ── Manager Form: sirf shelf name ─────────────────────────────
  Widget _buildManagerForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Product info (read-only display)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color:        AppColor.grey100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(children: [
            const Icon(Icons.inventory_2_outlined,
                size: 16, color: AppColor.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.product.name,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 14),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        _Field(
          label: 'Shelf Name / Location',
          ctrl:  _shelfNameCtrl,
          hint:  'e.g. A1, Row 3, Aisle 2...',
        ),
        const SizedBox(height: 16),
        ResponsiveRow(childrenAreExpanded: true, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: _Field(
              label:    'Min Stock Level',
              ctrl:     _minStockCtrl,
              isNumber: true,
              isInt:    true,
            ),
          ),
          Expanded(
            child: _Field(
              label:    'Max Stock Level',
              ctrl:     _maxStockCtrl,
              isNumber: true,
              isInt:    true,
            ),
          ),
        ]),
      ],
    );
  }

  // ── Owner Form: full edit ──────────────────────────────────────
  Widget _buildOwnerForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        _SectionLabel('Basic Information'),
        const SizedBox(height: 12),
        ResponsiveRow(childrenAreExpanded: true, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            flex: 3,
            child: _Field(
              label: 'Product Name *',
              ctrl:  _nameCtrl,
              enabled: false,
              validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Name required' : null,
            ),
          ),
          Expanded(
              flex: 2,
              child: _Field(label: 'SKU', ctrl: _skuCtrl)),
          Expanded(
              flex: 2,
              child: _Field(label: 'Barcode', ctrl: _barcodeCtrl)),
        ]),
        const SizedBox(height: 12),
        ResponsiveRow(childrenAreExpanded: true, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: _Field(
              label:    'Description',
              ctrl:     _descriptionCtrl,
              maxLines: 2,
            ),
          ),
          SizedBox(
            width: 130,
            child: _DropdownField(
              label:     'Unit',
              value:     _selectedUnit,
              items:     _units,
              onChanged: (v) => setState(() => _selectedUnit = v!),
            ),
          ),
          // ✅ Shelf Name — owner ke form mein bhi
          Expanded(
            child: _Field(
              label: 'Shelf Name / Location',
              ctrl:  _shelfNameCtrl,
              hint:  'e.g. A1, Row 3...',
            ),
          ),
        ]),

        const SizedBox(height: 20),
        const Divider(height: 1, color: AppColor.grey200),
        const SizedBox(height: 20),

        _SectionLabel('Pricing'),
        const SizedBox(height: 12),
        ResponsiveRow(childrenAreExpanded: true, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: _Field(
              label:    'Cost Price (Rs) *',
              ctrl:     _costPriceCtrl,
              isNumber: true,
              validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
          ),
          Expanded(
            child: _Field(
              label:    'Sale Price (Rs) *',
              ctrl:     _salePriceCtrl,
              isNumber: true,
              validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
          ),
          Expanded(
            child: _Field(
              label:    'Wholesale Price (Rs)',
              ctrl:     _wholesalePriceCtrl,
              isNumber: true,
            ),
          ),
          Expanded(
            child: _Field(
              label:    'Tax Rate (%)',
              ctrl:     _taxRateCtrl,
              isNumber: true,
            ),
          ),
          Expanded(
            child: _Field(
              label:    'Discount (%)',
              ctrl:     _discountCtrl,
              isNumber: true,
            ),
          ),
        ]),

        const SizedBox(height: 20),
        const Divider(height: 1, color: AppColor.grey200),
        const SizedBox(height: 20),

        _SectionLabel('Stock'),
        const SizedBox(height: 12),
        ResponsiveRow(childrenAreExpanded: true, crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: _Field(
              label:    'Quantity *',
              ctrl:     _quantityCtrl,
              isNumber: true,
              validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
          ),
          Expanded(
            child: _Field(
              label:    'Min Stock Level',
              ctrl:     _minStockCtrl,
              isNumber: true,
              isInt:    true,
            ),
          ),
          Expanded(
            child: _Field(
              label:    'Max Stock Level',
              ctrl:     _maxStockCtrl,
              isNumber: true,
              isInt:    true,
            ),
          ),
        ]),
      ],
    );
  }
}

// ── Section Label ─────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          fontSize:      13,
          fontWeight:    FontWeight.w700,
          color:         AppColor.textSecondary,
          letterSpacing: 0.4));
}

// ── Text Field ────────────────────────────────────────────────────
class _Field extends StatelessWidget {
  final String                     label;
  final TextEditingController      ctrl;
  final bool                       isNumber;
  final bool                       isInt;
  final int                        maxLines;
  final String?                    hint;
  final String? Function(String?)? validator;
  final bool?                      enabled;

  const _Field({
    required this.label,
    required this.ctrl,
    this.enabled   = true,
    this.isNumber  = false,
    this.isInt     = false,
    this.maxLines  = 1,
    this.hint,
    this.validator,
  });

  @override
  Widget build(BuildContext context) => TextFormField(
    controller:   ctrl,
    keyboardType: isNumber
        ? const TextInputType.numberWithOptions(decimal: true)
        : TextInputType.text,
    inputFormatters: isInt
        ? [FilteringTextInputFormatter.digitsOnly]
        : isNumber
        ? [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))]
        : null,
    maxLines:    maxLines,
    validator:   validator,
    style:       const TextStyle(fontSize: 13),
    cursorHeight: 14,
    enabled:     enabled,
    decoration: InputDecoration(
      labelText:  label,
      hintText:   hint,
      labelStyle: const TextStyle(
          fontSize: 12, color: AppColor.textSecondary),
      hintStyle:  const TextStyle(
          fontSize: 12, color: AppColor.textHint),
      filled:    true,
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
  );
}

// ── Dropdown Field ────────────────────────────────────────────────
class _DropdownField extends StatelessWidget {
  final String                label;
  final String                value;
  final List<String>          items;
  final ValueChanged<String?> onChanged;

  const _DropdownField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    value:     value,
    onChanged: onChanged,
    style: const TextStyle(
        fontSize: 13, color: AppColor.textPrimary),
    decoration: InputDecoration(
      labelText:  label,
      labelStyle: const TextStyle(
          fontSize: 12, color: AppColor.textSecondary),
      filled:    true,
      contentPadding:
      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    items: items
        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
        .toList(),
  );
}