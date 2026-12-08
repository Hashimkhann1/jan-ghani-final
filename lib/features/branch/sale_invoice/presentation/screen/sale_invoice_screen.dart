import 'package:jan_ghani_final/core/widget/app_toast.dart';
import 'package:jan_ghani_final/core/widget/mobile_two_pane.dart';
import '../provider/sale_return_provider.dart';
import '../../../../../core/widget/responsive.dart';
import '../../../../../core/color/branch_color.dart';
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/color/app_color.dart';
import '../../../../../core/widget/app_icon.dart';
import '../../../authentication/presentation/provider/auth_provider.dart';
import '../../../customer/data/model/customer_model.dart';
import '../../../customer_ledger/presentation/widget/add_ledger_dialog.dart';
import '../../data/model/sale_invoice_model.dart';
import '../provider/cart_nav_provider.dart';
import '../provider/held_invoice_provider.dart';
import '../provider/sale_invoice_provider.dart';
import '../widget/cart_panel.dart';
import '../widget/held_invoices_sheet.dart';
import '../widget/product_list_panel.dart';
import 'return_payment_dialog.dart';
import '../../../permissions/presentation/provider/permissions_provider.dart';
import '../../data/model/held_invoice_model.dart';

// ── FocusNode providers ────────────────────────────────────────────
final posSearchFocusProvider = Provider<FocusNode>((ref) {
  final fn = FocusNode(debugLabel: 'POS_Search');
  ref.onDispose(fn.dispose);
  return fn;
});

final posCustomerFocusProvider = Provider<FocusNode>((ref) {
  final fn = FocusNode(debugLabel: 'POS_Customer');
  ref.onDispose(fn.dispose);
  return fn;
});

final searchFocusCallbackProvider = StateProvider<VoidCallback?>((ref) => null);

final saleTypeFocusProvider = Provider<FocusNode>((ref) {
  final fn = FocusNode(debugLabel: 'SaleType');
  ref.onDispose(fn.dispose);
  return fn;
});

/// Ctrl+1 → Physical (false), Ctrl+2 → Digital (true). Panel consume karke null kar deta hai.
final productTabRequestProvider = StateProvider<bool?>((ref) => null);

final customerDropdownKeyProvider = Provider<GlobalKey<DropdownSearchState<CustomerModel?>>>((ref) => GlobalKey<DropdownSearchState<CustomerModel?>>(),);

// ── Pay Now trigger ────────────────────────────────────────────────
final _payNowTriggerProvider = StateProvider<bool>((ref) => false);
final payNowTriggerProvider  = _payNowTriggerProvider;

// ═════════════════════════════════════════════════════════════════
class SaleInvoiceScreen extends ConsumerStatefulWidget {
  const SaleInvoiceScreen({super.key});

  @override
  ConsumerState<SaleInvoiceScreen> createState() => _SaleInvoiceScreenState();
}

class _SaleInvoiceScreenState extends ConsumerState<SaleInvoiceScreen> {

  FocusNode get _searchFocusNode => ref.read(posSearchFocusProvider);

  /// Dialog (Payment etc.) root Navigator par khulte hain, is liye nested
  /// Navigator nahi, root check karo — warna Esc/shortcuts dialog ke
  /// bajaye screen pakad leti hai.
  bool get _dialogOpen => Navigator.of(context, rootNavigator: true).canPop();

