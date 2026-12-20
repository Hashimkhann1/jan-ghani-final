// import 'package:dropdown_search/dropdown_search.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:intl/intl.dart';
// import 'package:jan_ghani_final/features/branch/customer/data/model/customer_model.dart';
// import 'package:jan_ghani_final/features/branch/customer/presentation/provider/customer_provider.dart';
// import 'package:jan_ghani_final/features/branch/sale_invoice/presentation/widget/sale_type_dropdown.dart';
// import '../../../../../core/color/app_color.dart';
// import '../../data/model/sale_invoice_model.dart';
// import '../../data/model/sale_return_model.dart';
// import '../provider/sale_invoice_provider.dart';
// import '../provider/sale_return_provider.dart';
// import '../screen/payment_dialog.dart';
// import '../screen/return_payment_dialog.dart';
// import '../screen/sale_invoice_screen.dart' show payNowTriggerProvider, posCustomerFocusProvider, customerDropdownKeyProvider, saleTypeFocusProvider;
// import 'cart_row_widget.dart';
// import 'cart_summary_widget.dart';
// import 'cart_table_header_widget.dart';
// import 'disable_text_field_widget.dart';
//
// String _fmtD(double v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);
//
// class CartPanel extends ConsumerStatefulWidget {
//   const CartPanel({super.key});
//
//   @override
//   ConsumerState<CartPanel> createState() => _CartPanelState();
// }
//
// class _CartPanelState extends ConsumerState<CartPanel> {
//   final _cartScrollCtrl = ScrollController();
//   int _lastCartLength = 0;
//
//   @override
//   void dispose() {
//     _cartScrollCtrl.dispose();
//     super.dispose();
//   }
//
//   void _scrollToBottom() {
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (_cartScrollCtrl.hasClients) {
//         _cartScrollCtrl.animateTo(
//           _cartScrollCtrl.position.maxScrollExtent,
//           duration: const Duration(milliseconds: 300),
//           curve: Curves.easeOut,
//         );
//       }
//     });
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final state    = ref.watch(saleInvoiceProvider);
//     final isReturn = state.saleType == SaleType.saleReturn;
//
//     if (state.cartItems.length > _lastCartLength) {
//       _scrollToBottom();
//     }
//     _lastCartLength = state.cartItems.length;
//
//     // ── F2 shortcut — Pay Now trigger ─────────────────────────
//     ref.listen<bool>(payNowTriggerProvider, (_, trigger) {
//       if (trigger) {
//         ref.read(payNowTriggerProvider.notifier).state = false;
//         if (state.cartItems.isNotEmpty && !isReturn) {
//           showPaymentDialog(context, ref);
//         }
//       }
//     });
//
//     // ── Error listener ────────────────────────────────────────
//     ref.listen<SaleInvoiceState>(saleInvoiceProvider, (prev, next) {
//       if (next.errorMessage != null && next.errorMessage != prev?.errorMessage) {
//         ScaffoldMessenger.of(context).showSnackBar(SnackBar(
//           content: Text(next.errorMessage!, style: const TextStyle(fontSize: 14)),
//           backgroundColor: AppColor.error,
//           behavior:        SnackBarBehavior.floating,
//           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
//           action: SnackBarAction(
//             label:     'OK',
//             textColor: Colors.white,
//             onPressed: () => ref.read(saleInvoiceProvider.notifier).clearError(),
//           ),
//         ));
//       }
//     });
//
//     ref.listen<SaleReturnState>(saleReturnProvider, (prev, next) {
//       if (next.errorMessage != null && next.errorMessage != prev?.errorMessage) {
//         ScaffoldMessenger.of(context).showSnackBar(SnackBar(
//           content: Text(next.errorMessage!, style: const TextStyle(fontSize: 14)),
//           backgroundColor: AppColor.error,
//           behavior:        SnackBarBehavior.floating,
//           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
//           action: SnackBarAction(
//             label: 'OK',
//             textColor: Colors.white,
//             onPressed: () => ref.read(saleReturnProvider.notifier).clearError(),
//           ),
//         ));
//       }
//     });
//
//     return Container(
//       color: AppColor.background,
//       child: Column(children: [
//         const InvoiceHeaderWidget(),
//         Expanded(
//           child: isReturn
//               ? const _ReturnBody()
//               : (state.cartItems.isEmpty
//               ? const _EmptyCart()
//               : Column(
//             children: [
//               const CartTableHeader(),
//               Expanded(
//                 child: ListView.separated(
//                   padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//                   itemCount: state.cartItems.length,
//                   controller: _cartScrollCtrl,
//                   separatorBuilder: (_, __) => const SizedBox(height: 5),
//                   itemBuilder: (context, index) =>
//                       CartItemRow(cartItem: state.cartItems[index], rowIndex: index),
//                 ),
//               ),
//             ],
//           )),
//         ),
//         isReturn ? const _ReturnSummary() : const CartSummaryWidget(),
//       ]),
//     );
//   }
// }
//
// // ── Invoice Header ────────────────────────────────────────────────
// class InvoiceHeaderWidget extends ConsumerWidget {
//   const InvoiceHeaderWidget({super.key});
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final state          = ref.watch(saleInvoiceProvider);
//     final notifier       = ref.read(saleInvoiceProvider.notifier);
//     final returnState    = ref.watch(saleReturnProvider);
//     final returnNotifier = ref.read(saleReturnProvider.notifier);
//     final isReturn       = state.saleType == SaleType.saleReturn;
//     final customers      = ref.watch(customerProvider).allCustomers
//         .where((c) => c.deletedAt == null && c.isActive)
//         .toList();
//     final dateFmt = DateFormat('dd-MM-yyyy');
//
//     return Container(
//       padding: const EdgeInsets.all(14),
//       decoration: const BoxDecoration(
//         color:  AppColor.white,
//         border: Border(bottom: BorderSide(color: AppColor.grey200)),
//       ),
//       child: Column(children: [
//         // ── Row 1: Invoice No + Date ───────────────────────────
//         Row(children: [
//           Expanded(
//             flex: 2,
//             child: DisabledTextField(
//               label: isReturn ? 'Return No' : 'Invoice No',
//               value: isReturn ? returnState.returnNo : state.invoiceNo,
//               icon:  isReturn ? Icons.assignment_return_outlined : Icons.receipt_outlined,
//             ),
//           ),
//           const SizedBox(width: 10),
//           Expanded(
//             flex: 2,
//             child: DisabledTextField(
//               label: 'Date',
//               value: dateFmt.format(isReturn ? returnState.date : state.date),
//               icon:  Icons.calendar_today_outlined,
//             ),
//           ),
//         ]),
//         const SizedBox(height: 10),
//
//         // ── Row 2: Type + Customer ─────────────────────────────
//         Row(children: [
//           Expanded(
//             flex: 2,
//             child: SaleTypeDropdown(
//               focusNode: ref.read(saleTypeFocusProvider),
//               value: state.saleType,
//               onChanged: (v) { if (v != null) notifier.setSaleType(v); },
//             ),
//           ),
//           const SizedBox(width: 10),
//           Expanded(
//             flex: 4,
//             child: _CustomerDropdown(
//               customers:        customers,
//               selectedCustomer: isReturn ? returnState.selectedCustomer : state.selectedCustomer,
//               isReturn:         isReturn,
//               onSelected:       isReturn
//                   ? (c) => returnNotifier.selectCustomer(c)
//                   : (c) => notifier.selectCustomer(c),
//             ),
//           ),
//           const SizedBox(width: 10),
//           if (!isReturn) ...[
//             Expanded(
//               flex: 3,
//               child: _NoteTextField(
//                 value:     state.notes ?? '',
//                 onChanged: (v) => notifier.setNotes(v),
//               ),
//             ),
//           ],
//
//         ]),
//
//       ]),
//     );
//   }
//
// }
//
// // ── Note TextField ────────────────────────────────────────────────
// class _NoteTextField extends StatefulWidget {
//   final String value;
//   final ValueChanged<String> onChanged;
//
//   const _NoteTextField({required this.value, required this.onChanged});
//
//   @override
//   State<_NoteTextField> createState() => _NoteTextFieldState();
// }
//
// class _NoteTextFieldState extends State<_NoteTextField> {
//   late TextEditingController _ctrl;
//
//   @override
//   void initState() {
//     super.initState();
//     _ctrl = TextEditingController(text: widget.value);
//   }
//
//   @override
//   void didUpdateWidget(_NoteTextField old) {
//     super.didUpdateWidget(old);
//     // Clear cart pe bahar se value reset ho to sync karo
//     if (widget.value != _ctrl.text) {
//       _ctrl.text = widget.value;
//       _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
//     }
//   }
//
//   @override
//   void dispose() {
//     _ctrl.dispose();
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text("Note"),
//         SizedBox(height: 5,),
//         TextField(
//             controller:  _ctrl,
//             onChanged: widget.onChanged,
//             keyboardType: TextInputType.multiline,
//             textInputAction: TextInputAction.newline,
//             style: const TextStyle(fontSize: 13, color: AppColor.textPrimary),
//             decoration: InputDecoration(
//               labelText:  'Invoice note (optional)...',
//               filled:      true,
//               fillColor:   AppColor.grey100,
//             )
//         ),
//       ],
//     );
//   }
// }
//
// // ── Hold Button ───────────────────────────────────────────────────
// class _HoldButton extends StatelessWidget {
//   final bool enabled;
//   final VoidCallback onHold;
//
//   const _HoldButton({required this.enabled, required this.onHold});
//
//   @override
//   Widget build(BuildContext context) => Column(
//     crossAxisAlignment: CrossAxisAlignment.start,
//     children: [
//       const Text(' ', style: TextStyle(fontSize: 10)),
//       const SizedBox(height: 4),
//       SizedBox(
//         width: 76, height: 42,
//         child: ElevatedButton.icon(
//           onPressed: enabled ? onHold : null,
//           icon:  const Icon(Icons.pause_circle_outline_rounded, size: 15),
//           label: const Text('Hold',
//               style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
//           style: ElevatedButton.styleFrom(
//             backgroundColor:         AppColor.warning,
//             foregroundColor:         Colors.white,
//             disabledBackgroundColor: AppColor.grey200,
//             elevation:               0,
//             padding: const EdgeInsets.symmetric(horizontal: 8),
//             shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(8)),
//           ),
//         ),
//       ),
//     ],
//   );
// }
//
// // ── Customer Dropdown ─────────────────────────────────────────────
// class _CustomerDropdown extends ConsumerWidget {
//   final List<CustomerModel>          customers;
//   final CustomerModel?               selectedCustomer;
//   final bool                         isReturn;
//   final ValueChanged<CustomerModel?> onSelected;
//
//   const _CustomerDropdown({
//     required this.customers,
//     required this.selectedCustomer,
//     required this.isReturn,
//     required this.onSelected,
//   });
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final accent        = isReturn ? AppColor.error : AppColor.primary;
//     final customerFocus = ref.watch(posCustomerFocusProvider);
//
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Row(children: [
//           const Text('Customer',
//               style: TextStyle(
//                   fontSize: 12, fontWeight: FontWeight.w600,
//                   color: AppColor.textSecondary)),
//           const Spacer(),
//           Container(
//             padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
//             decoration: BoxDecoration(
//               color:        AppColor.primary.withOpacity(0.07),
//               borderRadius: BorderRadius.circular(4),
//             ),
//             child: const Text('Ctrl+K',
//                 style: TextStyle(
//                     fontSize: 9, color: AppColor.primary,
//                     fontWeight: FontWeight.w600)),
//           ),
//         ]),
//         const SizedBox(height: 5),
//         Focus(
//           focusNode: customerFocus,
//           child: AnimatedContainer(
//             duration: const Duration(milliseconds: 150),
//             decoration: customerFocus.hasFocus ? BoxDecoration(
//               borderRadius: BorderRadius.circular(10),
//               boxShadow: [BoxShadow(
//                 color:      AppColor.primary.withOpacity(0.25),
//                 blurRadius: 0, spreadRadius: 2,
//               )],
//             ) : null,
//             child: DropdownSearch<CustomerModel?>(
//               key:        ref.read(customerDropdownKeyProvider),
//               items:      (filter, _) => [null, ...customers],
//               filterFn:   (c, filter) => c == null
//                   ? 'Walk In'.toLowerCase().contains(filter.toLowerCase())
//                   : c.name.toLowerCase().contains(filter.toLowerCase()),
//               selectedItem: selectedCustomer,
//               compareFn:  (a, b) => (a?.id ?? '') == (b?.id ?? ''),
//               itemAsString: (c) =>
//               c == null ? 'Walk In' : '${c.name} — ${c.code}',
//               onSelected: onSelected,
//               decoratorProps: DropDownDecoratorProps(
//                 decoration: InputDecoration(
//                   hintText:  'Customer (optional)',
//                   hintStyle: const TextStyle(
//                       fontSize: 13, color: AppColor.textHint),
//                   prefixIcon: Icon(Icons.person_outline,
//                       size: 18, color: AppColor.grey500),
//                   filled:    true,
//                   fillColor: isReturn
//                       ? AppColor.error.withOpacity(0.05)
//                       : AppColor.grey100,
//                   contentPadding: const EdgeInsets.symmetric(
//                       horizontal: 8, vertical: 12),
//                   border: const OutlineInputBorder(
//                       borderRadius: BorderRadius.all(Radius.circular(8)),
//                       borderSide:   BorderSide.none),
//                   enabledBorder: OutlineInputBorder(
//                       borderRadius:
//                       const BorderRadius.all(Radius.circular(8)),
//                       borderSide: BorderSide(
//                           color: isReturn ? AppColor.error : AppColor.grey200,
//                           width: isReturn ? 1.2 : 1.0)),
//                   focusedBorder: OutlineInputBorder(
//                       borderRadius:
//                       const BorderRadius.all(Radius.circular(8)),
//                       borderSide:
//                       BorderSide(color: accent, width: 1.5)),
//                 ),
//               ),
//               popupProps: PopupProps.menu(
//                 showSearchBox: true,
//                 searchFieldProps: TextFieldProps(
//                   cursorHeight: 16,
//                   autofocus:   true,
//                   decoration: InputDecoration(
//                     hintText:  'Search customer...',
//                     hintStyle: const TextStyle(fontSize: 14),
//                     prefixIcon: const Icon(Icons.search, size: 20),
//                     filled:    true,
//                     fillColor: AppColor.grey100,
//                     contentPadding: const EdgeInsets.symmetric(
//                         horizontal: 12, vertical: 10),
//                     border:        InputBorder.none,
//                     enabledBorder: InputBorder.none,
//                     focusedBorder: InputBorder.none,
//                   ),
//                   style: const TextStyle(fontSize: 14),
//                 ),
//                 itemBuilder: (ctx, customer, isDisabled, isSelected) {
//                   final balanceColor = customer == null
//                       ? AppColor.textSecondary
//                       : customer.isClear
//                       ? AppColor.textSecondary
//                       : customer.isAdvance
//                       ? AppColor.success
//                       : AppColor.error;
//
//                   return ListTile(
//                     leading: CircleAvatar(
//                       radius:          16,
//                       backgroundColor: accent.withOpacity(0.1),
//                       child: Text(
//                         customer == null
//                             ? 'W'
//                             : customer.name[0].toUpperCase(),
//                         style: TextStyle(
//                             fontSize:   13,
//                             fontWeight: FontWeight.w700,
//                             color:      accent),
//                       ),
//                     ),
//                     title: Text(
//                       customer == null ? 'Walk In' : customer.name,
//                       style: TextStyle(
//                           fontSize:   14,
//                           fontWeight: isSelected
//                               ? FontWeight.w600
//                               : FontWeight.w400,
//                           color: isSelected
//                               ? accent
//                               : AppColor.textPrimary),
//                     ),
//                     subtitle: customer != null
//                         ? Text(
//                       (customer.address?.isNotEmpty ?? false)
//                           ? customer.address!
//                           : 'No address',
//                       maxLines: 1,
//                       overflow: TextOverflow.ellipsis,
//                       style: const TextStyle(
//                           fontSize: 11, color: AppColor.textSecondary),
//                     )
//                         : null,
//                     trailing: customer == null
//                         ? (isSelected
//                         ? Icon(Icons.check_circle, size: 18, color: accent)
//                         : null)
//                         : Column(
//                       mainAxisSize: MainAxisSize.min,
//                       crossAxisAlignment: CrossAxisAlignment.end,
//                       children: [
//                         Text(
//                           'Rs ${customer.balance.abs().toStringAsFixed(0)}',
//                           style: TextStyle(
//                               fontSize:   12,
//                               fontWeight: FontWeight.w700,
//                               color:      balanceColor),
//                         ),
//                       ],
//                     ),
//                   );
//                 },
//                 fit:         FlexFit.loose,
//                 constraints: const BoxConstraints(maxHeight: 300),
//               ),
//             ),
//           ),
//         ),
//       ],
//     );
//   }
// }
// // ── Return Body ───────────────────────────────────────────────────
// class _ReturnBody extends ConsumerWidget {
//   const _ReturnBody();
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final returnState = ref.watch(saleReturnProvider);
//     if (returnState.cartItems.isEmpty) return const _EmptyReturn();
//
//     return Column(children: [
//       Container(
//         margin:  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//         padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
//         decoration: BoxDecoration(
//           color:        AppColor.error.withOpacity(0.08),
//           borderRadius: BorderRadius.circular(8),
//         ),
//         child: const Row(children: [
//           Expanded(flex: 3, child: _RH(text: 'Product', left: true)),
//           Expanded(flex: 2, child: _RH(text: 'Qty')),
//           Expanded(flex: 2, child: _RH(text: 'Price')),
//           Expanded(flex: 2, child: _RH(text: 'Dis (Rs)')),
//           Expanded(flex: 2, child: _RH(text: 'Subtotal')),
//           SizedBox(width: 32),
//         ]),
//       ),
//       Expanded(
//         child: ListView.separated(
//           padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
//           itemCount: returnState.cartItems.length,
//           separatorBuilder: (_, __) => const SizedBox(height: 5),
//           itemBuilder: (_, i) =>
//               _ReturnItemRow(item: returnState.cartItems[i]),
//         ),
//       ),
//     ]);
//   }
// }
//
// // ── Return Summary ────────────────────────────────────────────────
// class _ReturnSummary extends ConsumerWidget {
//   const _ReturnSummary();
//
//   @override
//   Widget build(BuildContext context, WidgetRef ref) {
//     final returnState = ref.watch(saleReturnProvider);
//     final notifier    = ref.read(saleReturnProvider.notifier);
//
//     return Container(
//       padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
//       decoration: const BoxDecoration(
//         color:  AppColor.white,
//         border: Border(top: BorderSide(color: AppColor.grey200)),
//       ),
//       child: Column(children: [
//         _RSR(label: 'Items', value: '${returnState.totalItems}', isCount: true),
//         const SizedBox(height: 5),
//         _RSR(label: 'Sub Total',      value: _fmt(returnState.totalBeforeTax)),
//         _RSR(label: 'Total Discount', value: '-${_fmt(returnState.totalDiscount)}',
//             color: AppColor.success),
//         const Divider(color: AppColor.grey200, height: 14),
//         Row(
//           mainAxisAlignment: MainAxisAlignment.spaceBetween,
//           children: [
//             const Text('Grand Total',
//                 style: TextStyle(
//                     fontSize:   16,
//                     fontWeight: FontWeight.w800,
//                     color:      AppColor.error)),
//             Text('Rs ${_fmt(returnState.grandTotal)}',
//                 style: const TextStyle(
//                     fontSize:      18,
//                     fontWeight:    FontWeight.w900,
//                     color:         AppColor.error,
//                     letterSpacing: -0.5)),
//           ],
//         ),
//         const SizedBox(height: 14),
//         Row(children: [
//           SizedBox(
//             width: 90,
//             child: OutlinedButton.icon(
//               onPressed: returnState.cartItems.isEmpty
//                   ? null
//                   : notifier.clearCart,
//               icon:  const Icon(Icons.clear_all, size: 16),
//               label: const Text('Clear',
//                   style: TextStyle(
//                       fontSize: 13, fontWeight: FontWeight.w600)),
//               style: OutlinedButton.styleFrom(
//                 foregroundColor: AppColor.error,
//                 side: const BorderSide(color: AppColor.error),
//                 padding: const EdgeInsets.symmetric(
//                     horizontal: 8, vertical: 12),
//                 shape: RoundedRectangleBorder(
//                     borderRadius: BorderRadius.circular(10)),
//               ),
//             ),
//           ),
//           const SizedBox(width: 10),
//           Expanded(
//             child: ElevatedButton.icon(
//               onPressed: returnState.cartItems.isEmpty
//                   ? null
//                   : () => showReturnPaymentDialog(context, ref),
//               icon:  const Icon(Icons.payments_outlined, size: 18),
//               label: const Text('Refund Now',
//                   style: TextStyle(
//                       fontSize: 15, fontWeight: FontWeight.w700)),
//               style: ElevatedButton.styleFrom(
//                 backgroundColor:         AppColor.error,
//                 foregroundColor:         Colors.white,
//                 disabledBackgroundColor: AppColor.grey300,
//                 padding: const EdgeInsets.symmetric(vertical: 14),
//                 shape: RoundedRectangleBorder(
//                     borderRadius: BorderRadius.circular(10)),
//                 elevation: 0,
//               ),
//             ),
//           ),
//         ]),
//       ]),
//     );
//   }
//
//   static String _fmt(double v) => v
//       .toStringAsFixed(2)
//       .replaceAllMapped(
//       RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
// }
//
// // ── Return Item Row ───────────────────────────────────────────────
// // ── Return Item Row ───────────────────────────────────────────────
// class _ReturnItemRow extends ConsumerStatefulWidget {
//   final ReturnCartItem item;
//   const _ReturnItemRow({required this.item});
//
//   @override
//   ConsumerState<_ReturnItemRow> createState() => _ReturnItemRowState();
// }
//
// class _ReturnItemRowState extends ConsumerState<_ReturnItemRow> {
//   late TextEditingController _qtyCtrl;
//   late TextEditingController _priceCtrl;
//   late TextEditingController _disCtrl;
//   late TextEditingController _subCtrl;
//   bool _qtyFocused = false;
//   bool _disFocused = false; // ✅ NEW — discount ke liye focus guard
//   bool _subFocused = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _qtyCtrl   = TextEditingController(text: _fmt(widget.item.quantity));
//     _priceCtrl = TextEditingController(text: _fmtD(widget.item.returnPrice));
//     _disCtrl   = TextEditingController(text: _fmtD(widget.item.discountAmount));
//     _subCtrl   = TextEditingController(text: _fmtD(widget.item.subTotal));
//   }
//
//   @override
//   void didUpdateWidget(_ReturnItemRow old) {
//     super.didUpdateWidget(old);
//     if (!_qtyFocused) {
//       final q = _fmt(widget.item.quantity);
//       if (_qtyCtrl.text != q) _qtyCtrl.text = q;
//     }
//     final p = _fmtD(widget.item.returnPrice);
//     if (_priceCtrl.text != p) _priceCtrl.text = p;
//     // ✅ FIX — discount ab focus mein hone par overwrite nahi hoga
//     if (!_disFocused) {
//       final d = _fmtD(widget.item.discountAmount);
//       if (_disCtrl.text != d) _disCtrl.text = d;
//     }
//     if (!_subFocused) {
//       final s = _fmtD(widget.item.subTotal);
//       if (_subCtrl.text != s) _subCtrl.text = s;
//     }
//   }
//
//   @override
//   void dispose() {
//     _qtyCtrl.dispose();
//     _priceCtrl.dispose();
//     _disCtrl.dispose();
//     _subCtrl.dispose();
//     super.dispose();
//   }
//
//   String _fmt(double q) =>
//       q % 1 == 0 ? q.toInt().toString() : q.toStringAsFixed(2);
//
//   @override
//   Widget build(BuildContext context) {
//     final item     = widget.item;
//     final notifier = ref.read(saleReturnProvider.notifier);
//
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
//       decoration: BoxDecoration(
//         color:        AppColor.white,
//         borderRadius: BorderRadius.circular(10),
//         border:       Border.all(color: AppColor.grey200),
//       ),
//       child: Row(children: [
//         Expanded(
//           flex: 3,
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Text(item.product.name,
//                   style: const TextStyle(
//                       fontSize:   13,
//                       fontWeight: FontWeight.w600,
//                       color:      AppColor.textPrimary),
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis),
//               Text(item.product.sku,
//                   style: const TextStyle(
//                       fontSize: 10, color: AppColor.textHint)),
//             ],
//           ),
//         ),
//         Expanded(flex: 2, child: _RTF(
//           controller:    _qtyCtrl,
//           color:         AppColor.error,
//           onFocusChange: (f) => _qtyFocused = f,
//           onChanged:     (v) {
//             final val = double.tryParse(v);
//             if (val != null && val > 0)
//               notifier.updateQuantity(item.cartId, val);
//           },
//           onSubmitted: (_) {
//             final val = double.tryParse(_qtyCtrl.text.trim());
//             if (val != null && val > 0)
//               notifier.updateQuantity(item.cartId, val);
//             else
//               _qtyCtrl.text = _fmt(item.quantity);
//           },
//         )),
//         Expanded(flex: 2, child: _RTF(
//           controller:    _priceCtrl,
//           onFocusChange: (_) {},
//           onChanged: (v) {
//             final val = double.tryParse(v);
//             if (val != null && val >= 0)
//               notifier.updateReturnPrice(item.cartId, val);
//           },
//           onSubmitted: (_) {
//             final val = double.tryParse(_priceCtrl.text.trim());
//             if (val == null)
//               _priceCtrl.text = item.returnPrice.toStringAsFixed(0);
//           },
//         )),
//         // ✅ FIX — focus guard added + auto-select-all on focus (neeche _RTF mein)
//         Expanded(flex: 2, child: _RTF(
//           controller:    _disCtrl,
//           prefix:        'Rs',
//           onFocusChange: (f) => _disFocused = f,
//           onChanged: (v) {
//             final val = double.tryParse(v);
//             if (val != null && val >= 0)
//               notifier.updateDiscount(item.cartId, val);
//           },
//           onSubmitted: (_) {
//             final val = double.tryParse(_disCtrl.text.trim());
//             if (val == null || val < 0) {
//               _disCtrl.text = item.discountAmount.toStringAsFixed(0);
//             } else {
//               notifier.updateDiscount(item.cartId, val);
//             }
//           },
//         )),
//         Expanded(flex: 2, child: _RTF(
//           controller:    _subCtrl,
//           prefix:        'Rs',
//           color:         AppColor.error,
//           onFocusChange: (f) => _subFocused = f,
//           onChanged: (v) {
//             final val = double.tryParse(v);
//             if (val != null && val >= 0)
//               notifier.updateSubTotal(item.cartId, val);
//           },
//           onSubmitted: (_) {
//             final val = double.tryParse(_subCtrl.text.trim());
//             if (val == null || val < 0) {
//               _subCtrl.text = _fmtD(item.subTotal);
//             } else {
//               notifier.updateSubTotal(item.cartId, val);
//             }
//           },
//         )),
//         GestureDetector(
//           onTap: () => notifier.removeFromCart(item.cartId),
//           child: Container(
//             width: 28, height: 28,
//             decoration: BoxDecoration(
//                 color:        AppColor.errorLight,
//                 borderRadius: BorderRadius.circular(7)),
//             child: const Icon(Icons.delete_outline,
//                 size: 15, color: AppColor.error),
//           ),
//         ),
//       ]),
//     );
//   }
// }
//
// // ── Return Text Field ─────────────────────────────────────────────
// class _RTF extends StatefulWidget {
//   final TextEditingController controller;
//   final ValueChanged<bool>    onFocusChange;
//   final ValueChanged<String>  onSubmitted;
//   final ValueChanged<String>? onChanged;
//   final String?               prefix;
//   final Color                 color;
//
//   const _RTF({
//     required this.controller,
//     required this.onFocusChange,
//     required this.onSubmitted,
//     this.onChanged,
//     this.prefix,
//     this.color = AppColor.textPrimary,
//   });
//
//   @override
//   State<_RTF> createState() => _RTFState();
// }
//
// class _RTFState extends State<_RTF> {
//   late FocusNode _focus;
//
//   @override
//   void initState() {
//     super.initState();
//     _focus = FocusNode()
//       ..addListener(() {
//         widget.onFocusChange(_focus.hasFocus);
//         // ✅ FIX — focus milte hi poora text select ho jaye
//         // (varna default "0" ke sath number jud kar galat value banti thi)
//         if (_focus.hasFocus) {
//           widget.controller.selection = TextSelection(
//             baseOffset:   0,
//             extentOffset: widget.controller.text.length,
//           );
//         }
//       });
//   }
//
//   @override
//   void dispose() { _focus.dispose(); super.dispose(); }
//
//   @override
//   Widget build(BuildContext context) => Padding(
//     padding: const EdgeInsets.symmetric(horizontal: 3),
//     child: TextField(
//       controller:   widget.controller,
//       focusNode:    _focus,
//       onSubmitted:  widget.onSubmitted,
//       onChanged:    widget.onChanged,
//       keyboardType: const TextInputType.numberWithOptions(decimal: true),
//       inputFormatters: [
//         FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))
//       ],
//       textAlign:    TextAlign.center,
//       cursorHeight: 14,
//       style: TextStyle(
//           fontSize:   13,
//           fontWeight: FontWeight.w700,
//           color:      widget.color),
//       decoration: InputDecoration(
//         prefixText:  widget.prefix != null ? '${widget.prefix} ' : null,
//         prefixStyle: const TextStyle(fontSize: 10, color: AppColor.textHint),
//         isDense:     true,
//         filled:      true,
//         fillColor:   AppColor.error.withOpacity(0.05),
//         contentPadding: const EdgeInsets.symmetric(
//             horizontal: 6, vertical: 11),
//         border:        InputBorder.none,
//         enabledBorder: InputBorder.none,
//         focusedBorder: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(6),
//           borderSide:   const BorderSide(color: AppColor.error, width: 1.2),
//         ),
//       ),
//     ),
//   );
// }
//
//
// // ── Small Helpers ─────────────────────────────────────────────────
// class _RH extends StatelessWidget {
//   final String text;
//   final bool   left;
//   const _RH({required this.text, this.left = false});
//
//   @override
//   Widget build(BuildContext context) => Text(text,
//       style: const TextStyle(
//           fontSize:      11,
//           fontWeight:    FontWeight.w700,
//           color:         AppColor.error,
//           letterSpacing: 0.3),
//       textAlign: left ? TextAlign.left : TextAlign.center);
// }
//
// class _RSR extends StatelessWidget {
//   final String label, value;
//   final bool   isCount;
//   final Color? color;
//   const _RSR(
//       {required this.label, required this.value,
//         this.isCount = false, this.color});
//
//   @override
//   Widget build(BuildContext context) => Padding(
//     padding: const EdgeInsets.symmetric(vertical: 2),
//     child: Row(
//       mainAxisAlignment: MainAxisAlignment.spaceBetween,
//       children: [
//         Text(label,
//             style: const TextStyle(
//                 fontSize: 13, color: AppColor.textSecondary)),
//         Text(value,
//             style: TextStyle(
//                 fontSize:   13,
//                 fontWeight: FontWeight.w600,
//                 color:      color ?? AppColor.textPrimary)),
//       ],
//     ),
//   );
// }
//
// // ── Empty States ──────────────────────────────────────────────────
// class _EmptyCart extends StatelessWidget {
//   const _EmptyCart();
//
//   @override
//   Widget build(BuildContext context) => Center(
//     child: Column(
//       mainAxisAlignment: MainAxisAlignment.center,
//       children: [
//         Container(
//           padding: const EdgeInsets.all(24),
//           decoration: BoxDecoration(
//               color: AppColor.primary.withOpacity(0.06),
//               shape: BoxShape.circle),
//           child: const Icon(Icons.shopping_cart_outlined,
//               size: 48, color: AppColor.primary),
//         ),
//         const SizedBox(height: 14),
//         const Text('Cart is empty',
//             style: TextStyle(
//                 fontSize:   16,
//                 fontWeight: FontWeight.w600,
//                 color:      AppColor.textSecondary)),
//         const SizedBox(height: 6),
//         const Text('Double tap a product to add it',
//             style: TextStyle(fontSize: 13, color: AppColor.textHint)),
//         const SizedBox(height: 4),
//         const Text('Ya barcode scan karke Enter dabao',
//             style: TextStyle(fontSize: 12, color: AppColor.textHint)),
//       ],
//     ),
//   );
// }
//
// class _EmptyReturn extends StatelessWidget {
//   const _EmptyReturn();
//
//   @override
//   Widget build(BuildContext context) => Center(
//     child: Column(
//       mainAxisAlignment: MainAxisAlignment.center,
//       children: [
//         Container(
//           padding: const EdgeInsets.all(24),
//           decoration: BoxDecoration(
//               color: AppColor.error.withOpacity(0.06),
//               shape: BoxShape.circle),
//           child: const Icon(Icons.assignment_return_outlined,
//               size: 48, color: AppColor.error),
//         ),
//         const SizedBox(height: 14),
//         const Text('Return cart empty hai',
//             style: TextStyle(
//                 fontSize:   16,
//                 fontWeight: FontWeight.w600,
//                 color:      AppColor.textSecondary)),
//         const SizedBox(height: 6),
//         const Text('Double tap product to add to return',
//             style: TextStyle(fontSize: 13, color: AppColor.textHint)),
//       ],
//     ),
//   );
// }


import 'package:jan_ghani_final/core/widget/app_toast.dart';
import 'mobile_cart_card.dart';
import '../../../../../core/widget/responsive.dart';
import '../../../../../core/color/branch_color.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:jan_ghani_final/features/branch/customer/data/model/customer_model.dart';
import 'package:jan_ghani_final/features/branch/customer/presentation/provider/customer_provider.dart';
import 'package:jan_ghani_final/features/branch/sale_invoice/presentation/widget/sale_type_dropdown.dart';
import '../../../../../core/color/app_color.dart';
import '../../../../../core/widget/app_icon.dart';
import '../../../permissions/presentation/provider/permissions_provider.dart';
import '../../data/model/sale_invoice_model.dart';
import '../../data/model/sale_return_model.dart';
import '../provider/sale_invoice_provider.dart';
import '../provider/sale_return_provider.dart';
import '../screen/payment_dialog.dart';
import '../screen/return_payment_dialog.dart';
import '../screen/sale_invoice_screen.dart' show payNowTriggerProvider, posCustomerFocusProvider, customerDropdownKeyProvider, saleTypeFocusProvider;
import 'cart_row_widget.dart';
import 'cart_summary_widget.dart';
import 'cart_table_header_widget.dart';
import 'disable_text_field_widget.dart';

String _fmtD(double v) => v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);

class CartPanel extends ConsumerStatefulWidget {
  const CartPanel({super.key});

  @override
  ConsumerState<CartPanel> createState() => _CartPanelState();
}

class _CartPanelState extends ConsumerState<CartPanel> {
  final _cartScrollCtrl = ScrollController();
  int _lastCartLength = 0;

  @override
  void dispose() {
    _cartScrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_cartScrollCtrl.hasClients) {
        _cartScrollCtrl.animateTo(
          _cartScrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state    = ref.watch(saleInvoiceProvider);
    final isReturn = state.saleType == SaleType.saleReturn;

    if (state.cartItems.length > _lastCartLength) {
      _scrollToBottom();
    }
    _lastCartLength = state.cartItems.length;

    // ── F2 shortcut — Pay Now trigger ─────────────────────────
    ref.listen<bool>(payNowTriggerProvider, (_, trigger) {
      if (trigger) {
        ref.read(payNowTriggerProvider.notifier).state = false;
        if (state.cartItems.isNotEmpty && !isReturn) {
          showPaymentDialog(context, ref);
        }
      }
    });

    // ── Error listener ────────────────────────────────────────
    ref.listen<SaleInvoiceState>(saleInvoiceProvider, (prev, next) {
      if (next.errorMessage != null && next.errorMessage != prev?.errorMessage) {
        AppToast.error(next.errorMessage!, onClose: () => ref.read(saleInvoiceProvider.notifier).clearError());
      }
    });

    ref.listen<SaleReturnState>(saleReturnProvider, (prev, next) {
      if (next.errorMessage != null && next.errorMessage != prev?.errorMessage) {
        AppToast.error(next.errorMessage!, onClose: () => ref.read(saleReturnProvider.notifier).clearError());
      }
    });

    if (context.isMobileWidth) {
      return Container(
        color: AppColor.background,
        child: SingleChildScrollView(
          controller: _cartScrollCtrl,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(children: [
            const InvoiceHeaderWidget(),
            if (isReturn)
              state.cartItems.isEmpty &&
                      ref.watch(saleReturnProvider).cartItems.isEmpty
                  ? const SizedBox(height: 300, child: _EmptyReturn())
                  : const _ReturnBody()
            else if (state.cartItems.isEmpty)
              const SizedBox(height: 300, child: _EmptyCart())
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.all(10),
                itemCount: state.cartItems.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (context, index) => CartItemRow(
                    cartItem: state.cartItems[index], rowIndex: index),
              ),
            isReturn ? const _ReturnSummary() : const CartSummaryWidget(),
          ]),
        ),
      );
    }

    return Container(
      color: AppColor.background,
      child: Column(children: [
        const InvoiceHeaderWidget(),
        Expanded(
          child: isReturn
              ? const _ReturnBody()
              : (state.cartItems.isEmpty
              ? const _EmptyCart()
              : Column(
            children: [
              const CartTableHeader(),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  itemCount: state.cartItems.length,
                  controller: _cartScrollCtrl,
                  separatorBuilder: (_, __) => const SizedBox(height: 5),
                  itemBuilder: (context, index) =>
                      CartItemRow(cartItem: state.cartItems[index], rowIndex: index),
                ),
              ),
            ],
          )),
        ),
        isReturn ? const _ReturnSummary() : const CartSummaryWidget(),
      ]),
    );
  }
}

