import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'inventory_value_provider.dart' show kOverviewBranchId;

/// Ek RPC (`get_overview_summary`, supabase/migrations/2026_12_31_overview_
/// summary.sql) mein inventory, customer aur dono mahino ka sale/profit.
/// Sab server par indexes se — client par page-by-page nahi.
/// RPC abhi DB mein na ho to null → purane (slow) providers fallback karte hain.
class OverviewSummary {
  final double inventory, customer;
  final double lastSale, lastReturns, lastProfit;
  final double curSale, curReturns, curProfit;
  final DateTime lastFrom, lastTo, curFrom, curTo;
  const OverviewSummary({
    required this.inventory,
    required this.customer,
    required this.lastSale,
    required this.lastReturns,
    required this.lastProfit,
    required this.curSale,
    required this.curReturns,
    required this.curProfit,
    required this.lastFrom,
    required this.lastTo,
    required this.curFrom,
    required this.curTo,
  });
}

double _n(dynamic v) => v == null ? 0 : (v as num).toDouble();

final overviewSummaryProvider =
    FutureProvider.autoDispose<OverviewSummary?>((ref) async {
  final now = DateTime.now();
  final curFrom = DateTime(now.year, now.month, 1);
  final lastFrom = DateTime(now.year, now.month - 1, 1);
  final lastTo = curFrom.subtract(const Duration(milliseconds: 1));
  try {
    final res =
        await Supabase.instance.client.rpc('get_overview_summary', params: {
      'p_store': kOverviewBranchId,
      'p_last_from': lastFrom.toUtc().toIso8601String(),
      'p_last_to': lastTo.toUtc().toIso8601String(),
      'p_cur_from': curFrom.toUtc().toIso8601String(),
      'p_cur_to': now.toUtc().toIso8601String(),
    });
    final m = (res is List ? res.first : res) as Map<String, dynamic>;
    return OverviewSummary(
      inventory: _n(m['inventory_value']),
      customer: _n(m['customer_value']),
      lastSale: _n(m['last_sale']),
      lastReturns: _n(m['last_returns']),
      lastProfit: _n(m['last_profit']),
      curSale: _n(m['cur_sale']),
      curReturns: _n(m['cur_returns']),
      curProfit: _n(m['cur_profit']),
      lastFrom: lastFrom,
      lastTo: lastTo,
      curFrom: curFrom,
      curTo: now,
    );
  } catch (_) {
    return null; // RPC maujood nahi — fallback
  }
});
