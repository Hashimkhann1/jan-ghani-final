import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'inventory_value_provider.dart' show kOverviewBranchId;

/// Naye customers ginne ki shuruaat: 1 Dec 2026 (local).
final DateTime kNewCustomersFrom = DateTime(2026, 12, 1);

/// Naye customers ka target (1 Dec 2026 ke baad).
const int kNewCustomersTarget = 36;

class NewCustomersSummary {
  final int count;
  final double creditTaken; // inki credit sales
  final double recovered; // inki ledger payments (recovery)
  final double balance; // inka abhi ka actual balance
  const NewCustomersSummary({
    required this.count,
    required this.creditTaken,
    required this.recovered,
    required this.balance,
  });

  /// Credit − recovery.
  double get remaining => creditTaken - recovered;
}

double _n(dynamic v) => v == null ? 0 : (v as num).toDouble();

/// Jaga branch ke wo customers jin ka account 1 Dec ke baad bana.
final newCustomersProvider =
    FutureProvider.autoDispose<NewCustomersSummary>((ref) async {
  final db = Supabase.instance.client;
  final custs = await db
      .from('customer')
      .select('id, balance')
      .eq('store_id', kOverviewBranchId)
      .filter('deleted_at', 'is', null)
      .gte('created_at', kNewCustomersFrom.toUtc().toIso8601String()) as List;

  if (custs.isEmpty) {
    return const NewCustomersSummary(
        count: 0, creditTaken: 0, recovered: 0, balance: 0);
  }
  final ids = custs.map((c) => c['id'].toString()).toList();
  final balance = custs.fold<double>(0, (a, c) => a + _n(c['balance']));

  final pays = await db
      .from('sale_invoice_payments')
      .select('amount, sale_invoices!inner(customer_id, status, deleted_at)')
      .eq('payment_method', 'credit')
      .inFilter('sale_invoices.customer_id', ids)
      .eq('sale_invoices.status', 'completed')
      .filter('sale_invoices.deleted_at', 'is', null) as List;
  final credit = pays.fold<double>(0, (a, p) => a + _n(p['amount']));

  final led = await db
      .from('customer_ledger')
      .select('pay_amount')
      .inFilter('customer_id', ids)
      .filter('deleted_at', 'is', null) as List;
  final recovered = led.fold<double>(0, (a, l) => a + _n(l['pay_amount']));

  return NewCustomersSummary(
    count: custs.length,
    creditTaken: credit,
    recovered: recovered,
    balance: balance,
  );
});
