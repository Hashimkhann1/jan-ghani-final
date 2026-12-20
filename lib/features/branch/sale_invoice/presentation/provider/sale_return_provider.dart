import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/features/branch/cash_counter/presentation/provider/cash_counter_provider.dart';
import 'package:jan_ghani_final/features/branch/customer/presentation/provider/customer_provider.dart';
import 'package:uuid/uuid.dart';
import '../../../authentication/presentation/provider/auth_provider.dart';
import '../../../permissions/presentation/provider/permissions_provider.dart';
import '../../../branch_stock_inventory/data/model/branch_stock_model.dart';
import '../../../branch_stock_inventory/presentation/provider/branch_stock_inventory_provider.dart';
import '../../../customer/data/model/customer_model.dart';
import '../../../dashboard/presentation/provider/dashboard_provider.dart';
import '../../data/datasource/sale_return_datasource.dart';
import '../../data/model/pack_barcode_model.dart';
import '../../data/model/sale_invoice_model.dart'; // PaymentEntry, entry method
import '../../data/model/sale_return_model.dart';

class SaleReturnNotifier extends StateNotifier<SaleReturnState> {
  final SaleReturnDatasource _ds;
  final Ref _ref;

  SaleReturnNotifier(this._ref)
      : _ds = SaleReturnDatasource(),
        super(SaleReturnState(
        returnNo: 'RET-...',
        date: DateTime.now(),
      )) {
    _initReturnNo();
  }

  String get _storeId =>
      _ref
          .read(authProvider)
          .storeId;

  String? get _counterId =>
      _ref
          .read(authProvider)
          .counterId;

  String get _userId =>
      _ref
          .read(authProvider)
          .userId;

  Future<void> _initReturnNo() async {
    try {
      final no = await _ds.generateReturnNo(_storeId);
      state = state.copyWith(returnNo: no);
    } catch (_) {}
  }

  // ── Customer ──────────────────────────────────────────────────
  void selectCustomer(CustomerModel? customer) {
    state = state.copyWith(
      selectedCustomer: customer,
      clearCustomer: customer == null,
    );
    // Customer remove → credit payments bhi remove
    if (customer == null) {
      final updated = state.payments.where((p) => p.method != 'credit')
          .toList();
      state = state.copyWith(payments: updated);
    }
  }

  // ── Cart ───────────────────────────────────────────────────────
  /// [pack] diya ho to [qty] = kitne pack.
  void addToCart(BranchStockModel product,
      {double qty = 1,
      String entryMethod = kEntryManual,
      PackBarcode? pack}) {
    if (product.isDigital) {
      state = state.copyWith(
          errorMessage: 'Digital product ka return nahi ho sakta');
      return;
    }
    final baseQty = pack == null ? qty : qty * pack.qty;
    final idx = state.cartItems.indexWhere((i) =>
        i.product.productId == product.productId && i.packId == pack?.id);

    if (idx != -1) {
      final items = [...state.cartItems];
      items[idx] = items[idx].copyWith(
        quantity:    items[idx].quantity + baseQty,
        entryMethod: mergeEntryMethod(items[idx].entryMethod, entryMethod),
      );
      state = state.copyWith(cartItems: items);
    } else {
      state = state.copyWith(
        cartItems: [
          ...state.cartItems,
          ReturnCartItem(
            entryMethod: entryMethod,
            cartId: const Uuid().v4(),
            packId: pack?.id,
            product: pack == null
                ? product
                : product.asPackLine(pack.label, pack.barcode),
            quantity: baseQty,
            returnPrice: pack?.unitPriceFor(product.sellingPrice) ??
                product.sellingPrice,
          ),
        ],
      );
    }
    _resetPayments();
  }

  void removeFromCart(String cartId) {
    state = state.copyWith(
      cartItems: state.cartItems.where((i) => i.cartId != cartId).toList(),
    );
    _resetPayments();
  }

  void updateQuantity(String cartId, double qty) {
    if (qty <= 0) return;
    state = state.copyWith(
      cartItems: state.cartItems
          .map((i) => i.cartId == cartId ? i.copyWith(quantity: qty) : i)
          .toList(),
    );
    _resetPayments();
  }

  void updateReturnPrice(String cartId, double price) {
    if (price < 0) return;
    state = state.copyWith(
      cartItems: state.cartItems
          .map((i) => i.cartId == cartId ? i.copyWith(returnPrice: price) : i)
          .toList(),
    );
    _resetPayments();
  }

