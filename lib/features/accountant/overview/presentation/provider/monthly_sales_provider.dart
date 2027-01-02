import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../branch_reports/accountant_dashboard/data/datasource/accountant_dashboard_datasource.dart';
import '../../../branch_reports/common/special_products.dart';
import 'inventory_value_provider.dart';
import 'overview_summary_provider.dart';

/// Ek mahine ka Jaga branch ka total.
class MonthTotals {
  final double sale; // total sale (special Digital/PMG invoices ke bina)
  final double returns; // sale returns
  final double profit; // gross profit (returns ke baad)
  final DateTime from;
  final DateTime to;
  const MonthTotals({
    required this.sale,
    required this.returns,
    required this.profit,
    required this.from,
    required this.to,
  });

  /// Net sale = sale − returns.
  double get netSale => sale - returns;
}

class MonthlyOverview {
  final MonthTotals last;
  final MonthTotals current;
  const MonthlyOverview({required this.last, required this.current});
}

double _n(dynamic v) => v == null ? 0 : (v as num).toDouble();

/// Range mein Digital / PMG products ke returns: (amount, profit).
Future<({double amount, double profit})> _specialReturns(
    String branchId, Set<String> ids, DateTime from, DateTime to) async {
  if (ids.isEmpty) return (amount: 0.0, profit: 0.0);
  final db = Supabase.instance.client;
  var amount = 0.0, profit = 0.0, start = 0;
  const size = 1000;
  while (true) {
    final rows = await db
        .from('sale_return_items')
        .select('id, sale_price, purchase_price, quantity, discount, '
            'sale_returns!inner(store_id, status, deleted_at, return_date)')
        .inFilter('product_id', ids.toList())
        .eq('sale_returns.store_id', branchId)
        .eq('sale_returns.status', 'completed')
        .filter('sale_returns.deleted_at', 'is', null)
        .gte('sale_returns.return_date', from.toUtc().toIso8601String())
        .lte('sale_returns.return_date', to.toUtc().toIso8601String())
        .order('id')
        .range(start, start + size - 1) as List;
    for (final r in rows) {
      final q = _n(r['quantity']), d = _n(r['discount']);
      amount += _n(r['sale_price']) * q - d;
      profit += (_n(r['sale_price']) - _n(r['purchase_price'])) * q - d;
    }
    if (rows.length < size) break;
    start += size;
  }
  return (amount: amount, profit: profit);
}

/// Sirf PHYSICAL products: Digital services aur Pull PMG sale, return aur
/// profit teeno se bahar.
Future<MonthTotals> _month(
    List<String> branchIds, DateTime from, DateTime to) async {
  final all = await Future.wait(branchIds.map((id) async {
    final d = await AccountantBranchDashboardDatasource(branchId: id)
        .getDashboard(fromDate: from, toDate: to);
    final sp = await loadSpecialProductIds(Supabase.instance.client, id);
    final sr = await _specialReturns(id, {...sp.digital, ...sp.pmg}, from, to);
    return (d: d, sr: sr);
  }));
  var sale = 0.0, ret = 0.0, profit = 0.0;
  for (final x in all) {
    // totalSale pehle se special invoices ke bina hai.
    sale += x.d.totalSale;
    ret += x.d.totalSaleReturn - x.sr.amount;
    // grossProfit = physical + PMG + digital (returns minus) → special nikalo,
    // aur special returns ka profit wapas jodo (wo gross mein minus ho chuka).
    profit += x.d.grossProfit - x.d.pmgProfit - x.d.digitalProfit + x.sr.profit;
  }
  return MonthTotals(
      sale: sale, returns: ret, profit: profit, from: from, to: to);
}

/// Pichla mahina (poora) aur current mahina (1 tareekh se abhi tak).
final monthlyOverviewProvider =
    FutureProvider.autoDispose<MonthlyOverview>((ref) async {
  final fast = await ref.watch(overviewSummaryProvider.future);
  if (fast != null) {
    return MonthlyOverview(
      last: MonthTotals(
          sale: fast.lastSale,
          returns: fast.lastReturns,
          profit: fast.lastProfit,
          from: fast.lastFrom,
          to: fast.lastTo),
      current: MonthTotals(
          sale: fast.curSale,
          returns: fast.curReturns,
          profit: fast.curProfit,
          from: fast.curFrom,
          to: fast.curTo),
    );
  }
  const ids = [kOverviewBranchId];

  final now = DateTime.now();
  final thisStart = DateTime(now.year, now.month, 1);
  final lastStart = DateTime(now.year, now.month - 1, 1);
  final lastEnd = thisStart.subtract(const Duration(milliseconds: 1));

  final res = await Future.wait([
    _month(ids, lastStart, lastEnd),
    _month(ids, thisStart, now),
  ]);
  return MonthlyOverview(last: res[0], current: res[1]);
});

/// Mahana targets (Rs). Badalne ho to yahan.
const double kMonthlySaleTarget = 4000000; // 40 lakh
const double kMonthlyProfitTarget = 600000; // 6 lakh

/// Trend chart ki shuruaat: 1 July 2026.
final DateTime kTrendFrom = DateTime(2026, 7, 1);

/// Har mahine ka net sale (sale − returns) aur profit, July se ab tak.
final monthlyTrendProvider =
    FutureProvider.autoDispose<List<MonthTotals>>((ref) async {
  final now = DateTime.now();
  final months = <DateTime>[];
  for (var d = kTrendFrom;
      !d.isAfter(DateTime(now.year, now.month, 1));
      d = DateTime(d.year, d.month + 1, 1)) {
    months.add(d);
  }

  Future<MonthTotals> one(DateTime start) async {
    final next = DateTime(start.year, start.month + 1, 1);
    final end = next.isAfter(now)
        ? now
        : next.subtract(const Duration(milliseconds: 1));
    try {
      // Server-side RPC (fast, indexes par).
      final res =
          await Supabase.instance.client.rpc('overview_period', params: {
        'p_store': kOverviewBranchId,
        'p_from': start.toUtc().toIso8601String(),
        'p_to': end.toUtc().toIso8601String(),
      });
      final m = (res is List ? res.first : res) as Map<String, dynamic>;
      return MonthTotals(
          sale: _n(m['sale']),
          returns: _n(m['returns']),
          profit: _n(m['profit']),
          from: start,
          to: end);
    } catch (_) {
      // RPC nahi — purana (slow) tareeqa.
      return _month(const [kOverviewBranchId], start, end);
    }
  }

  // Ek ek mahina (parallel nahi) — DB par load na pade, baaqi cards timeout
  // na hon.
  final out = <MonthTotals>[];
  for (final m in months) {
    out.add(await one(m));
  }
  return out;
});