/// Phone par cart ek hi scroll mein hai, wahan `Expanded` nahi chal sakta.
Widget _expandUnless(bool mobile, Widget child) =>
    mobile ? child : Expanded(child: child);

// ── Invoice Header ────────────────────────────────────────────────
class InvoiceHeaderWidget extends ConsumerWidget {
  const InvoiceHeaderWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state          = ref.watch(saleInvoiceProvider);
    final notifier       = ref.read(saleInvoiceProvider.notifier);
    final returnState    = ref.watch(saleReturnProvider);
    final returnNotifier = ref.read(saleReturnProvider.notifier);
    final isReturn       = state.saleType == SaleType.saleReturn;
    final customers      = ref.watch(customerProvider).allCustomers
        .where((c) => c.deletedAt == null)
        .toList();
    final dateFmt = DateFormat('dd-MM-yyyy');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(
        color:  AppColor.white,
        border: Border(bottom: BorderSide(color: AppColor.grey200)),
      ),
      child: Column(children: [
        // ── Row 1: Invoice No + Date ───────────────────────────
        Row(children: [
          Expanded(
            flex: 2,
            child: DisabledTextField(
              label: isReturn ? 'Return No' : 'Invoice No',
              value: isReturn ? returnState.returnNo : state.invoiceNo,
              icon:  isReturn ? Icons.assignment_return_outlined : Icons.receipt_outlined,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: DisabledTextField(
              label: 'Date',
              value: dateFmt.format(isReturn ? returnState.date : state.date),
              icon:  Icons.calendar_today_outlined,
            ),
          ),
          const SizedBox(width: 10),
          _CashCreditToggle(
            isCredit:  isReturn ? returnState.isCredit : state.isCredit,
            enabled:   isReturn || !state.hasDigital,
            onChanged: isReturn ? returnNotifier.setCredit : notifier.setCredit,
          ),
        ]),
        const SizedBox(height: 10),

        // ── Row 2: Type + Customer ─────────────────────────────
        Row(children: [
          // Permission na ho to Sale Return ka option hi nahi.
          if (isReturn || ref.watch(canProvider('sale_return.view'))) ...[
            Expanded(
              flex: 2,
              child: SaleTypeDropdown(
                focusNode: ref.read(saleTypeFocusProvider),
                value: state.saleType,
                onChanged: (v) { if (v != null) notifier.setSaleType(v); },
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 4,
            child: _CustomerDropdown(
              customers:        customers,
              selectedCustomer: isReturn ? returnState.selectedCustomer : state.selectedCustomer,
              isReturn:         isReturn,
              disabled:         !isReturn && state.hasDigital,
              onSelected:       isReturn
                  ? (c) => returnNotifier.selectCustomer(c)
                  : (c) => notifier.selectCustomer(c),
            ),
          ),
          if (!isReturn && !context.isMobileWidth) ...[
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: _NoteTextField(
                value:     state.notes ?? '',
                onChanged: (v) => notifier.setNotes(v),
              ),
            ),
          ],
        ]),
        if (!isReturn && context.isMobileWidth) ...[
          const SizedBox(height: 10),
          _NoteTextField(
            value:     state.notes ?? '',
            onChanged: (v) => notifier.setNotes(v),
          ),
        ],
      ]),
    );
  }
}

