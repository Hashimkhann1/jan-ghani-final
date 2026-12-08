// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../../../../core/color/app_color.dart';
// import '../../data/model/sale_invoice_model.dart';
// import '../provider/cart_nav_provider.dart';
// import '../provider/sale_invoice_provider.dart';
//
// String _fmtNum(double v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);
//
// class CartItemRow extends ConsumerStatefulWidget {
//   final CartItem cartItem;
//   final int      rowIndex;
//
//   const CartItemRow({
//     super.key,
//     required this.cartItem,
//     required this.rowIndex,
//   });
//
//   @override
//   ConsumerState<CartItemRow> createState() => _CartItemRowState();
// }
//
// class _CartItemRowState extends ConsumerState<CartItemRow> {
//   late TextEditingController _qtyCtrl;
//   late TextEditingController _priceCtrl;
//   late TextEditingController _taxCtrl;
//   late TextEditingController _disCtrl;
//   late TextEditingController _subCtrl;
//   final _cartScrollCtrl = ScrollController();
//
//   final _fn = List.generate(5, (_) => FocusNode());
//
//   bool _qtyFocused   = false;
//   bool _priceFocused = false;
//   bool _taxFocused   = false;
//   bool _disFocused   = false;
//   bool _subFocused   = false;
//
//   int _lastNavRow = -1;
//   int _lastNavCol = -1;
//
//   @override
//   void initState() {
//     super.initState();
//     final item = widget.cartItem;
//     _qtyCtrl   = TextEditingController(text: _fmtNum(item.quantity));
//     _priceCtrl = TextEditingController(text: _fmtNum(item.salePrice));
//     _taxCtrl   = TextEditingController(text: _fmtNum(item.taxAmount));
//     _disCtrl   = TextEditingController(text: _fmtNum(item.discountAmount));
//     _subCtrl   = TextEditingController(text: _fmtNum(item.subTotal));
//
//     void onFocus(int col, bool hasFocus) {
//       switch (col) {
//         case 0: setState(() { _qtyFocused   = hasFocus; }); break;
//         case 1: setState(() { _priceFocused = hasFocus; }); break;
//         case 2: setState(() { _taxFocused   = hasFocus; }); break;
//         case 3: setState(() { _disFocused   = hasFocus; }); break;
//         case 4: setState(() { _subFocused   = hasFocus; }); break;
//       }
//       if (hasFocus && ref.read(cartNavProvider).isActive) {
//         ref.read(cartNavProvider.notifier).jumpTo(widget.rowIndex, col);
//       }
//     }
//
//     for (int col = 0; col < _fn.length; col++) {
//       final c = col;
//       _fn[c].addListener(() => onFocus(c, _fn[c].hasFocus));
//     }
//   }
//
//   @override
//   void didUpdateWidget(CartItemRow old) {
//     super.didUpdateWidget(old);
//     final item = widget.cartItem;
//
//     if (!_qtyFocused) {
//       final q = _fmtNum(item.quantity);
//       if (_qtyCtrl.text != q) _qtyCtrl.text = q;
//     }
//     if (!_priceFocused) {
//       final p = _fmtNum(item.salePrice);
//       if (_priceCtrl.text != p) _priceCtrl.text = p;
//     }
//     if (!_taxFocused) {
//       final t = _fmtNum(item.taxAmount);
//       if (_taxCtrl.text != t) _taxCtrl.text = t;
//     }
//     if (!_disFocused) {
//       final d = _fmtNum(item.discountAmount);
//       if (_disCtrl.text != d) _disCtrl.text = d;
//     }
//     if (!_subFocused) {
//       final s = _fmtNum(item.subTotal);
//       if (_subCtrl.text != s) _subCtrl.text = s;
//     }
//   }
//
//   @override
//   void dispose() {
//     _qtyCtrl.dispose(); _priceCtrl.dispose(); _taxCtrl.dispose();
//     _disCtrl.dispose(); _subCtrl.dispose();
//     for (final fn in _fn) { fn.dispose(); }
//     _cartScrollCtrl.dispose();
//     super.dispose();
//   }
//
//   List<TextEditingController> get _ctrls =>
//       [_qtyCtrl, _priceCtrl, _taxCtrl, _disCtrl, _subCtrl];
//
//   void _focusCol(int col) {
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (!mounted) return;
//       _fn[col].requestFocus();
//       final ctrl = _ctrls[col];
//       ctrl.selection = TextSelection(
//         baseOffset:   0,
//         extentOffset: ctrl.text.length,
//       );
//     });
//   }
//
//   // ── Commit ────────────────────────────────────────────────────
//
//   void _commitQty() {
//     final v = double.tryParse(_qtyCtrl.text.trim());
//     if (v == null || v <= 0) {
//       ref.read(saleInvoiceProvider.notifier)
//           .removeFromCart(widget.cartItem.cartId);
//     } else {
//       ref.read(saleInvoiceProvider.notifier)
//           .updateQuantity(widget.cartItem.cartId, v);
//     }
//   }
//
//   void _commitPrice() {
//     final v = double.tryParse(_priceCtrl.text.trim());
//     if (v != null && v >= 0) {
//       ref.read(saleInvoiceProvider.notifier).updateSalePrice(widget.cartItem.cartId, v);
//     } else {
//       _priceCtrl.text = _fmtNum(widget.cartItem.salePrice);
//     }
//   }
//
//   void _commitTax() {
//     final v = double.tryParse(_taxCtrl.text.trim());
//     if (v != null && v >= 0) {
//       ref.read(saleInvoiceProvider.notifier).updateTax(widget.cartItem.cartId, v);
//     } else {
//       _taxCtrl.text = _fmtNum(widget.cartItem.taxAmount);
//     }
//   }
//
//   void _commitDis() {
//     final v = double.tryParse(_disCtrl.text.trim());
//     if (v != null && v >= 0) {
//       ref.read(saleInvoiceProvider.notifier).updateDiscount(widget.cartItem.cartId, v);
//     } else {
//       _disCtrl.text = _fmtNum(widget.cartItem.discountAmount);
//     }
//   }
//
//   void _commitSub() {
//     final v = double.tryParse(_subCtrl.text.trim());
//     if (v != null && v >= 0) {
//       ref.read(saleInvoiceProvider.notifier).updateSubTotal(widget.cartItem.cartId, v);
//     } else {
//       _subCtrl.text = _fmtNum(widget.cartItem.subTotal);
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final notifier = ref.read(saleInvoiceProvider.notifier);
//     final item     = widget.cartItem;
//     final nav      = ref.watch(cartNavProvider);
//
//     final isNavRow = nav.isActive && nav.row == widget.rowIndex;
//
//     if (isNavRow &&
//         (nav.row != _lastNavRow || nav.col != _lastNavCol)) {
//       _lastNavRow = nav.row;
//       _lastNavCol = nav.col;
//       _focusCol(nav.col);
//     }
//
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
//       decoration: BoxDecoration(
//         color: isNavRow ? AppColor.primary.withOpacity(0.05) : AppColor.white,
//         borderRadius: BorderRadius.circular(10),
//         border: Border.all(
//           color: isNavRow ? AppColor.primary : AppColor.grey200,
//           width: isNavRow ? 1.5 : 1.0,
//         ),
//       ),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Expanded(
//             flex: 1,
//             child: Text(
//               '${widget.rowIndex + 1}',
//               textAlign: TextAlign.start,
//               style: const TextStyle(
//                 fontSize: 12,
//                 fontWeight: FontWeight.w600,
//                 color: AppColor.textPrimary,
//               ),
//             ),
//           ),
//
//           // Product Name + SKU
//           Expanded(
//             flex: 3,
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(item.product.name,
//                     style: const TextStyle(
//                         fontSize: 13, fontWeight: FontWeight.w600,
//                         color: AppColor.textPrimary),
//                     maxLines: 1, overflow: TextOverflow.ellipsis),
//                 Text(item.product.sku,
//                     style: const TextStyle(fontSize: 10, color: AppColor.textHint)),
//               ],
//             ),
//           ),
//
//           // Qty
//           Expanded(
//             flex: 2,
//             child: _CellTF(
//               controller:  _qtyCtrl,
//               focusNode:   _fn[0],
//               isNavActive: isNavRow && nav.col == 0,
//               onChanged: (v) {
//                 final val = double.tryParse(v);
//                 if (val != null && val >= 0)
//                   notifier.updateQuantity(item.cartId, val);
//               },
//               onSubmitted: (_) => _commitQty(),
//             ),
//           ),
//
//           // ✅ Price — readOnly: true, change nahi hoga
//           Expanded(
//             flex: 2,
//             child: _CellTF(
//               controller:  _priceCtrl,
//               focusNode:   _fn[1],
//               isNavActive: false,      // nav highlight bhi nahi
//               readOnly:    true,       // ← disabled
//               onChanged:   (_) {},     // kuch nahi karta
//               onSubmitted: (_) {},     // kuch nahi karta
//             ),
//           ),
//
//           // Tax
//           Expanded(
//             flex: 2,
//             child: _CellTF(
//               controller:  _taxCtrl,
//               focusNode:   _fn[2],
//               isNavActive: isNavRow && nav.col == 2,
//               prefix:      'Rs',
//               onChanged:   (v) {
//                 final val = double.tryParse(v);
//                 if (val != null && val >= 0)
//                   notifier.updateTax(item.cartId, val);
//               },
//               onSubmitted: (_) => _commitTax(),
//             ),
//           ),
//
//           // Discount
//           Expanded(
//             flex: 2,
//             child: _CellTF(
//               controller:  _disCtrl,
//               focusNode:   _fn[3],
//               isNavActive: isNavRow && nav.col == 3,
//               prefix:      'Rs',
//               onChanged:   (v) {
//                 final val = double.tryParse(v);
//                 if (val != null && val >= 0)
//                   notifier.updateDiscount(item.cartId, val);
//               },
//               onSubmitted: (_) => _commitDis(),
//             ),
//           ),
//
//           // SubTotal (highlighted)
//           Expanded(
//             flex: 2,
//             child: _CellTF(
//               controller:  _subCtrl,
//               focusNode:   _fn[4],
//               isNavActive: isNavRow && nav.col == 4,
//               highlighted: true,
//               onChanged:   (v) {
//                 final val = double.tryParse(v);
//                 if (val != null && val >= 0)
//                   notifier.updateSubTotal(item.cartId, val);
//               },
//               onSubmitted: (_) => _commitSub(),
//             ),
//           ),
//
//           // Delete
//           GestureDetector(
//             onTap: () => notifier.removeFromCart(item.cartId),
//             child: Container(
//               width: 28, height: 28,
//               decoration: BoxDecoration(
//                   color: AppColor.errorLight,
//                   borderRadius: BorderRadius.circular(7)),
//               child: const Icon(Icons.delete_outline, size: 15, color: AppColor.error),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
//
// // ── Cell TextField ────────────────────────────────────────────────
// class _CellTF extends StatefulWidget {
//   final TextEditingController controller;
//   final FocusNode             focusNode;
//   final bool                  isNavActive;
//   final bool                  highlighted;
//   final bool                  readOnly;     // ← NEW: price disable ke liye
//   final String?               prefix;
//   final ValueChanged<String>  onChanged;
//   final ValueChanged<String>  onSubmitted;
//
//   const _CellTF({
//     required this.controller,
//     required this.focusNode,
//     required this.onChanged,
//     required this.onSubmitted,
//     this.isNavActive  = false,
//     this.highlighted  = false,
//     this.readOnly     = false,  // ← default false — baaki sab same rehte hain
//     this.prefix,
//   });
//
//   @override
//   State<_CellTF> createState() => _CellTFState();
// }
//
// class _CellTFState extends State<_CellTF> {
//   @override
//   Widget build(BuildContext context) {
//     // ✅ readOnly ho toh grey color — visually disabled dikhega
//     final Color activeColor = widget.readOnly
//         ? AppColor.grey400
//         : widget.isNavActive
//         ? AppColor.primary
//         : widget.highlighted
//         ? AppColor.primary
//         : AppColor.grey400;
//
//     return Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 3),
//       child: TextField(
//         controller:      widget.controller,
//         focusNode:       widget.focusNode,
//         onChanged:       widget.onChanged,
//         onSubmitted:     widget.onSubmitted,
//         readOnly:        widget.readOnly,   // ← TextField readOnly
//         // ✅ readOnly ho toh keyboard mat kholo
//         keyboardType:    widget.readOnly
//             ? TextInputType.none
//             : const TextInputType.numberWithOptions(decimal: true),
//         inputFormatters: widget.readOnly
//             ? []    // readOnly mein formatter ki zaroorat nahi
//             : [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
//         textAlign:    TextAlign.center,
//         cursorHeight: 14,
//         style: TextStyle(
//           fontSize:   13,
//           fontWeight: widget.highlighted ? FontWeight.w700 : FontWeight.w500,
//           // ✅ readOnly ho toh text bhi grey
//           color: widget.readOnly
//               ? AppColor.textHint
//               : widget.highlighted
//               ? AppColor.primary
//               : AppColor.textPrimary,
//         ),
//         decoration: InputDecoration(
//           prefixText:  widget.prefix != null ? '${widget.prefix} ' : null,
//           prefixStyle: const TextStyle(fontSize: 10, color: AppColor.textHint),
//           isDense:     true,
//           filled:      true,
//           // ✅ readOnly ho toh fill color alag — grey200 (disabled feel)
//           fillColor: widget.readOnly
//               ? AppColor.grey200
//               : widget.isNavActive
//               ? AppColor.primary.withOpacity(0.08)
//               : widget.highlighted
//               ? AppColor.primary.withOpacity(0.07)
//               : AppColor.grey100,
//           contentPadding:
//           const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
//           border:        InputBorder.none,
//           enabledBorder: widget.readOnly
//               ? InputBorder.none   // readOnly mein koi border nahi
//               : widget.isNavActive
//               ? OutlineInputBorder(
//               borderRadius: BorderRadius.circular(6),
//               borderSide: const BorderSide(
//                   color: AppColor.primary, width: 1.2))
//               : InputBorder.none,
//           focusedBorder: widget.readOnly
//               ? InputBorder.none   // readOnly focus border bhi nahi
//               : OutlineInputBorder(
//             borderRadius: BorderRadius.circular(6),
//             borderSide:   BorderSide(color: activeColor, width: 1.4),
//           ),
//         ),
//       ),
//     );
//   }
// }


import 'package:collection/collection.dart';
import 'mobile_cart_card.dart';
import '../../../../../core/widget/responsive.dart';
import '../../../../../core/color/branch_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/color/app_color.dart';
import '../../../permissions/presentation/provider/permissions_provider.dart';
import '../../data/model/sale_invoice_model.dart';
import '../provider/cart_nav_provider.dart';
import '../provider/sale_invoice_provider.dart';

String _fmtNum(double v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);

class CartItemRow extends ConsumerStatefulWidget {
  final CartItem cartItem;
  final int      rowIndex;

  const CartItemRow({
    super.key,
    required this.cartItem,
    required this.rowIndex,
  });

  @override
  ConsumerState<CartItemRow> createState() => _CartItemRowState();
}

class _CartItemRowState extends ConsumerState<CartItemRow> {
  late TextEditingController _qtyCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _taxCtrl;
  late TextEditingController _disCtrl;
  late TextEditingController _subCtrl;
  final _cartScrollCtrl = ScrollController();

  final _fn = List.generate(5, (_) => FocusNode());

  bool _qtyFocused   = false;
  bool _priceFocused = false;
  bool _taxFocused   = false;
  bool _disFocused   = false;
  bool _subFocused   = false;

  // ── Price validation state ─────────────────────────────────
  bool   _priceError    = false; // inline error dikhane ke liye
  String _priceErrorMsg = '';

  int _lastNavRow = -1;
  int _lastNavCol = -1;

  @override
  void initState() {
    super.initState();
    final item = widget.cartItem;
    _qtyCtrl   = TextEditingController(text: _fmtNum(_col0(item)));
    _priceCtrl = TextEditingController(text: _fmtNum(_col1(item)));
    _taxCtrl   = TextEditingController(text: _fmtNum(item.taxAmount));
    _disCtrl   = TextEditingController(text: _fmtNum(item.discountAmount));
    _subCtrl   = TextEditingController(text: _fmtNum(item.subTotal));

    void onFocus(int col, bool hasFocus) {
      switch (col) {
        case 0: setState(() { _qtyFocused   = hasFocus; }); break;
        case 1: setState(() { _priceFocused = hasFocus; }); break;
        case 2: setState(() { _taxFocused   = hasFocus; }); break;
        case 3: setState(() { _disFocused   = hasFocus; }); break;
        case 4: setState(() { _subFocused   = hasFocus; }); break;
      }
      // Price field se focus hat gaya — error clear karo
      if (!hasFocus && col == 1) {
        setState(() {
          _priceError    = false;
          _priceErrorMsg = '';
        });
      }
      if (hasFocus && ref.read(cartNavProvider).isActive) {
        ref.read(cartNavProvider.notifier).jumpTo(widget.rowIndex, col);
      }
    }

    for (int col = 0; col < _fn.length; col++) {
      final c = col;
      _fn[c].addListener(() => onFocus(c, _fn[c].hasFocus));
    }
  }

  @override
  void didUpdateWidget(CartItemRow old) {
    super.didUpdateWidget(old);
    final item = widget.cartItem;

    if (!_qtyFocused) {
      final q = _fmtNum(_col0(item));
      if (_qtyCtrl.text != q) _qtyCtrl.text = q;
    }
    if (!_priceFocused) {
      final p = _fmtNum(_col1(item));
      if (_priceCtrl.text != p) _priceCtrl.text = p;
    }
    if (!_taxFocused) {
      final t = _fmtNum(item.taxAmount);
      if (_taxCtrl.text != t) _taxCtrl.text = t;
    }
    if (!_disFocused) {
      final d = _fmtNum(item.discountAmount);
      if (_disCtrl.text != d) _disCtrl.text = d;
    }
    if (!_subFocused) {
      final s = _fmtNum(item.subTotal);
      if (_subCtrl.text != s) _subCtrl.text = s;
    }
  }

  @override
  void dispose() {
    _qtyCtrl.dispose(); _priceCtrl.dispose(); _taxCtrl.dispose();
    _disCtrl.dispose(); _subCtrl.dispose();
    for (final fn in _fn) { fn.dispose(); }
    _cartScrollCtrl.dispose();
    super.dispose();
  }

  // Column 0: quantity for normal products, purchase price for digital ones.
  double _col0(CartItem i) =>
      i.product.isDigital ? i.purchasePrice : i.quantity;

  // Column 1: sale price, or the auto fee for fee-rule digital lines.
  double _col1(CartItem i) =>
      i.product.usesFeeRule ? i.digitalFee : i.salePrice;

  List<TextEditingController> get _ctrls =>
      [_qtyCtrl, _priceCtrl, _taxCtrl, _disCtrl, _subCtrl];

  void _focusCol(int col) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fn[col].requestFocus();
      final ctrl = _ctrls[col];
      ctrl.selection = TextSelection(
        baseOffset:   0,
        extentOffset: ctrl.text.length,
      );
    });
  }

  // ── Commit handlers ───────────────────────────────────────────

  /// Stock se zyada likha: field mein wapas cart wali value.
  void _showCurrent(
      TextEditingController ctrl, double Function(CartItem) value) {
    final item = ref
        .read(saleInvoiceProvider)
        .cartItems
        .where((i) => i.cartId == widget.cartItem.cartId)
        .firstOrNull;
    if (item == null) return;
    final text = _fmtNum(value(item));
    ctrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _commitQty() {
    final v = double.tryParse(_qtyCtrl.text.trim());
    if (widget.cartItem.product.isDigital) {
      final notifier = ref.read(saleInvoiceProvider.notifier);
      if (v == null || v < 0) {
        _qtyCtrl.text = _fmtNum(widget.cartItem.purchasePrice);
      } else {
        notifier.updatePurchasePrice(widget.cartItem.cartId, v);
      }
      return;
    }
    if (v == null || v <= 0) {
      ref.read(saleInvoiceProvider.notifier)
          .removeFromCart(widget.cartItem.cartId);
    } else {
      ref.read(saleInvoiceProvider.notifier)
          .updateQuantity(widget.cartItem.cartId, v);
    }
  }

  // ── Price commit — Enter ya focus-out pe ──────────────────────
  void _commitPrice() {
    final v         = double.tryParse(_priceCtrl.text.trim());
    final costPrice = widget.cartItem.product.costPrice;

    if (v == null || v < 0) {
      // Invalid — original pe reset
      _priceCtrl.text = _fmtNum(widget.cartItem.salePrice);
      setState(() { _priceError = false; _priceErrorMsg = ''; });
      return;
    }

    if (v < costPrice) {
      // Below cost — reject, reset, error dikhao
      _priceCtrl.text = _fmtNum(widget.cartItem.salePrice);
      setState(() {
        _priceError    = true;
        _priceErrorMsg = 'Purchase price se kam nahi ho sakta';
      });
      return;
    }

    // Valid price
    setState(() { _priceError = false; _priceErrorMsg = ''; });
    ref.read(saleInvoiceProvider.notifier)
        .updateSalePrice(widget.cartItem.cartId, v);
  }

  void _commitTax() {
    final v = double.tryParse(_taxCtrl.text.trim());
    if (v != null && v >= 0) {
      ref.read(saleInvoiceProvider.notifier).updateTax(widget.cartItem.cartId, v);
    } else {
      _taxCtrl.text = _fmtNum(widget.cartItem.taxAmount);
    }
  }

  void _commitDis() {
    final v = double.tryParse(_disCtrl.text.trim());
    if (v != null && v >= 0) {
      ref.read(saleInvoiceProvider.notifier).updateDiscount(widget.cartItem.cartId, v);
    } else {
      _disCtrl.text = _fmtNum(widget.cartItem.discountAmount);
    }
  }

  void _commitSub() {
    final v = double.tryParse(_subCtrl.text.trim());
    if (v != null && v >= 0) {
      ref.read(saleInvoiceProvider.notifier).updateSubTotal(widget.cartItem.cartId, v);
    } else {
      _subCtrl.text = _fmtNum(widget.cartItem.subTotal);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifier  = ref.read(saleInvoiceProvider.notifier);
    final item      = widget.cartItem;
    final nav       = ref.watch(cartNavProvider);
    final costPrice = item.product.costPrice;
    final feeLine   = item.product.usesFeeRule;

    final isNavRow = nav.isActive && nav.row == widget.rowIndex;

    if (isNavRow &&
        (nav.row != _lastNavRow || nav.col != _lastNavCol)) {
      _lastNavRow = nav.row;
      _lastNavCol = nav.col;
      _focusCol(nav.col);
    }

    final Widget field0 = _CellTF(
              controller:  _qtyCtrl,
              focusNode:   _fn[0],
              isNavActive: isNavRow && nav.col == 0,
              prefix: item.product.isDigital ? 'Rs' : null,
              onChanged: (v) {
                final val = double.tryParse(v);
                if (item.product.isDigital) {
                  if (val != null && val >= 0) {
                    notifier.updatePurchasePrice(item.cartId, val);
                  }
                  return;
                }
                // ✅ Live update — onChanged mein hi update karo
                if (val != null && val > 0 &&
                    !notifier.updateQuantity(item.cartId, val)) {
                  _showCurrent(_qtyCtrl, (i) => i.quantity);
                }
              },
              onSubmitted: (_) => _commitQty(),
            );

    final Widget field1 = _CellTF(
              controller:   _priceCtrl,
              focusNode:    _fn[1],
              isNavActive:  isNavRow && nav.col == 1,
              readOnly:     feeLine,
              prefix:       feeLine ? 'Rs' : null,
              hasError:     _priceError,
              errorMessage: _priceErrorMsg,
              onChanged: (v) {
                final val = double.tryParse(v);
                if (val == null) return;
                if (val < costPrice) {
                  // ── Below cost: error dikhao, provider update mat karo
                  setState(() {
                    _priceError    = true;
                    _priceErrorMsg = 'Purchase price se kam nahi ho sakta';
                  });
                } else {
                  // ── Valid: live total update + error clear
                  setState(() { _priceError = false; _priceErrorMsg = ''; });
                  notifier.updateSalePrice(item.cartId, val);
                }
              },
              onSubmitted: (_) => _commitPrice(),
            );

    final Widget field2 = _CellTF(
              controller:  _taxCtrl,
              focusNode:   _fn[2],
              isNavActive: isNavRow && nav.col == 2,
              prefix:      'Rs',
              onChanged:   (v) {
                final val = double.tryParse(v);
                if (val != null && val >= 0)
                  notifier.updateTax(item.cartId, val);
              },
              onSubmitted: (_) => _commitTax(),
            );

    final Widget field3 = _CellTF(
              controller:  _disCtrl,
              focusNode:   _fn[3],
              isNavActive: isNavRow && nav.col == 3,
              prefix:      'Rs',
              // Discount ki permission na ho to field band
              readOnly:    !ref.watch(canDiscountProvider('sale_invoice')),
              onChanged:   (v) {
                final val = double.tryParse(v);
                if (val != null && val >= 0)
                  notifier.updateDiscount(item.cartId, val);
              },
              onSubmitted: (_) => _commitDis(),
            );

    final Widget field4 = _CellTF(
              controller:  _subCtrl,
              focusNode:   _fn[4],
              isNavActive: isNavRow && nav.col == 4,
              highlighted: true,
              readOnly:    feeLine,
              onChanged:   (v) {
                final val = double.tryParse(v);
                if (val != null && val >= 0 &&
                    !notifier.updateSubTotal(item.cartId, val)) {
                  _showCurrent(_subCtrl, (i) => i.subTotal);
                }
              },
              onSubmitted: (_) => _commitSub(),
            );

    if (context.isMobileWidth) {
      return MobileCartCard(
        name: item.product.name,
        sku: item.product.sku,
        borderColor: isNavRow ? BranchColor.navy : AppColor.grey200,
        onDelete: () => notifier.removeFromCart(item.cartId),
        fields: [
          (item.product.usesFeeRule ? 'Amount' : item.product.isDigital ? 'Purchase' : 'Qty', field0),
          (feeLine ? 'Fee (Profit)' : 'Price', field1),
          if (!feeLine) ('Tax (Rs)', field2),
          ('Dis (Rs)', field3),
          ('Sub Total', field4),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isNavRow ? BranchColor.navy.withOpacity(0.05) : AppColor.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isNavRow ? BranchColor.navy : AppColor.grey200,
          width: isNavRow ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // # number
          Expanded(
            flex: 1,
            child: Padding(
              padding: const EdgeInsets.only(top: 11),
              child: Text(
                '${widget.rowIndex + 1}',
                textAlign: TextAlign.start,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColor.textPrimary,
                ),
              ),
            ),
          ),

          // Product Name + SKU
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.product.name,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600,
                          color: AppColor.textPrimary),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(item.product.sku,
                      style: const TextStyle(fontSize: 10, color: AppColor.textHint)),
                ],
              ),
            ),
          ),

          // Qty
          Expanded(
            flex: 2,
            child: field0,
          ),

          // ── Price — editable, inline validation ───────────────
          Expanded(
            flex: 2,
            child: field1,
          ),

          // Tax (hidden for fee-rule digital lines)
          if (!feeLine) Expanded(
            flex: 2,
            child: field2,
          ),

          // Discount
          Expanded(
            flex: 2,
            child: field3,
          ),

          // SubTotal (highlighted)
          Expanded(
            flex: 2,
            child: field4,
          ),

          // Delete
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: GestureDetector(
              onTap: () => notifier.removeFromCart(item.cartId),
              child: Container(
                width: 28, height: 28,
                decoration: BoxDecoration(
                    color: AppColor.errorLight,
                    borderRadius: BorderRadius.circular(7)),
                child: const Icon(Icons.delete_outline, size: 15, color: AppColor.error),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Cell TextField ─────────────────────────────────────────────────
class _CellTF extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode             focusNode;
  final bool                  isNavActive;
  final bool                  highlighted;
  final bool                  readOnly;
  final bool                  hasError;      // ← inline error state
  final String                errorMessage;  // ← error text (purchase price mat dikhao)
  final String?               prefix;
  final ValueChanged<String>  onChanged;
  final ValueChanged<String>  onSubmitted;

  const _CellTF({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    this.isNavActive  = false,
    this.highlighted  = false,
    this.readOnly     = false,
    this.hasError     = false,
    this.errorMessage = '',
    this.prefix,
  });

  @override
  State<_CellTF> createState() => _CellTFState();
}

class _CellTFState extends State<_CellTF> {
  @override
  Widget build(BuildContext context) {
    final Color activeColor = widget.hasError
        ? AppColor.error
        : widget.readOnly
        ? AppColor.grey400
        : widget.isNavActive
        ? BranchColor.navy
        : widget.highlighted
        ? BranchColor.navy
        : AppColor.grey400;

    final Color fillColor = widget.hasError
        ? AppColor.error.withOpacity(0.06)
        : widget.readOnly
        ? AppColor.grey200
        : widget.isNavActive
        ? BranchColor.navy.withOpacity(0.08)
        : widget.highlighted
        ? BranchColor.navy.withOpacity(0.07)
        : AppColor.grey100;

    final Color textColor = widget.hasError
        ? AppColor.error
        : widget.readOnly
        ? AppColor.textHint
        : widget.highlighted
        ? BranchColor.navy
        : AppColor.textPrimary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller:      widget.controller,
            focusNode:       widget.focusNode,
            onChanged:       widget.onChanged,
            onSubmitted:     widget.onSubmitted,
            readOnly:        widget.readOnly,
            keyboardType:    widget.readOnly
                ? TextInputType.none
                : const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: widget.readOnly
                ? []
                : [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
            textAlign:    TextAlign.center,
            cursorHeight: 14,
            style: TextStyle(
              fontSize:   13,
              fontWeight: widget.highlighted ? FontWeight.w700 : FontWeight.w500,
              color:      textColor,
            ),
            decoration: InputDecoration(
              prefixText:  widget.prefix != null ? '${widget.prefix} ' : null,
              prefixStyle: const TextStyle(fontSize: 10, color: AppColor.textHint),
              isDense:     true,
              filled:      true,
              fillColor:   fillColor,
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
              border:        InputBorder.none,
              enabledBorder: widget.hasError
                  ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: const BorderSide(color: AppColor.error, width: 1.4))
                  : widget.readOnly
                  ? InputBorder.none
                  : widget.isNavActive
                  ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: const BorderSide(
                      color: BranchColor.navy, width: 1.2))
                  : InputBorder.none,
              focusedBorder: widget.hasError
                  ? OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: const BorderSide(color: AppColor.error, width: 1.6))
                  : widget.readOnly
                  ? InputBorder.none
                  : OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide:   BorderSide(color: activeColor, width: 1.4),
              ),
            ),
          ),

          // ── Inline error text — sirf error hone pe dikhao ──────
          if (widget.hasError && widget.errorMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 2),
              child: Text(
                widget.errorMessage,
                style: const TextStyle(
                  fontSize:  9,
                  color:     AppColor.error,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }
}