  void updateDiscount(String cartId, double dis) {
    if (dis < 0) return;
    if (!_ref.read(canDiscountProvider('sale_return'))) return;
    state = state.copyWith(
      cartItems: state.cartItems
          .map((i) => i.cartId == cartId ? i.copyWith(discountAmount: dis) : i)
          .toList(),
    );
    _resetPayments();
  }

  // ✅ NEW — Sale Invoice wali updateSubTotal logic, Sale Return ke liye
  // (Return mein tax nahi hota, isliye formula: qty = (subtotal + discount) / price)
  void updateSubTotal(String cartId, double newSubTotal) {
    if (newSubTotal < 0) return;
    final item = state.cartItems.firstWhere((i) => i.cartId == cartId);
    if (item.returnPrice <= 0) return;
    final newQty = (newSubTotal + item.discountAmount) / item.returnPrice;
    if (newQty <= 0) return;
    state = state.copyWith(
      cartItems: state.cartItems
          .map((i) => i.cartId == cartId ? i.copyWith(quantity: newQty) : i)
          .toList(),
    );
    _resetPayments();
  }

  void updateSearch(String q) => state = state.copyWith(searchQuery: q);

  // ── Payments (same logic as SaleInvoiceNotifier) ───────────────
  void _resetPayments() => state = state.copyWith(payments: []);

  void updatePayment(String method, double amount) {
    if (method == 'credit' && state.selectedCustomer == null) {
      state = state.copyWith(
          errorMessage: 'Credit refund ke liye customer select karein');
      return;
    }
    final existing = state.payments.where((p) => p.method != method).toList();
    if (amount > 0) existing.add(PaymentEntry(method: method, amount: amount));
    state = state.copyWith(payments: existing);
  }

  // ── Save Return ────────────────────────────────────────────────
  Future<bool> saveReturn({
    double? previousAmount,
    double? newAmount,
    double? payAmount,
  }) async {
    if (state.cartItems.isEmpty) return false;

    if (!_ref.read(canProvider('sale_return.create'))) {
      state = state.copyWith(
          errorMessage: 'Aap ko sale return save karne ki permission nahi hai');
      return false;
    }

    if (state.hasCreditPayment && state.selectedCustomer == null) {
      state = state.copyWith(
          errorMessage: 'Credit refund ke liye customer select karein');
      return false;
    }
    if (state.payments.isEmpty) {
      state = state.copyWith(errorMessage: 'Payment method select karein');
      return false;
    }
    if (!state.isPaymentValid) {
      state = state.copyWith(
          errorMessage:
          'Payment total Rs ${state.totalPaid.toStringAsFixed(
              0)} grand total se match nahi karta');
      return false;
    }
    if (_counterId == null || _counterId!.isEmpty) {
      state =
          state.copyWith(errorMessage: 'Counter assign nahi — login karein');
      return false;
    }

    state = state.copyWith(isSaving: true);
    try {
      await _ds.saveReturn(
        storeId: _storeId,
        counterId: _counterId!,
        userId: _userId,
        customerId: state.selectedCustomer?.id,
        returnNo: state.returnNo,
        refundType: state.refundTypeForDb,
        totalAmount: state.totalBeforeTax,
        totalDiscount: state.totalDiscount,
        grandTotal: state.grandTotal,
        items: state.cartItems,
        payments: state.payments,
        previousAmount: previousAmount,
        newAmount: newAmount,
        payAmount: payAmount,
      );

      _ref.read(branchStockProvider.notifier).load();
      _ref.read(customerProvider.notifier).loadCustomers();
      _ref.read(cashCounterProvider.notifier).loadRecords();
      _ref.read(dashboardProvider.notifier).load();

      final no = await _ds.generateReturnNo(_storeId);
      state = SaleReturnState(
          returnNo: no, date: DateTime.now(), isCredit: state.isCredit);
      return true;
    } catch (e) {
      state = state.copyWith(isSaving: false, errorMessage: 'Save error: $e');
      return false;
    }
  }

  void clearCart() {
    state = state.copyWith(
      cartItems: [],
      searchQuery: '',
      payments: [],
      clearCustomer: true,
    );
    _initReturnNo();
  }

  void setCredit(bool value) =>
      state = state.copyWith(isCredit: value, payments: []);

  void clearError() => state = state.copyWith(errorMessage: null);
}

final saleReturnProvider =
StateNotifierProvider<SaleReturnNotifier, SaleReturnState>(
      (ref) => SaleReturnNotifier(ref),
);