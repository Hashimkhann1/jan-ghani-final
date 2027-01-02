import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Static baseline: 31 Dec 2026 (din ke end tak) ko suppliers ko dena total.
/// supplier_ledger mein har supplier ki us tareekh tak ki aakhri entry ka
/// balance_after jama hota hai. Ek session mein sirf ek baar nikalta hai.
final DateTime kStaticSupplierCutoff = DateTime(2027, 1, 1);

final staticSupplierValueProvider = FutureProvider<double>((ref) async {
  final db = Supabase.instance.client;
  final cutoff = kStaticSupplierCutoff.toUtc().toIso8601String();
  final seen = <String>{};
  var total = 0.0, from = 0;
  const size = 1000;
  while (true) {
    final rows = await db
        .from('supplier_ledger')
        .select('supplier_id, balance_after')
        .lt('created_at', cutoff)
        .order('supplier_id')
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .range(from, from + size - 1) as List;
    for (final r in rows) {
      // Har supplier ki pehli row = us tareekh tak ki aakhri entry.
      if (seen.add(r['supplier_id'].toString())) {
        total += ((r['balance_after'] as num?) ?? 0).toDouble();
      }
    }
    if (rows.length < size) break;
    from += size;
  }
  return total;
});

/// Live: suppliers ka total outstanding (humein dena hai).
final liveSupplierValueProvider =
    FutureProvider.autoDispose<double>((ref) async {
  final db = Supabase.instance.client;
  var total = 0.0, from = 0;
  const size = 1000;
  while (true) {
    final rows = await db
        .from('suppliers')
        .select('id, outstanding_balance')
        .filter('deleted_at', 'is', null)
        .order('id')
        .range(from, from + size - 1) as List;
    for (final r in rows) {
      total += ((r['outstanding_balance'] as num?) ?? 0).toDouble();
    }
    if (rows.length < size) break;
    from += size;
  }
  return total;
});