const double _kFieldHeight = 44;

const TextStyle _kFieldLabelStyle = TextStyle(
    fontSize: 11, fontWeight: FontWeight.w600, color: AppColor.textSecondary);

InputDecoration _fieldDecoration({
  required String   hint,
  required IconData icon,
  Color?            fill,
  Color?            borderColor,
  Color?            focusColor,
}) {
  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide:   BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText:  hint,
    hintStyle: const TextStyle(fontSize: 13, color: AppColor.textHint),
    prefixIcon: Icon(icon, size: 18, color: AppColor.grey500),
    filled:     true,
    fillColor:  fill ?? AppColor.grey100,
    isDense:    true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border:        border(borderColor ?? AppColor.grey200, 1),
    enabledBorder: border(borderColor ?? AppColor.grey200, 1),
    focusedBorder: border(focusColor ?? BranchColor.navy, 1.6),
  );
}

// ── Note TextField ────────────────────────────────────────────────
class _NoteTextField extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _NoteTextField({required this.value, required this.onChanged});

  @override
  State<_NoteTextField> createState() => _NoteTextFieldState();
}

class _NoteTextFieldState extends State<_NoteTextField> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(_NoteTextField old) {
    super.didUpdateWidget(old);
    if (widget.value != _ctrl.text) {
      _ctrl.text = widget.value;
      _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(
          height: 18,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Note', style: _kFieldLabelStyle),
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: _kFieldHeight,
          child: TextField(
            controller:      _ctrl,
            onChanged:       widget.onChanged,
            maxLines:        1,
            textInputAction: TextInputAction.done,
            style: const TextStyle(fontSize: 13, color: AppColor.textPrimary),
            decoration: _fieldDecoration(
              hint: 'Invoice note (optional)...',
              icon: Icons.sticky_note_2_outlined,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Hold Button ───────────────────────────────────────────────────
class _HoldButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onHold;

  const _HoldButton({required this.enabled, required this.onHold});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(' ', style: TextStyle(fontSize: 10)),
      const SizedBox(height: 4),
      SizedBox(
        width: 76, height: 42,
        child: ElevatedButton.icon(
          onPressed: enabled ? onHold : null,
          icon:  const Icon(Icons.pause_circle_outline_rounded, size: 15),
          label: const Text('Hold',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          style: ElevatedButton.styleFrom(
            backgroundColor:         AppColor.warning,
            foregroundColor:         Colors.white,
            disabledBackgroundColor: AppColor.grey200,
            elevation:               0,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
    ],
  );
}

// ── Cash / Credit toggle ──────────────────────────────────────────
class _CashCreditToggle extends StatelessWidget {
  final bool isCredit;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  const _CashCreditToggle({
    required this.isCredit,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget btn(String label, bool credit, Color color) {
      final sel = isCredit == credit;
      return Expanded(
        child: GestureDetector(
          onTap: enabled ? () => onChanged(credit) : null,
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sel ? color : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: sel ? Colors.white : AppColor.textSecondary)),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Payment', style: _kFieldLabelStyle),
        const SizedBox(height: 4),
        Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Container(
            width: 170,
            height: _kFieldHeight,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColor.grey100,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColor.grey200),
            ),
            child: Row(children: [
              btn('Cash', false, AppColor.success),
              btn('Credit', true, Colors.orange.shade800),
            ]),
          ),
        ),
      ],
    );
  }
}

// ── Customer Dropdown ─────────────────────────────────────────────
class _CustomerDropdown extends ConsumerStatefulWidget {
  final List<CustomerModel>          customers;
  final CustomerModel?               selectedCustomer;
  final bool                         isReturn;
  final bool                         disabled;
  final ValueChanged<CustomerModel?> onSelected;

  const _CustomerDropdown({
    this.disabled = false,
    required this.customers,
    required this.selectedCustomer,
    required this.isReturn,
    required this.onSelected,
  });

  @override
  ConsumerState<_CustomerDropdown> createState() => _CustomerDropdownState();
}

class _CustomerDropdownState extends ConsumerState<_CustomerDropdown> {
  final _searchCtrl  = TextEditingController();
  final _searchFocus = FocusNode();
  final _highlight   = ValueNotifier<int>(0);
  final _itemKeys    = <int, GlobalKey>{};

  List<CustomerModel> get customers => widget.customers;
  CustomerModel? get selectedCustomer => widget.selectedCustomer;
  bool get isReturn => widget.isReturn;
  bool get disabled => widget.disabled;
  ValueChanged<CustomerModel?> get onSelected => widget.onSelected;

  bool _matches(CustomerModel? c, String filter) => c == null
      ? 'walk in'.contains(filter.toLowerCase())
      : c.name.toLowerCase().contains(filter.toLowerCase());

  List<CustomerModel?> get _filtered =>
      [null, ...customers].where((c) => _matches(c, _searchCtrl.text)).toList();

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() => _highlight.value = 0);
    _searchFocus.onKeyEvent = (node, event) {
      if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
        return KeyEventResult.ignored;
      }
      final list = _filtered;
      if (list.isEmpty) return KeyEventResult.ignored;
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.arrowDown) {
        _highlight.value = (_highlight.value + 1).clamp(0, list.length - 1);
        _scrollToHighlight();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        _highlight.value = (_highlight.value - 1).clamp(0, list.length - 1);
        _scrollToHighlight();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter) {
        final item = list[_highlight.value.clamp(0, list.length - 1)];
        final dd = ref.read(customerDropdownKeyProvider).currentState;
        dd?.closeDropDownSearch();
        dd?.changeSelectedItem(item);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    };
  }

