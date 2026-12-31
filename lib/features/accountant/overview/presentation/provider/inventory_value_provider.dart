import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'overview_summary_provider.dart';

/// Overview sirf Jaga branch (BR-001, Jaga Korona) ka hai — koi doosri branch
/// ya warehouse shamil nahi.
const String kOverviewBranchId = '09ed6ad4-373d-4afb-a7fb-badb1e72e9e3';

/// Static baseline: 31 Dec 2026 ko Jaga branch ki inventory value (purchase
/// price par). Ye number fix hai — live value is se compare hoti hai.
const double kStaticInventoryValue = 1719304.08;
const String kStaticInventoryDate = '31 Dec 2026';

double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();

/// Live inventory value = sirf Jaga branch (stock × purchase_price, delete
/// products ke bina).
final liveInventoryValueProvider =
    FutureProvider.autoDispose<double>((ref) async {
  final fast = await ref.watch(overviewSummaryProvider.future);
  if (fast != null) return fast.inventory;

  // Fallback (RPC nahi): client par page-by-page.
  final db = Supabase.instance.client;

  // Warehouse mein delete hue products — branch value se bahar.
  final deleted = <String>{};
  final delRows = await db
      .from('warehouse_products')
      .select('id')
      .not('deleted_at', 'is', null) as List;
  for (final r in delRows) {
    deleted.add(r['id'].toString());
  }

  var branch = 0.0, from = 0;
  const size = 1000;
  while (true) {
    final rows = await db
        .from('branch_stock_inventory')
        .select('id, product_id, stock, purchase_price')
        .eq('store_id', kOverviewBranchId)
        .filter('deleted_at', 'is', null)
        .order('id')
        .range(from, from + size - 1) as List;
    for (final r in rows) {
      if (deleted.contains(r['product_id'].toString())) continue;
      branch += _d(r['stock']) * _d(r['purchase_price']);
    }
    if (rows.length < size) break;
    from += size;
  }

  return branch;
});

/// Warehouse static baseline: 31 Dec 2026 ko sab warehouses ki inventory value
/// (purchase price par). Fix number — live value is se alag dikhti hai.
const double kStaticWarehouseValue = 29214.52;

/// Live warehouse inventory value (warehouse_inventory_summary_v, saare
/// warehouses ka purchase value).
final liveWarehouseValueProvider =
    FutureProvider.autoDispose<double>((ref) async {
  final rows = await Supabase.instance.client
      .from('warehouse_inventory_summary_v')
      .select('total_purchase_value') as List;
  return rows.fold<double>(0, (a, r) => a + _d(r['total_purchase_value']));
});
