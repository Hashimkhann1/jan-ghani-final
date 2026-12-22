import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/features/branch/dashboard/presentation/provider/dashboard_provider.dart';
import 'package:uuid/uuid.dart';

import '../../../authentication/presentation/provider/auth_provider.dart';
import '../../../permissions/presentation/provider/permissions_provider.dart';
import '../../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../../../branch_stock_inventory/presentation/provider/branch_stock_inventory_provider.dart';
import '../../../cash_counter/presentation/provider/cash_counter_provider.dart';
import '../../../customer/data/model/customer_model.dart';
import '../../../customer/data/repository/customer_repository_impl.dart';
import '../../../customer/presentation/provider/customer_provider.dart';
import '../../data/datasource/sale_invoice_datasource.dart';
import '../../data/model/held_invoice_model.dart';
import '../../data/model/pack_barcode_model.dart';
import '../../data/model/sale_invoice_model.dart';
import 'held_invoice_provider.dart';

class SaleInvoiceNotifier extends StateNotifier<SaleInvoiceState> {
  final SaleInvoiceDatasource _ds;
  final Ref                   _ref;

  SaleInvoiceNotifier(this._ref)
      : _ds = SaleInvoiceDatasource(),
        super(SaleInvoiceState(
        invoiceNo: 'INV-...',
        date:      DateTime.now(),
        cartItems: [],
        payments:  [],
      )) {
    _initInvoiceNo();
  }

  String  get _storeId   => _ref.read(authProvider).storeId;
  String? get _counterId => _ref.read(authProvider).counterId;
  String  get _userId    => _ref.read(authProvider).userId;

  Future<void> _initInvoiceNo() async {
    try {
      final no = await _ds.generateInvoiceNo(_storeId);
      state = state.copyWith(invoiceNo: no);
    } catch (_) {
      final now = DateTime.now();
      state = state.copyWith(
        invoiceNo: 'INV-${now.year}-${now.millisecondsSinceEpoch.toString().substring(7)}',
      );
    }
  }

  // ── Customer ──────────────────────────────────────────────
  void selectCustomer(CustomerModel? customer) {
    // Digital invoices are walk-in only — no customer, no credit.
    if (state.hasDigital) customer = null;
    state = state.copyWith(
      selectedCustomer: customer,
      clearCustomer:    customer == null,
    );
    if (customer == null) {
      final updatedPayments =
      state.payments.where((p) => p.method != 'credit').toList();
      state = state.copyWith(payments: updatedPayments);
    }
  }

  /// Selected customer ko DB se dobara parho (cached balance stale ho sakta hai:
  /// doosre counter ne udhaar/wasooli ki ho, ya list purani ho).
  Future<void> refreshSelectedCustomer() async {
    final current = state.selectedCustomer;
    if (current == null) return;
    try {
      final fresh = await CustomerRepositoryImpl().getById(current.id);
      if (fresh == null || state.selectedCustomer?.id != current.id) return;
      state = state.copyWith(selectedCustomer: fresh);
    } catch (e) {
      debugPrint('refreshSelectedCustomer error: $e');
    }
  }

  /// Cash / Credit toggle. Cash par customer select ho tab bhi udhar nahi banta.
  void setCredit(bool value) {
    if (state.hasDigital && value) return;
    state = state.copyWith(isCredit: value, payments: []);
  }

  // ── Stock guard ───────────────────────────────────────────
  /// Taaza stock (held invoice mein purana snapshot ho sakta hai).
  double _stockOf(BranchStockModel product) =>
      _ref
          .read(branchStockProvider)
          .allProducts
          .where((p) => p.productId == product.productId)
          .firstOrNull
          ?.quantity ??
      product.quantity;

  /// Is product ki cart mein kul qty — normal aur pack lines mila kar.
  double qtyInCart(String productId, {String? exceptCartId}) => state.cartItems
      .where((i) =>
          i.product.productId == productId && i.cartId != exceptCartId)
      .fold(0.0, (s, i) => s + i.quantity);

  /// Kya is product ki [qty] bik sakti hai? Digital ka stock nahi hota.
  bool canSell(BranchStockModel product, double qty) =>
      product.isDigital ||
      _ref.read(canSellMinusProvider) ||
      qty <= _stockOf(product);