  @override
  void didUpdateWidget(covariant _CustomerDropdown old) {
    super.didUpdateWidget(old);
    // Customer badla / invoice save ke baad reset — purana search text saaf.
    if ((old.selectedCustomer?.id ?? '') != (widget.selectedCustomer?.id ?? '')) {
      _searchCtrl.clear();
    }
  }

  void _scrollToHighlight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _itemKeys[_highlight.value]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 80));
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _highlight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent        = isReturn ? AppColor.error : BranchColor.navy;
    final customerFocus = ref.watch(posCustomerFocusProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 18, child: Row(children: [
          const Text('Customer', style: _kFieldLabelStyle),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color:        BranchColor.navy.withOpacity(0.07),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text('Ctrl+K',
                style: TextStyle(
                    fontSize: 9, color: BranchColor.navy,
                    fontWeight: FontWeight.w600)),
          ),
        ])),
        const SizedBox(height: 4),
        Focus(
          focusNode: customerFocus,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: customerFocus.hasFocus ? BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: [BoxShadow(
                color:      BranchColor.navy.withOpacity(0.25),
                blurRadius: 0, spreadRadius: 2,
              )],
            ) : null,
            child: DropdownSearch<CustomerModel?>(
              key:        ref.read(customerDropdownKeyProvider),
              items:      (filter, _) => [null, ...customers],
              filterFn:   (c, filter) => c == null
                  ? 'Walk In'.toLowerCase().contains(filter.toLowerCase())
                  : c.name.toLowerCase().contains(filter.toLowerCase()),
              enabled:    !disabled,
              selectedItem: disabled ? null : selectedCustomer,
              compareFn:  (a, b) => (a?.id ?? '') == (b?.id ?? ''),
              itemAsString: (c) =>
              c == null
                  ? 'Walk In'
                  : '${c.name} — ${c.code}${c.isActive ? '' : ' (Inactive)'}',
              onSelected: (c) {
                _searchCtrl.clear();
                onSelected(c);
              },
              onBeforePopupOpening: (_) async {
                _searchCtrl.clear(); // har baar dropdown khulne par fresh search
                return true;
              },
              decoratorProps: DropDownDecoratorProps(
                decoration: _fieldDecoration(
                  hint:        disabled ? 'Digital sale — no customer' : 'Customer (optional)',
                  icon:        Icons.person_outline,
                  fill:        isReturn ? AppColor.error.withOpacity(0.05) : null,
                  borderColor: isReturn ? AppColor.error : null,
                  focusColor:  accent,
                ),
              ),
              popupProps: PopupProps.menu(
                showSearchBox: true,
                searchFieldProps: TextFieldProps(
                  controller:  _searchCtrl,
                  focusNode:   _searchFocus,
                  cursorHeight: 16,
                  autofocus:   true,
                  decoration: InputDecoration(
                    hintText:  'Search customer...',
                    hintStyle: const TextStyle(fontSize: 14),
                    prefixIcon: const Icon(Icons.search, size: 20),
                    filled:    true,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    border:        InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                  style: const TextStyle(fontSize: 14),
                ),
                itemBuilder: (ctx, customer, isDisabled, isSelected) {
                  final balanceColor = customer == null
                      ? AppColor.textSecondary
                      : customer.isClear
                      ? AppColor.textSecondary
                      : customer.isAdvance
                      ? AppColor.success
                      : AppColor.error;

                  final idx = _filtered.indexWhere(
                      (c) => (c?.id ?? '') == (customer?.id ?? ''));
                  final itemKey = _itemKeys.putIfAbsent(idx, () => GlobalKey());

                  return ValueListenableBuilder<int>(
                    valueListenable: _highlight,
                    builder: (_, hi, __) => ListTile(
                    key: itemKey,
                    tileColor: hi == idx ? accent.withOpacity(0.12) : null,
                    leading: CircleAvatar(
                      radius:          16,
                      backgroundColor: accent.withOpacity(0.1),
                      child: Text(
                        customer == null
                            ? 'W'
                            : customer.name[0].toUpperCase(),
                        style: TextStyle(
                            fontSize:   13,
                            fontWeight: FontWeight.w700,
                            color:      accent),
                      ),
                    ),
                    title: Text(
                      customer == null
                          ? 'Walk In'
                          : '${customer.name}${customer.isActive ? '' : ' (Inactive)'}',
                      style: TextStyle(
                          fontSize:   14,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: isSelected
                              ? accent
                              : AppColor.textPrimary),
                    ),
                    subtitle: customer != null
                        ? Text(
                      (customer.address?.isNotEmpty ?? false)
                          ? customer.address!
                          : 'No address',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: AppColor.textSecondary),
                    )
                        : null,
                    trailing: customer == null
                        ? (isSelected
                        ? Icon(Icons.check_circle, size: 18, color: accent)
                        : null)
                        : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Rs ${customer.balance.abs().toStringAsFixed(0)}',
                          style: TextStyle(
                              fontSize:   12,
                              fontWeight: FontWeight.w700,
                              color:      balanceColor),
                        ),
                      ],
                    ),
                  ));
                },
                fit:         FlexFit.loose,
                constraints: const BoxConstraints(maxHeight: 300),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Return Body ───────────────────────────────────────────────────