  void _confirmClearCart() {
    final state = ref.read(saleInvoiceProvider);
    if (state.cartItems.isEmpty) return;
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Row(children: [
          Icon(Icons.warning_amber_rounded, color: AppColor.warning, size: 22),
          SizedBox(width: 10),
          Text('Clear Invoice?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ]),
        content: const Text(
          'Are you sure you want to clear this invoice?\nAll items will be removed.',
          style: TextStyle(fontSize: 14, color: AppColor.textSecondary),
        ),
        actions: [
          Row(children: [
            // ✅ FIX: Cancel button sirf close karta hai — clear nahi
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(d),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColor.textSecondary,
                  side: const BorderSide(color: BranchColor.line),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(d);
                  ref.read(saleInvoiceProvider.notifier).clearCart();
                },
                icon:  const Icon(Icons.delete_outline, size: 16),
                label: const Text('Yes, Clear'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColor.error,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ]),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(heldInvoicesProvider.notifier).reload();
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  // ── Shortcut handler ───────────────────────────────────────────
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;

    final key  = event.logicalKey;
    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final ctrl = pressed.contains(LogicalKeyboardKey.controlLeft) || pressed.contains(LogicalKeyboardKey.controlRight);

    // Ctrl+F / F1 — Search focus
    if (key == LogicalKeyboardKey.f1 ||
        (ctrl && key == LogicalKeyboardKey.keyF)) {
      _searchFocusNode.requestFocus();
      return true;
    }

    // Ctrl+R — Customer Recovery dialog
    if (ctrl && key == LogicalKeyboardKey.keyR) {
      if (_dialogOpen) return true;
      _openRecovery();
      return true;
    }

    // Ctrl+K — Customer dropdown (dialog khula ho to dialog khud handle kare)
    if (ctrl && key == LogicalKeyboardKey.keyK) {
      if (_dialogOpen) return false;
      ref.read(customerDropdownKeyProvider).currentState?.openDropDownSearch();
      return true;
    }

    // Ctrl+A — Payment dialog
    if (ctrl && key == LogicalKeyboardKey.keyA) {
      if (_dialogOpen) return true;
      final st = ref.read(saleInvoiceProvider);
      if (st.cartItems.isNotEmpty) {
        if (st.saleType == SaleType.sale) {
          _triggerPayNow();
        } else {
          showReturnPaymentDialog(context, ref);
        }
      }
      return true;
    }

    // Ctrl+S — Dialog ke andar handle hoga
    if (ctrl && key == LogicalKeyboardKey.keyS) return false;

    // Ctrl+C — Cart nav toggle
    if (ctrl && key == LogicalKeyboardKey.keyC) {
      if (_dialogOpen) return true;
      final st  = ref.read(saleInvoiceProvider);
      final nav = ref.read(cartNavProvider);
      if (nav.isActive) {
        ref.read(cartNavProvider.notifier).deactivate();
        FocusScope.of(context).unfocus();
      } else if (st.cartItems.isNotEmpty) {
        ref.read(cartNavProvider.notifier).activate(st.cartItems.length);
      }
      return true;
    }

    // Arrow keys — Cart nav
    final nav = ref.read(cartNavProvider);
    // Dialog khula ho (Payment etc.) to Esc/arrows dialog ke liye chhod do —
    // warna cart-nav yahin Esc kha leta hai aur dialog band nahi hota.
    if (nav.isActive && !_dialogOpen) {
      final st = ref.read(saleInvoiceProvider);
      if (key == LogicalKeyboardKey.arrowDown) {
        ref.read(cartNavProvider.notifier).moveDown(st.cartItems.length);
        return true;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        ref.read(cartNavProvider.notifier).moveUp();
        return true;
      }
      if (key == LogicalKeyboardKey.arrowRight) {
        ref.read(cartNavProvider.notifier).moveRight();
        return true;
      }
      if (key == LogicalKeyboardKey.arrowLeft) {
        ref.read(cartNavProvider.notifier).moveLeft();
        return true;
      }
      if (key == LogicalKeyboardKey.escape) {
        ref.read(cartNavProvider.notifier).deactivate();
        return true;
      }
    }

    // Ctrl+1 / Ctrl+2 — Physical / Digital product tab
    if (ctrl && (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1 ||
        key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2)) {
      if (_dialogOpen) return true;
      ref.read(productTabRequestProvider.notifier).state =
          key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2;
      return true;
    }

    // Ctrl+T — Sale type toggle
    if (ctrl && key == LogicalKeyboardKey.keyT) {
      if (_dialogOpen) return true;
      ref.read(saleTypeFocusProvider).requestFocus();
      final st   = ref.read(saleInvoiceProvider);
      final next = st.saleType == SaleType.sale
          ? SaleType.saleReturn
          : SaleType.sale;
      ref.read(saleInvoiceProvider.notifier).setSaleType(next);
      return true;
    }

    // Ctrl+H / F3 — Hold invoice
    if ((ctrl && key == LogicalKeyboardKey.keyH) ||
        key == LogicalKeyboardKey.f3) {
      if (_dialogOpen) return true;
      if (ref.read(canProvider('held_invoice.view'))) _holdCurrentInvoice();
      return true;
    }

    // F4 — Held invoices sheet
    if (key == LogicalKeyboardKey.f4) {
      if (_dialogOpen) return true;
      if (ref.read(canProvider('held_invoice.view'))) {
        showHeldInvoicesSheet(context, ref);
      }
      return true;
    }

    // Ctrl+N / F5 — New invoice
    if (key == LogicalKeyboardKey.f5 ||
        (ctrl && key == LogicalKeyboardKey.keyN)) {
      if (_dialogOpen) return true;
      _confirmNewInvoice();
      return true;
    }
    //
    // // F8 / Ctrl+D — Cash drawer
    // if (key == LogicalKeyboardKey.f8 ||
    //     (ctrl && key == LogicalKeyboardKey.keyD)) {
    //   if (CashDrawerService.isSupported) _openCashDrawer();
    //   return true;
    // }

    // ESC — Dialog band karo ya cart clear karo
    if (key == LogicalKeyboardKey.escape) {
      if (_dialogOpen) return false; // dialog khud handle kare
      _confirmClearCart();
      return true;
    }

    return false;
  }

  void _openRecovery() {
    if (ref.read(authProvider).counterId == null) return;
    showDialog(
      context:            context,
      barrierDismissible: false,
      builder: (_) => const AddLedgerDialog(),
    );
  }

  void _triggerPayNow() {
    ref.read(_payNowTriggerProvider.notifier).state = true;
  }

  void _holdCurrentInvoice() {
    final state = ref.read(saleInvoiceProvider);
    if (state.cartItems.isEmpty) return;
    showDialog(
      context: context,
      builder: (_) => _HoldLabelDialog(
        onConfirm: (label) => ref
            .read(saleInvoiceProvider.notifier)
            .holdCurrentInvoice(label: label.isNotEmpty ? label : null),
      ),
    );
  }

  void _confirmNewInvoice() {
    final state = ref.read(saleInvoiceProvider);
    if (state.cartItems.isEmpty) {
      ref.read(saleInvoiceProvider.notifier).clearCart();
      return;
    }
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('New Invoice?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Text(ref.read(canProvider('held_invoice.view'))
            ? 'Cart clear ho jayega. Pehle hold karna chahte ho?'
            : 'Cart clear ho jayega.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancel'),
          ),
          if (ref.read(canProvider('held_invoice.view')))
          TextButton(
            onPressed: () {
              Navigator.pop(d);
              ref.read(saleInvoiceProvider.notifier).holdCurrentInvoice();
            },
            child: const Text('Hold karke naya karo',
                style: TextStyle(color: AppColor.warning)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColor.error,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.pop(d);
              ref.read(saleInvoiceProvider.notifier).clearCart();
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  // Future<void> _openCashDrawer() async {
  //   if (!CashDrawerService.isSupported) return;
  //   final ok = await CashDrawerService.openDrawer();
  //   if (!mounted) return;
  //   ScaffoldMessenger.of(context).showSnackBar(SnackBar(
  //     content: Text(
  //       ok ? '💵 Cash drawer khul gaya' : '⚠️ Drawer nahi khula — port check karein',
  //       style: const TextStyle(fontSize: 13),
  //     ),
  //     backgroundColor: ok ? AppColor.success : AppColor.warning,
  //     behavior:        SnackBarBehavior.floating,
  //     duration:        const Duration(seconds: 2),
  //     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
  //   ));
  // }

  // ── Build ──────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final state    = ref.watch(saleInvoiceProvider);
    // Permission na ho to "Held" button bhi nahi dikhta.
    final holds    = ref.watch(canProvider('held_invoice.view'))
        ? ref.watch(heldInvoicesProvider)
        : const <HeldInvoice>[];
    final isReturn = state.saleType == SaleType.saleReturn;
    final accent   = isReturn ? AppColor.error : BranchColor.navy;
    ref.listen(authProvider, (prev, next) {
      final wasEmpty = (prev?.storeId ?? '').isEmpty;
      final isNowReady = next.storeId.isNotEmpty;
      if (wasEmpty && isNowReady) {
        ref.read(heldInvoicesProvider.notifier).reload();
      }
    });

    ref.listen<SaleInvoiceState>(saleInvoiceProvider, (prev, next) {
      if (next.successMessage != null && next.successMessage != prev?.successMessage) {
        AppToast.success(next.successMessage!);
        ref.read(saleInvoiceProvider.notifier).clearSuccess();
      }
    });


    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isReturn ? Icons.assignment_return_outlined : Icons.point_of_sale_outlined,
              // Sidebar jaisa: navy par sunehra.
              color: isReturn ? Colors.white : BranchColor.accent,
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              isReturn ? 'Sale Return' : 'Sale Invoice',
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: AppColor.textPrimary),
            ),
            Text(
              isReturn ? 'Return process karein' : 'New sale record karein',
              style: const TextStyle(fontSize: 11, color: AppColor.textSecondary),
            ),
          ]),
        ]),
        actions: context.isMobileWidth
            ? [
                IconButton(
                  tooltip: 'Customer Recovery',
                  onPressed: ref.watch(authProvider).counterId == null
                      ? null
                      : _openRecovery,
                  icon: const Icon(Icons.account_balance_wallet_outlined,
                      color: BranchColor.navy),
                ),
                if (holds.isNotEmpty)
                  IconButton(
                    tooltip: 'Held invoices',
                    onPressed: () => showHeldInvoicesSheet(context, ref),
                    icon: Badge(
                      label: Text('${holds.length}'),
                      child: const Icon(Icons.pause_circle_outline_rounded,
                          color: BranchColor.navy),
                    ),
                  ),
                const SizedBox(width: 8),
              ]
            : [
          _ShortcutHintButton(),
          const SizedBox(width: 6),

          // ── Customer Recovery (wasooli) — direct from the POS ──
          Builder(builder: (context) {
            final noCounter = ref.watch(authProvider).counterId == null;
            return Tooltip(
              message: noCounter
                  ? 'Counter assign nahi'
                  : 'Customer se wasooli (Cash / Card)',
              child: InkWell(
                onTap: noCounter ? null : _openRecovery,
                borderRadius: BorderRadius.circular(10),
                child: Opacity(
                  opacity: noCounter ? 0.5 : 1,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color:        BranchColor.navy,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.account_balance_wallet_outlined,
                            size: 15, color: BranchColor.accent),
                        SizedBox(width: 6),
                        Text('Customer Recovery',
                            style: TextStyle(
                                fontSize:   12,
                                fontWeight: FontWeight.w600,
                                color:      Colors.white)),
                        SizedBox(width: 8),
                        _RecoveryKeyBadge(),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          const SizedBox(width: 6),

          if (holds.isNotEmpty) ...[
            // ✅ Updated Hold Button — primary color + badge inside
            GestureDetector(
              onTap: () => showHeldInvoicesSheet(context, ref),
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color:        BranchColor.navy.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border:       Border.all(color: BranchColor.navy, width: 1.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.pause_circle_outline_rounded,
                        size: 15, color: BranchColor.navy),
                    const SizedBox(width: 6),
                    const Text('Held',
                        style: TextStyle(
                            fontSize:   12,
                            fontWeight: FontWeight.w600,
                            color:      BranchColor.navy)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(
                        color:        BranchColor.navy,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${holds.length}',
                        style: const TextStyle(
                            fontSize:   10,
                            fontWeight: FontWeight.w600,
                            color:      Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],

          // if (CashDrawerService.isSupported) ...[
          //   SizedBox(
          //     height: double.infinity,
          //     child: TextButton.icon(
          //       onPressed: _openCashDrawer,
          //       icon: Icon(Icons.point_of_sale_outlined,
          //           size: 14, color: AppColor.textSecondary),
          //       label: Text('Drawer',
          //           style: TextStyle(
          //               fontSize: 12,
          //               color: AppColor.textSecondary,
          //               fontWeight: FontWeight.w500)),
          //       style: TextButton.styleFrom(
          //         backgroundColor: AppColor.grey100,
          //         padding: const EdgeInsets.symmetric(horizontal: 12),
          //         shape: RoundedRectangleBorder(
          //             borderRadius: BorderRadius.circular(8),
          //             side: BorderSide(color: AppColor.grey300, width: 0.5)),
          //       ),
          //     ),
          //   ),
          //   const SizedBox(width: 6),
          // ],

          if (!isReturn)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 13),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent.withOpacity(0.25), width: 0.5),
              ),
              child: Row(children: [
                Icon(Icons.touch_app_outlined, size: 12, color: accent),
                const SizedBox(width: 5),
                Text('Double tap to add',
                    style: TextStyle(
                        fontSize: 11, color: accent, fontWeight: FontWeight.w500)),
              ]),
            ),

          const SizedBox(width: 16),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.5),
          child: Container(
            height: 0.5,
            color: isReturn ? AppColor.error.withOpacity(0.3) : AppColor.grey200,
          ),
        ),
      ),
      body: context.isMobileWidth
          ? MobileTwoPane(
              accent: accent,
              firstLabel: 'Products',
              secondLabel: 'Cart (${isReturn ? ref.watch(saleReturnProvider).cartItems.length : state.cartItems.length})',
              first: const ProductListPanel(),
              second: const CartPanel(),
            )
          : Row(
              children: [
                const Expanded(flex: 32, child: ProductListPanel()),
                Expanded(flex: 68, child: CartPanel()),
              ],
            ),
    );
  }
}