  String stockErrorFor(BranchStockModel product) {
    final stock = _stockOf(product);
    if (stock <= 0) return '${product.name} — stock khatam hai (0 ya negative)';
    final s = stock.toStringAsFixed(stock % 1 == 0 ? 0 : 2);
    return '${product.name} — stock sirf $s hai';
  }

  bool _rejectStock(BranchStockModel product) {
    // Pehle null, taake wahi error dobara bhi dikhe.
    state = state.copyWith(errorMessage: null);
    state = state.copyWith(errorMessage: stockErrorFor(product));
    return false;
  }

  // ── Cart ──────────────────────────────────────────────────
  bool addToCartByBarcode(String query) {
    final allProducts = _ref.read(branchStockProvider).allProducts;
    BranchStockModel? found;
    found = allProducts.cast<BranchStockModel?>().firstWhere(
          (p) => p!.barcode != null && p.barcode!.toLowerCase() == query.toLowerCase(),
      orElse: () => null,
    );
    found ??= allProducts.cast<BranchStockModel?>().firstWhere(
          (p) => p!.sku.toLowerCase() == query.toLowerCase(),
      orElse: () => null,
    );
    if (found == null) return false;
    addToCart(found, entryMethod: kEntryBarcode);
    return true;
  }

  /// Pehle se mojood line par dobara add hone ka tareeqa record karo.
  void markEntry(String cartId, String entryMethod) {
    state = state.copyWith(cartItems: [
      for (final i in state.cartItems)
        i.cartId == cartId
            ? i.copyWith(
                entryMethod: mergeEntryMethod(i.entryMethod, entryMethod))
            : i,
    ]);
  }

  /// [pack] diya ho to [quantity] = kitne pack.
  bool addToCart(BranchStockModel product,
      {double quantity = 1,
      String entryMethod = kEntryManual,
      PackBarcode? pack}) {
    // Digital line ki qty hamesha 1.
    final count = product.isDigital || quantity <= 0 ? 1.0 : quantity;
    final qty = pack == null ? count : count * pack.qty;
    if (!canSell(product, qtyInCart(product.productId) + qty)) {
      return _rejectStock(product);
    }

    // Digital lines: separate invoice from physical, withdraw stands alone.
    if (state.cartItems.isNotEmpty) {
      final cartDigital = state.hasDigital;
      if (cartDigital != product.isDigital) {
        state = state.copyWith(
            errorMessage: 'Digital aur normal products alag invoice mein bechein');
        return false;
      }
      if (product.isDigital &&
          (state.hasWithdraw || product.isDigitalWithdraw)) {
        state = state.copyWith(
            errorMessage: 'Cash Withdraw ka alag invoice banayein');
        return false;
      }
    }

    // Pack ki apni line (apna rate), khule maal ki alag.
    final idx = state.cartItems.indexWhere((i) =>
        i.product.productId == product.productId && i.packId == pack?.id);
    if (idx != -1 && product.isDigital) return false; // qty stays 1
    if (idx != -1) {
      final items = [...state.cartItems];
      items[idx] = items[idx].copyWith(
        quantity:    items[idx].quantity + qty,
        entryMethod: mergeEntryMethod(items[idx].entryMethod, entryMethod),
      );
      state = state.copyWith(cartItems: items);
    } else {
      state = state.copyWith(
        clearCustomer: product.isDigital,
        cartItems: [
          ...state.cartItems,
          CartItem(
            entryMethod:    entryMethod,
            cartId:         const Uuid().v4(),
            packId:         pack?.id,
            product:        pack == null
                ? product
                : product.asPackLine(pack.label, pack.barcode),
            quantity:       qty,
            salePrice:      pack?.unitPriceFor(product.sellingPrice) ??
                product.sellingPrice,
            taxAmount:      0,
            discountAmount: 0,
          ),
        ],
      );
    }
    _resetPayments();
    return true;
  }

  void removeFromCart(String cartId) {
    state = state.copyWith(
      cartItems: state.cartItems.where((i) => i.cartId != cartId).toList(),
    );
    _resetPayments();
  }

