import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'inventory_value_provider.dart';
import 'overview_summary_provider.dart';

/// Static baseline: 31 Dec 2026 ko Jaga branch ke customers ka total
/// outstanding (jo customers se lena hai). Tracking 1 Jan 2027 se shuru —
/// us din ki value is se compare hogi.
const double kStaticCustomerValue = 3202826.98;
const String kStaticCustomerDate = '31 Dec 2026';

/// Live: Jaga branch ke customers ka total outstanding (balance > 0),
/// accountant dashboard ke "outstanding" jaisa.
final liveCustomerValueProvider =
    FutureProvider.autoDispose<double>((ref) async {
  final fast = await ref.watch(overviewSummaryProvider.future);
  if (fast != null) return fast.customer;
  final db = Supabase.instance.client;
  var total = 0.0, from = 0;
  const size = 1000;
  while (true) {
    final rows = await db
        .from('customer')
        .select('id, balance')
        .eq('store_id', kOverviewBranchId)
        .filter('deleted_at', 'is', null)
        .gt('balance', 0)
        .order('id')
        .range(from, from + size - 1) as List;
    for (final r in rows) {
      total += (r['balance'] as num?)?.toDouble() ?? 0;
    }
    if (rows.length < size) break;
    from += size;
  }
  return total;
});