// ── Hold Label Dialog ─────────────────────────────────────────────
class _HoldLabelDialog extends StatefulWidget {
  final ValueChanged<String> onConfirm;
  const _HoldLabelDialog({required this.onConfirm});

  @override
  State<_HoldLabelDialog> createState() => _HoldLabelDialogState();
}

class _HoldLabelDialogState extends State<_HoldLabelDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    title: const Row(children: [
      Icon(Icons.pause_circle_outline_rounded, color: AppColor.warning, size: 20),
      SizedBox(width: 8),
      Text('Invoice Hold Karo',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
    ]),
    content: TextField(
      controller: _ctrl,
      autofocus:  true,
      decoration: const InputDecoration(
        hintText:  'Label (optional, e.g. Table 3)',
        hintStyle: TextStyle(fontSize: 13),
      ),
      onSubmitted: (_) {
        Navigator.pop(context);
        widget.onConfirm(_ctrl.text.trim());
      },
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      ElevatedButton.icon(
        onPressed: () {
          Navigator.pop(context);
          widget.onConfirm(_ctrl.text.trim());
        },
        icon:  const Icon(Icons.pause_rounded, size: 16),
        label: const Text('Hold Karo'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColor.warning,
          foregroundColor: Colors.white,
          elevation:       0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    ],
  );
}

// ── Shortcut Hint Button ───────────────────────────────────────────
class _ShortcutHintButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Keyboard Shortcuts',
    child: IconButton(
      icon: const AppIcon('ic_keyboard', size: 20, color: AppColor.textSecondary),
      onPressed: () => showDialog(
        context: context,
        builder: (_) => const _ShortcutsDialog(),
      ),
    ),
  );
}

