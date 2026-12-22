import 'dart:math';

import 'package:postgres/postgres.dart';

import '../../../../../core/service/db/db_service.dart';
import '../model/sale_invoice_model.dart';

class SaleInvoiceDatasource {

  Future<String> generateInvoiceNo(String storeId) async {
    final conn = await DataBaseService.getConnection();
    final result = await conn.execute(
      Sql.named('SELECT fn_next_invoice_number(@storeId::uuid)'),
      parameters: {'storeId': storeId},
    );
    return result.first.toColumnMap().values.first.toString();
  }

  Future<String> saveInvoice({
    required String             storeId,
    required String             counterId,
    required String             userId,
    required String?            customerId,
    required String             invoiceNo,
    required double             totalAmount,
    required double             totalDiscount,
    required double             grandTotal,
    required List<CartItem>     items,
    required List<PaymentEntry> payments,
    required String?            notes,
    double?                     payAmount,
  }) async {
    final conn = await DataBaseService.getConnection();
    late String invoiceId;

    await conn.runTx((tx) async {

      // ── 0. Customer balance snapshot (DB se, lock ke saath) ──
      // previous_amount / new_amount cached CustomerModel se nahi, balki
      // is transaction mein customer row ko FOR UPDATE lock kar ke asli
      // DB balance se banate hain. Lock commit tak rehta hai, is liye
      // doosra counter beech mein balance nahi badal sakta.
      double? previousAmount;
      double? newAmount;
      if (customerId != null) {
        final balRow = await tx.execute(
          Sql.named('SELECT balance FROM public.customer '
              'WHERE id = @customerId::uuid FOR UPDATE'),
          parameters: {'customerId': customerId},
        );
        if (balRow.isEmpty) {
          throw StateError('Customer nahi mila: $customerId');
        }
        previousAmount = double.parse(
            balRow.first.toColumnMap()['balance'].toString());
        newAmount = computeInvoiceNewBalance(
          previousBalance: previousAmount,
          creditAmount: payments
              .where((p) => p.method == 'credit' && p.amount > 0)
              .fold<double>(0, (s, p) => s + p.amount),
          grandTotal: grandTotal,
          payAmount: payAmount,
        );
      }

      // ── 1. Invoice insert ──────────────────────────────
      final result = await tx.execute(
        Sql.named('''
    INSERT INTO public.sale_invoices (
      store_id, counter_id, user_id, customer_id,
      invoice_no, total_amount, total_discount, grand_total,
      notes, status, previous_amount, new_amount, pay_amount
    ) VALUES (
      @storeId::uuid, @counterId::uuid, @userId::uuid,
      ${customerId != null ? '@customerId::uuid' : 'NULL'},
      @invoiceNo, @totalAmount, @totalDiscount, @grandTotal,
      @notes, 'completed',
      ${previousAmount != null ? '@previousAmount' : 'NULL'},
      ${newAmount      != null ? '@newAmount'      : 'NULL'},
      ${payAmount      != null ? '@payAmount'      : 'NULL'}
    )
    RETURNING id
  '''),
        parameters: {
          'storeId':       storeId,
          'counterId':     counterId,
          'userId':        userId,
          if (customerId     != null) 'customerId':     customerId,
          'invoiceNo':     invoiceNo,
          'totalAmount':   totalAmount,
          'totalDiscount': totalDiscount,
          'grandTotal':    grandTotal,
          'notes':         notes,
          if (previousAmount != null) 'previousAmount': previousAmount,
          if (newAmount      != null) 'newAmount':      newAmount,
          if (payAmount      != null) 'payAmount':      payAmount,
        },
      );
      invoiceId = result.first.toColumnMap()['id'].toString();

      // ── 2. Items insert ────────────────────────────────
      for (final item in items) {
        await tx.execute(
          Sql.named('''
            INSERT INTO public.sale_invoice_items (
              invoice_id, product_id, product_name, sku, barcode,
              sale_price, purchase_price, quantity, subtotal, discount, total_amount,
              entry_method
            ) VALUES (
              @invoiceId::uuid, @productId::uuid, @productName,
              @sku, @barcode, @salePrice, @purchasePrice, @quantity,
              @subtotal, @discount, @totalAmount, @entryMethod
            )
          '''),
          parameters: {
            'invoiceId':     invoiceId,
            'productId':     item.product.productId,
            'productName':   item.product.name,
            'sku':           item.product.sku,
            'barcode':       item.product.barcode,
            'salePrice':     item.salePrice,
            'purchasePrice': item.purchasePrice,
            'quantity':      item.quantity,
            'subtotal':      item.salePrice * item.quantity,
            'discount':      item.discountAmount,
            'totalAmount':   item.subTotal,
            'entryMethod':   item.entryMethod,
          },
        );
      }

      // ── 3. Payments insert ─────────────────────────────
      for (final payment in payments) {
        if (payment.amount <= 0) continue;
        await tx.execute(
          Sql.named('''
            INSERT INTO public.sale_invoice_payments (
              invoice_id, store_id, counter_id, payment_method, amount
            ) VALUES (
              @invoiceId::uuid, @storeId::uuid, @counterId::uuid,
              @method, @amount
            )
          '''),
          parameters: {
            'invoiceId': invoiceId,
            'storeId':   storeId,
            'counterId': counterId,
            'method':    payment.method,
            'amount':    payment.amount,
          },
        );
      }

      // customer.balance is updated automatically by a DB trigger on
      // sale_invoice_payments insert (see step 3) — same pattern as
      // sale_return_datasource.dart. Do not update it manually here,
      // it double-counts the credit amount.
    });

    return invoiceId;
  }

