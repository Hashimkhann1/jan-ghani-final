import 'package:flutter_test/flutter_test.dart';
import 'package:jan_ghani_final/features/branch/customer_ledger/data/datasource/customer_ledger_remote_datasource.dart';
import 'package:jan_ghani_final/features/branch/sale_invoice/data/datasource/sale_invoice_datasource.dart';

void main() {
  group('Invoice new balance (DB balance + credit - extra)', () {
    test('pure credit bill adds to fresh balance', () {
      expect(
        SaleInvoiceDatasource.computeInvoiceNewBalance(
            previousBalance: 1000, creditAmount: 30, grandTotal: 30, payAmount: 0),
        1030,
      );
    });
    test('fully paid cash bill leaves balance unchanged', () {
      expect(
        SaleInvoiceDatasource.computeInvoiceNewBalance(
            previousBalance: 500, creditAmount: 0, grandTotal: 100, payAmount: 100),
        500,
      );
    });
    test('extra payment is applied to old balance, capped at balance', () {
      expect(
        SaleInvoiceDatasource.computeInvoiceNewBalance(
            previousBalance: 500, creditAmount: 0, grandTotal: 100, payAmount: 300),
        300,
      );
      expect(
        SaleInvoiceDatasource.computeInvoiceNewBalance(
            previousBalance: 50, creditAmount: 0, grandTotal: 100, payAmount: 900),
        0,
      );
    });
  });

  group('Ledger edit is delta based', () {
    test('lowering the payment puts the difference back on the CURRENT balance', () {
      // Entry: previous 1000, paid 400 -> new 600. Meanwhile a new credit bill
      // raised the real balance to 900 (stale client would have written 600+...).
      final r = CustomerLedgerRemoteDataSource.computeLedgerEdit(
          previousAmount: 1000, oldNewAmount: 600, newPayAmount: 300, currentBalance: 900);
      expect(r.ledgerNewAmount, 700);
      expect(r.customerBalance, 1000); // 900 + 400 - 300
    });
    test('raising the payment past previous clamps at previous', () {
      final r = CustomerLedgerRemoteDataSource.computeLedgerEdit(
          previousAmount: 1000, oldNewAmount: 600, newPayAmount: 5000, currentBalance: 600);
      expect(r.ledgerNewAmount, 0);
      expect(r.customerBalance, 0);
    });
    test('balance never goes negative', () {
      final r = CustomerLedgerRemoteDataSource.computeLedgerEdit(
          previousAmount: 100, oldNewAmount: 100, newPayAmount: 100, currentBalance: 20);
      expect(r.customerBalance, 0);
    });
  });
}