// ── Shortcuts Dialog ──────────────────────────────────────────────
class _ShortcutsDialog extends StatelessWidget {
  const _ShortcutsDialog();

  @override
  Widget build(BuildContext context) {
    const shortcuts = [
      // ── Ctrl+A opens dialog, Ctrl+S saves inside dialog ──
      ('Ctrl+A',      'Payment dialog kholo (Sale + Return dono)',   Icons.payments_outlined),
      ('Ctrl+S',      'Invoice save karo (Sirf dialog ke andar)',    Icons.save_outlined),
      ('Ctrl+C',      'Cart edit mode on/off',                      Icons.edit_outlined),
      ('↑↓ ← →',     'Cart row / column navigate',                 Icons.open_with_rounded),
      ('Ctrl+1 / Ctrl+2', 'Physical / Digital products',            Icons.devices_other_rounded),
      ('Ctrl+T',      'Sale type toggle (Sale/Return)',             Icons.swap_horiz_rounded),
      ('Ctrl+H / F3', 'Hold invoice',                              Icons.pause_circle_outline_rounded),
      ('Ctrl+K',      'Customer dropdown',                          Icons.person_outline),
      ('Ctrl+R',      'Customer Recovery (wasooli) dialog kholo',   Icons.account_balance_wallet_outlined),
      ('Ctrl+F / F1', 'Search focus',                              Icons.search_rounded),
      ('F4',          'Held invoices',                              Icons.list_alt_rounded),
      ('Ctrl+N / F5', 'New invoice',                               Icons.add_circle_outline_rounded),
      ('F8 / Ctrl+D', 'Cash drawer',                               Icons.dashboard_customize_outlined),
      ('ESC',         'Cart mode off / Clear cart',                 Icons.clear_all_rounded),
      ('↑↓ + Enter',  'Product select + qty',                      Icons.keyboard_arrow_down_rounded),
    ];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 420,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize:       MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.keyboard_outlined, color: BranchColor.navy, size: 22),
                SizedBox(width: 10),
                Text('Keyboard Shortcuts',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 16),
              ...shortcuts.map((s) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Icon(s.$3, size: 16, color: BranchColor.navy),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color:        BranchColor.navy.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(s.$1,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                            fontFamily: 'monospace', color: BranchColor.navy)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s.$2,
                        style: const TextStyle(fontSize: 13, color: AppColor.textPrimary)),
                  ),
                ]),
              )),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: BranchColor.navy,
                    foregroundColor: Colors.white,
                    elevation:       0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('OK'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecoveryKeyBadge extends StatelessWidget {
  const _RecoveryKeyBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color:        BranchColor.slate,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text('Ctrl+R',
            style: TextStyle(
                fontSize:   9,
                fontWeight: FontWeight.w600,
                color:      BranchColor.accent)),
      );
}