class _ReturnBody extends ConsumerWidget {
  const _ReturnBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final returnState = ref.watch(saleReturnProvider);
    if (returnState.cartItems.isEmpty) return const _EmptyReturn();

    final mobile = context.isMobileWidth;
    return Column(children: [
      if (!mobile)
      Container(
        margin:  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color:        BranchColor.header,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(children: [
          Expanded(flex: 3, child: _RH(text: 'Product', left: true)),
          Expanded(flex: 2, child: _RH(text: 'Qty')),
          Expanded(flex: 2, child: _RH(text: 'Price')),
          Expanded(flex: 2, child: _RH(text: 'Dis (Rs)')),
          Expanded(flex: 2, child: _RH(text: 'Subtotal')),
          SizedBox(width: 32),
        ]),
      ),
      _expandUnless(
        mobile,
        ListView.separated(
          // Phone par poora cart panel scroll hota hai.
          shrinkWrap: mobile,
          physics: mobile ? const NeverScrollableScrollPhysics() : null,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          itemCount: returnState.cartItems.length,
          separatorBuilder: (_, __) => const SizedBox(height: 5),
          itemBuilder: (_, i) =>
              _ReturnItemRow(item: returnState.cartItems[i]),
        ),
      ),
    ]);
  }
}

// ── Return Summary ────────────────────────────────────────────────
class _ReturnSummary extends ConsumerWidget {
  const _ReturnSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final returnState = ref.watch(saleReturnProvider);
    final notifier    = ref.read(saleReturnProvider.notifier);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: const BoxDecoration(
        color:  AppColor.white,
        border: Border(top: BorderSide(color: AppColor.grey200)),
      ),
      child: Column(children: [
        _RSR(label: 'Items', value: '${returnState.totalItems}', isCount: true),
        const SizedBox(height: 5),
        _RSR(label: 'Sub Total',      value: _fmt(returnState.totalBeforeTax)),
        _RSR(label: 'Total Discount', value: '-${_fmt(returnState.totalDiscount)}',
            color: AppColor.success),
        const Divider(color: AppColor.grey200, height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Grand Total',
                style: TextStyle(
                    fontSize:   16,
                    fontWeight: FontWeight.w800,
                    color:      AppColor.error)),
            Text('Rs ${_fmt(returnState.grandTotal)}',
                style: const TextStyle(
                    fontSize:      18,
                    fontWeight:    FontWeight.w900,
                    color:         AppColor.error,
                    letterSpacing: -0.5)),
          ],
        ),
        const SizedBox(height: 14),
        Row(children: [
          SizedBox(
            width: 90,
            child: OutlinedButton.icon(
              onPressed: returnState.cartItems.isEmpty
                  ? null
                  : notifier.clearCart,
              icon:  const Icon(Icons.clear_all, size: 16),
              label: const Text('Clear',
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColor.error,
                side: const BorderSide(color: AppColor.error),
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: returnState.cartItems.isEmpty
                  ? null
                  : () => showReturnPaymentDialog(context, ref),
              icon:  const Icon(Icons.payments_outlined, size: 18),
              label: const Text('Refund Now',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              style: ElevatedButton.styleFrom(
                backgroundColor:         AppColor.error,
                foregroundColor:         Colors.white,
                disabledBackgroundColor: AppColor.grey300,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  static String _fmt(double v) => v
      .toStringAsFixed(2)
      .replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
}

// ── Return Item Row ───────────────────────────────────────────────
class _ReturnItemRow extends ConsumerStatefulWidget {
  final ReturnCartItem item;
  const _ReturnItemRow({required this.item});

  @override
  ConsumerState<_ReturnItemRow> createState() => _ReturnItemRowState();
}

class _ReturnItemRowState extends ConsumerState<_ReturnItemRow> {
  late TextEditingController _qtyCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _disCtrl;
  late TextEditingController _subCtrl;
  bool _qtyFocused = false;
  bool _disFocused = false;
  bool _subFocused = false;

  @override
  void initState() {
    super.initState();
    _qtyCtrl   = TextEditingController(text: _fmt(widget.item.quantity));
    _priceCtrl = TextEditingController(text: _fmtD(widget.item.returnPrice));
    _disCtrl   = TextEditingController(text: _fmtD(widget.item.discountAmount));
    _subCtrl   = TextEditingController(text: _fmtD(widget.item.subTotal));
  }

  @override
  void didUpdateWidget(_ReturnItemRow old) {
    super.didUpdateWidget(old);
    if (!_qtyFocused) {
      final q = _fmt(widget.item.quantity);
      if (_qtyCtrl.text != q) _qtyCtrl.text = q;
    }
    // price readOnly hai — sirf sync karo, focus guard ki zaroorat nahi
    final p = _fmtD(widget.item.returnPrice);
    if (_priceCtrl.text != p) _priceCtrl.text = p;

    if (!_disFocused) {
      final d = _fmtD(widget.item.discountAmount);
      if (_disCtrl.text != d) _disCtrl.text = d;
    }
    if (!_subFocused) {
      final s = _fmtD(widget.item.subTotal);
      if (_subCtrl.text != s) _subCtrl.text = s;
    }
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _disCtrl.dispose();
    _subCtrl.dispose();
    super.dispose();
  }

  String _fmt(double q) =>
      q % 1 == 0 ? q.toInt().toString() : q.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final item     = widget.item;
    final notifier = ref.read(saleReturnProvider.notifier);

    final Widget field0 = _RTF(
          controller:    _qtyCtrl,
          color:         AppColor.error,
          onFocusChange: (f) => _qtyFocused = f,
          onChanged: (v) {
            final val = double.tryParse(v);
            if (val != null && val > 0)
              notifier.updateQuantity(item.cartId, val);
          },
          onSubmitted: (_) {
            final val = double.tryParse(_qtyCtrl.text.trim());
            if (val != null && val > 0)
              notifier.updateQuantity(item.cartId, val);
            else
              _qtyCtrl.text = _fmt(item.quantity);
          },
        );

    final Widget field1 = _RTF(
          controller:    _priceCtrl,
          readOnly:      true,        // ← disabled
          onFocusChange: (_) {},      // kuch nahi
          onChanged:     (_) {},      // kuch nahi
          onSubmitted:   (_) {},      // kuch nahi
        );

    final Widget field2 = _RTF(
          controller:    _disCtrl,
          prefix:        'Rs',
          // Discount ki permission na ho to field band
          readOnly:      !ref.watch(canDiscountProvider('sale_return')),
          onFocusChange: (f) => _disFocused = f,
          onChanged: (v) {
            final val = double.tryParse(v);
            if (val != null && val >= 0)
              notifier.updateDiscount(item.cartId, val);
          },
          onSubmitted: (_) {
            final val = double.tryParse(_disCtrl.text.trim());
            if (val == null || val < 0) {
              _disCtrl.text = item.discountAmount.toStringAsFixed(0);
            } else {
              notifier.updateDiscount(item.cartId, val);
            }
          },
        );

    final Widget field3 = _RTF(
          controller:    _subCtrl,
          prefix:        'Rs',
          color:         AppColor.error,
          onFocusChange: (f) => _subFocused = f,
          onChanged: (v) {
            final val = double.tryParse(v);
            if (val != null && val >= 0)
              notifier.updateSubTotal(item.cartId, val);
          },
          onSubmitted: (_) {
            final val = double.tryParse(_subCtrl.text.trim());
            if (val == null || val < 0) {
              _subCtrl.text = _fmtD(item.subTotal);
            } else {
              notifier.updateSubTotal(item.cartId, val);
            }
          },
        );

    if (context.isMobileWidth) {
      return MobileCartCard(
        name: item.product.name,
        sku: item.product.sku,
        borderColor: AppColor.grey200,
        onDelete: () => notifier.removeFromCart(item.cartId),
        fields: [
          ('Qty', field0),
          ('Price', field1),
          ('Dis (Rs)', field2),
          ('Subtotal', field3),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color:        AppColor.white,
        borderRadius: BorderRadius.circular(10),
        border:       Border.all(color: AppColor.grey200),
      ),
      child: Row(children: [
        // Product name + SKU
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.product.name,
                  style: const TextStyle(
                      fontSize:   13,
                      fontWeight: FontWeight.w600,
                      color:      AppColor.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              Text(item.product.sku,
                  style: const TextStyle(
                      fontSize: 10, color: AppColor.textHint)),
            ],
          ),
        ),

        // Qty — editable
        Expanded(flex: 2, child: field0),

        // ✅ Price — readOnly: true, change nahi hoga
        Expanded(flex: 2, child: field1),

        // Discount — editable
        Expanded(flex: 2, child: field2),

        // Subtotal — editable
        Expanded(flex: 2, child: field3),

        // Delete
        GestureDetector(
          onTap: () => notifier.removeFromCart(item.cartId),
          child: Container(
            width: 28, height: 28,
            decoration: BoxDecoration(
                color:        AppColor.errorLight,
                borderRadius: BorderRadius.circular(7)),
            child: const Icon(Icons.delete_outline,
                size: 15, color: AppColor.error),
          ),
        ),
      ]),
    );
  }
}

// ── Return Text Field ─────────────────────────────────────────────
class _RTF extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<bool>    onFocusChange;
  final ValueChanged<String>  onSubmitted;
  final ValueChanged<String>? onChanged;
  final String?               prefix;
  final Color                 color;
  final bool                  readOnly;   // ← NEW: price disable ke liye

  const _RTF({
    required this.controller,
    required this.onFocusChange,
    required this.onSubmitted,
    this.onChanged,
    this.prefix,
    this.color    = AppColor.textPrimary,
    this.readOnly = false,              // default false — baaki sab same
  });

  @override
  State<_RTF> createState() => _RTFState();
}

class _RTFState extends State<_RTF> {
  late FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _focus = FocusNode()
      ..addListener(() {
        widget.onFocusChange(_focus.hasFocus);
        // readOnly ho toh select-all ki zaroorat nahi
        if (_focus.hasFocus && !widget.readOnly) {
          widget.controller.selection = TextSelection(
            baseOffset:   0,
            extentOffset: widget.controller.text.length,
          );
        }
      });
  }

  @override
  void dispose() { _focus.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: TextField(
      controller:   widget.controller,
      focusNode:    _focus,
      onSubmitted:  widget.onSubmitted,
      onChanged:    widget.onChanged,
      readOnly:     widget.readOnly,          // ← TextField readOnly
      // ✅ readOnly ho toh keyboard mat kholo
      keyboardType: widget.readOnly
          ? TextInputType.none
          : const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: widget.readOnly
          ? []   // readOnly mein formatter nahi chahiye
          : [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
      textAlign:    TextAlign.center,
      cursorHeight: 14,
      style: TextStyle(
          fontSize:   13,
          fontWeight: FontWeight.w700,
          // ✅ readOnly ho toh text grey — visually disabled dikhega
          color: widget.readOnly ? AppColor.textHint : widget.color),
      decoration: InputDecoration(
        prefixText:  widget.prefix != null ? '${widget.prefix} ' : null,
        prefixStyle: const TextStyle(fontSize: 10, color: AppColor.textHint),
        isDense:     true,
        filled:      true,
        // ✅ readOnly ho toh grey background
        fillColor: widget.readOnly
            ? AppColor.grey200
            : AppColor.error.withOpacity(0.05),
        contentPadding: const EdgeInsets.symmetric(
            horizontal: 6, vertical: 11),
        border:        InputBorder.none,
        enabledBorder: InputBorder.none,
        // ✅ readOnly ho toh focus border bhi nahi
        focusedBorder: widget.readOnly
            ? InputBorder.none
            : OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide:   const BorderSide(color: AppColor.error, width: 1.2),
        ),
      ),
    ),
  );
}

// ── Small Helpers ─────────────────────────────────────────────────
class _RH extends StatelessWidget {
  final String text;
  final bool   left;
  const _RH({required this.text, this.left = false});

  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(
          fontSize:      11,
          fontWeight:    FontWeight.w700,
          color:         BranchColor.onHeader,
          letterSpacing: 0.3),
      textAlign: left ? TextAlign.left : TextAlign.center);
}

class _RSR extends StatelessWidget {
  final String label, value;
  final bool   isCount;
  final Color? color;
  const _RSR(
      {required this.label, required this.value,
        this.isCount = false, this.color});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 13, color: AppColor.textSecondary)),
        Text(value,
            style: TextStyle(
                fontSize:   13,
                fontWeight: FontWeight.w600,
                color:      color ?? AppColor.textPrimary)),
      ],
    ),
  );
}