  /// Invoice save hone ke baad customer ka balance (invoice ka `new_amount`).
  ///
  /// = purana balance + is invoice ka udhaar − extra wasooli
  /// (jab customer grand total se zyada deta hai, extra purane udhaar mein
  /// lagta hai, utna hi jitna balance hai). Kabhi negative nahi.
  static double computeInvoiceNewBalance({
    required double previousBalance,
    required double creditAmount,
    required double grandTotal,
    double? payAmount,
  }) {
    final extra = payAmount == null
        ? 0.0
        : (payAmount - grandTotal).clamp(0.0, max(0.0, previousBalance));
    return max(0.0, previousBalance + creditAmount - extra);
  }

  Future<void> applyExtraCustomerPayment({
    required String storeId,
    required String counterId,
    required String customerId,
    required String customerName,
    required String invoiceNo,
    required double extraPayment,
  }) async {
    if (extraPayment <= 0) return;

    final conn = await DataBaseService.getConnection();

    await conn.execute(
      Sql.named('''
        INSERT INTO public.customer_ledger (
          store_id, customer_id, customer_name,
          counter_id, pay_amount, notes
        ) VALUES (
          @storeId::uuid, @customerId::uuid, @customerName,
          @counterId::uuid, @payAmount, @notes
        )
      '''),
      parameters: {
        'storeId':      storeId,
        'customerId':   customerId,
        'customerName': customerName,
        'counterId':    counterId,
        'payAmount':    extraPayment,
        'notes':        'Payment: $invoiceNo',
      },
    );
  }

  Future<List<Map<String, dynamic>>> getAll(String storeId) async {
    final conn = await DataBaseService.getConnection();
    final result = await conn.execute(
      Sql.named('''
        SELECT
          si.id, si.invoice_no, si.invoice_date,
          si.total_amount, si.total_discount, si.grand_total,
          si.status, si.notes,
          c.name          AS customer_name,
          c.phone         AS customer_phone,
          u.full_name     AS cashier_name,
          co.counter_name,
          COALESCE(SUM(CASE WHEN p.payment_method = 'cash'   THEN p.amount ELSE 0 END), 0) AS cash_amount,
          COALESCE(SUM(CASE WHEN p.payment_method = 'card'   THEN p.amount ELSE 0 END), 0) AS card_amount,
          COALESCE(SUM(CASE WHEN p.payment_method = 'credit' THEN p.amount ELSE 0 END), 0) AS credit_amount
        FROM public.sale_invoices si
        LEFT JOIN public.customer       c  ON c.id  = si.customer_id
        LEFT JOIN public.branch_users   u  ON u.id  = si.user_id
        LEFT JOIN public.branch_counter co ON co.id = si.counter_id
        LEFT JOIN public.sale_invoice_payments p ON p.invoice_id = si.id
        WHERE si.store_id   = @storeId
          AND si.deleted_at IS NULL
        GROUP BY si.id, c.name, c.phone, u.full_name, co.counter_name
        ORDER BY si.invoice_date DESC
      '''),
      parameters: {'storeId': storeId},
    );
    return result.map((r) => r.toColumnMap()).toList();
  }
}