  /// `false` = stock kam hai, qty nahi badli.
  bool updateQuantity(String cartId, double qty) {
    if (qty <= 0) return true;
    final item =
        state.cartItems.where((i) => i.cartId == cartId).firstOrNull;
    if (item == null || item.product.isDigital) return true;
    // Qty kam karna hamesha allowed.
    if (qty > item.quantity &&
        !canSell(item.product,
            qtyInCart(item.product.productId, exceptCartId: cartId) + qty)) {
      return _rejectStock(item.product);
    }
    _update(cartId, (i) => i.copyWith(quantity: qty));
    _resetPayments();
    return true;
  }

  void updateSalePrice(String cartId, double price) {
    if (price < 0) return;
    if (_isFeeLine(cartId)) return;
    _update(cartId, (i) => i.copyWith(salePrice: price));
    _resetPayments();
  }

  void updatePurchasePrice(String cartId, double price) {
    if (price < 0) return;
    _update(cartId, (i) {
      // Fee-rule digital lines: amount typed → fee added automatically.
      if (i.product.usesFeeRule) {
        return i.copyWith(
          purchasePriceOverride: price,
          salePrice: price + i.product.feeFor(price),
        );
      }
      return i.copyWith(purchasePriceOverride: price);
    });
    if (state.cartItems.any((i) => i.cartId == cartId && i.product.usesFeeRule)) {
      _resetPayments();
    }
  }

  void updateTax(String cartId, double tax) {
    if (tax < 0) return;
    _update(cartId, (i) => i.copyWith(taxAmount: tax));
    _resetPayments();
  }

  void updateDiscount(String cartId, double dis) {
    if (dis < 0) return;
    if (!_ref.read(canDiscountProvider('sale_invoice'))) return;
    _update(cartId, (i) => i.copyWith(discountAmount: dis));
    _resetPayments();
  }

  /// `false` = is raqam ki qty stock se zyada banti hai.
  bool updateSubTotal(String cartId, double newSubTotal) {
    if (newSubTotal < 0) return true;
    if (_isFeeLine(cartId)) return true;
    final item = state.cartItems.firstWhere((i) => i.cartId == cartId);
    if (item.salePrice <= 0) return true;
    final newQty =
        (newSubTotal - item.taxAmount + item.discountAmount) / item.salePrice;
    if (newQty <= 0) return true;
    if (newQty > item.quantity &&
        !canSell(item.product,
            qtyInCart(item.product.productId, exceptCartId: cartId) + newQty)) {
      return _rejectStock(item.product);
    }
    _update(cartId, (i) => i.copyWith(quantity: newQty));
    _resetPayments();
    return true;
  }

  bool _isFeeLine(String cartId) =>
      state.cartItems.any((i) => i.cartId == cartId && i.product.usesFeeRule);

  void _update(String cartId, CartItem Function(CartItem) fn) {
    state = state.copyWith(
      cartItems: state.cartItems
          .map((i) => i.cartId == cartId ? fn(i) : i)
          .toList(),
    );
  }

  void updateSearch(String query) =>
      state = state.copyWith(searchQuery: query);

  static const _inactiveCreditMsg =
      'Aap apna samaan nahi le sakte, aap ka credit zyada hai. Manager se contact karein taake aap ka account bahal kiya jaye.';

  // ── Payments ──────────────────────────────────────────────
  void _resetPayments() => state = state.copyWith(payments: []);

  updatePayment(String method, double amount) {
    if (state.hasDigital && method != 'cash') return;
    if (method == 'credit' && state.selectedCustomer == null) {
      state = state.copyWith(
          errorMessage: 'Credit payment ke liye customer select karein');
      return;
    }
    if (method == 'credit' && state.selectedCustomer != null &&
        !state.selectedCustomer!.isActive) {
      state = state.copyWith(errorMessage: _inactiveCreditMsg);
      return;
    }
    final existing =
    state.payments.where((p) => p.method != method).toList();
    if (amount > 0) existing.add(PaymentEntry(method: method, amount: amount));
    state = state.copyWith(payments: existing);
  }