// ── Empty States ──────────────────────────────────────────────────
class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: BranchColor.navy.withOpacity(0.06),
              shape: BoxShape.circle),
          child: const AppIcon('ic_cart_empty',
              size: 48, color: BranchColor.navy),
        ),
        const SizedBox(height: 14),
        const Text('Cart is empty',
            style: TextStyle(
                fontSize:   16,
                fontWeight: FontWeight.w600,
                color:      AppColor.textSecondary)),
        const SizedBox(height: 6),
        const Text('Double tap a product to add it',
            style: TextStyle(fontSize: 13, color: AppColor.textHint)),
        const SizedBox(height: 4),
        const Text('Ya barcode scan karke Enter dabao',
            style: TextStyle(fontSize: 12, color: AppColor.textHint)),
      ],
    ),
  );
}

class _EmptyReturn extends StatelessWidget {
  const _EmptyReturn();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: AppColor.error.withOpacity(0.06),
              shape: BoxShape.circle),
          child: const Icon(Icons.assignment_return_outlined,
              size: 48, color: AppColor.error),
        ),
        const SizedBox(height: 14),
        const Text('Return cart empty hai',
            style: TextStyle(
                fontSize:   16,
                fontWeight: FontWeight.w600,
                color:      AppColor.textSecondary)),
        const SizedBox(height: 6),
        const Text('Double tap product to add to return',
            style: TextStyle(fontSize: 13, color: AppColor.textHint)),
      ],
    ),
  );
}