  void setQuickPayment(String method) {
    if (state.hasDigital && method != 'cash') return;
    if (method == 'credit' && state.selectedCustomer == null) {
      state = state.copyWith(
          errorMessage: 'Credit payment ke liye customer select karein');
      return;
    }
    if (method == 'credit' && state.selectedCustomer != null &&
        !state.selectedCustomer!.isActive) {
      state = state.copyWith(errorMessage: _inactiveCreditMsg);
      return;
    }
    state = state.copyWith(
      payments: [PaymentEntry(method: method, amount: state.grandTotal)],
    );
  }

  // ── KEY FIX: Extra Customer Payment ──────────────────────
  //
  // Yeh method tab call hota hai jab registered customer
  // sale amount se ZYADA cash deta hai.
  //
  // PEHLE wali galti: direct UPDATE se balance to update
  // hota tha lekin cash counter (installment) nahi hota tha.
  //
  // AB FIX: customer_ledger mein INSERT karo
  //   Trigger 1: fn_customer_payment   → balance  -= extraPayment ✓
  //   Trigger 2: fn_ledger_to_cash_counter → installment += extraPayment ✓
  //
  // NOTE: customerId, customerName, invoiceNo dialog se
  //       PEHLE capture karke pass karo (saveInvoice ke baad
  //       state clear ho jata hai)
  Future<void> applyExtraCustomerPayment({
    required String customerId,
    required String customerName,
    required String invoiceNo,
    required double extraPayment,
  }) async {
    if (extraPayment <= 0) return;
    if (_counterId == null || _counterId!.isEmpty) return;

    try {
      await _ds.applyExtraCustomerPayment(
        storeId:      _storeId,
        counterId:    _counterId!,
        customerId:   customerId,
        customerName: customerName,
        invoiceNo:    invoiceNo,
        extraPayment: extraPayment,
      );

      // Refresh: customer list + cash counter
      _ref.read(customerProvider.notifier).loadCustomers();
      _ref.read(cashCounterProvider.notifier).loadRecords();
    } catch (e) {
      debugPrint('applyExtraCustomerPayment error: $e');
    }
  }

  // ── Hold Invoice ──────────────────────────────────────────
  Future<void> holdCurrentInvoice({String? label}) async {
    if (state.cartItems.isEmpty) return;
    if (!_ref.read(canProvider('held_invoice.view'))) return;
    await _ref.read(heldInvoicesProvider.notifier).holdInvoice(
      invoiceNo:  state.invoiceNo,
      customer:   state.selectedCustomer,
      items:      state.cartItems,
      grandTotal: state.grandTotal,
      label:      label,
    );
    await _clearAndReset();
    state = state.copyWith(successMessage: 'Invoice hold kar diya gaya');
  }

  Future<void> resumeHeldInvoice(HeldInvoice held) async {
    if (!_ref.read(canProvider('held_invoice.edit'))) return;
    if (state.cartItems.isNotEmpty) {
      await holdCurrentInvoice(label: 'Auto-held');
    }
    state = SaleInvoiceState(
      invoiceNo:        held.invoiceNo,
      date:             held.heldAt,
      selectedCustomer: held.customer,
      cartItems:        List.from(held.cartItems),
      payments:         [],
    );
    await _ref
        .read(heldInvoicesProvider.notifier)
        .releaseHold(held.id, discard: false);
    // Held customer ka balance hold karne ke waqt ka snapshot hai — fresh lo.
    await refreshSelectedCustomer();
  }

  // ── Save Invoice ──────────────────────────────────────────
  // previous_amount/new_amount ab datasource mein DB se (FOR UPDATE ke saath)
  // bante hain — caller se nahi aate.
  // payAmount: actual cash+card jo is transaction mein pay hua
  // (customer ho ya walk-in) — sab payment dialog se capture
  // karke pass kiya jata hai (state clear hone se pehle).
  Future<bool> saveInvoice({
    double? payAmount,
  }) async {
    if (state.cartItems.isEmpty) return false;

    // Aakhri check: held invoice ya switch badalne ke baad bhi minus na ho.
    for (final i in state.cartItems) {
      if (!canSell(i.product, qtyInCart(i.product.productId))) {
        return _rejectStock(i.product);
      }
    }

    if (state.hasCreditPayment && state.selectedCustomer == null) {
      state = state.copyWith(
          errorMessage: 'Credit payment ke liye customer select karein');
      return false;
    }
    if (state.hasCreditPayment && state.selectedCustomer != null &&
        !state.selectedCustomer!.isActive) {
      state = state.copyWith(errorMessage: _inactiveCreditMsg);
      return false;
    }
    for (final i in state.cartItems.where((i) => i.product.isDigital)) {
      if (i.salePrice <= 0 || i.purchasePrice <= 0) {
        state = state.copyWith(
            errorMessage:
            '${i.product.name}: sale aur purchase price likhna zaroori hai');
        return false;
      }
      if (i.purchasePrice > i.salePrice) {
        state = state.copyWith(
            errorMessage:
            '${i.product.name}: purchase price sale price se zyada nahi ho sakta');
        return false;
      }
    }
    // Cash Withdraw: cash goes out, nothing is collected here — no payment rows.
    final isWithdraw = state.hasWithdraw;
    if (!isWithdraw && state.payments.isEmpty) {
      state = state.copyWith(errorMessage: 'Payment method select karein');
      return false;
    }
    if (!isWithdraw && !state.isPaymentValid) {
      state = state.copyWith(
          errorMessage:
          'Payment total Rs ${state.totalPaid.toStringAsFixed(0)} grand total '
              'Rs ${state.grandTotal.toStringAsFixed(0)} se match nahi karta');
      return false;
    }
    if (_counterId == null || _counterId!.isEmpty) {
      state = state.copyWith(errorMessage: 'Counter assign nahi — login karein');
      return false;
    }

    state = state.copyWith(isSaving: true);
    try {
      await _ds.saveInvoice(
        storeId:        _storeId,
        counterId:      _counterId!,
        userId:         _userId,
        customerId:     state.selectedCustomer?.id,
        invoiceNo:      state.invoiceNo,
        totalAmount:    state.totalBeforeTax,
        totalDiscount:  state.totalDiscount,
        grandTotal:     state.grandTotal,
        notes:          state.notes,
        items:          state.cartItems,
        payments:       isWithdraw ? const [] : state.payments,
        payAmount:      payAmount,
      );

      await _clearAndReset();

      _ref.read(branchStockProvider.notifier).load();
      _ref.read(customerProvider.notifier).loadCustomers();
      _ref.read(cashCounterProvider.notifier).loadRecords();
      _ref.read(dashboardProvider.notifier).load();

      return true;
    } catch (e) {
      state = state.copyWith(isSaving: false, errorMessage: 'Save error: $e');
      return false;
    }
  }

  Future<void> _clearAndReset() async {
    final no = await _ds.generateInvoiceNo(_storeId);
    state = SaleInvoiceState(
      invoiceNo: no,
      date: DateTime.now(),
      cartItems: [],
      payments:  [],
      isCredit:  state.isCredit,
    );
  }

  void clearCart() {
    state = state.copyWith(
      cartItems:     [],
      clearCustomer: true,
      clearNotes:    true,   // ← ADD
      searchQuery:   '',
      payments:      [],
    );
    _initInvoiceNo();
  }

  void setNotes(String value) {
    state = state.copyWith(notes: value.isEmpty ? null : value);
  }

  void setSaleType(SaleType type) {
    if (type == state.saleType) return;
    if (type == SaleType.saleReturn &&
        !_ref.read(canProvider('sale_return.view'))) {
      return;
    }
    state = SaleInvoiceState(
      invoiceNo: state.invoiceNo,
      date:      DateTime.now(),
      cartItems: [],
      payments:  [],
      saleType:  type,
    );
  }

  void clearError()   => state = state.copyWith(errorMessage: null, clearSuccess: true);
  void clearSuccess() => state = state.copyWith(clearSuccess: true);
}

final saleInvoiceProvider =
StateNotifierProvider<SaleInvoiceNotifier, SaleInvoiceState>(
      (ref) => SaleInvoiceNotifier(ref),
);