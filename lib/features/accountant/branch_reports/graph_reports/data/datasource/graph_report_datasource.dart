import 'package:supabase_flutter/supabase_flutter.dart';
import '../model/graph_report_model.dart';

/// Report ka filter — record, is liye value-equality (provider ki key).
typedef ReportQuery = ({
  String branchId,
  String kind,
  DateTime from,
  DateTime to,
  String search,
  int? weekday,
});

class GraphReportDatasource {
  static const pageSize = 100;

  SupabaseClient get _client => Supabase.instance.client;

  /// [to] wala poora din shamil hota hai.
  Future<GraphReportPage> getPage(ReportQuery q,
      {int offset = 0, int limit = pageSize}) async {
    final response = await _client.rpc(
      'get_branch_report_page',
      params: {
        'p_kind': q.kind,
        'p_store_id': q.branchId,
        'p_from': DateTime(q.from.year, q.from.month, q.from.day)
            .toUtc()
            .toIso8601String(),
        'p_to': DateTime(q.to.year, q.to.month, q.to.day, 23, 59, 59, 999)
            .toUtc()
            .toIso8601String(),
        'p_search': q.search.isEmpty ? null : q.search,
        'p_weekday': q.weekday,
        'p_limit': limit,
        'p_offset': offset,
      },
    );
    return GraphReportPage.fromJson(
        Map<String, dynamic>.from(response as Map));
  }

  /// Poora filtered data (export aur simple reports ke liye).
  Future<GraphReportPage> getAll(ReportQuery q) async {
    const chunk = 1000;
    final first = await getPage(q, limit: chunk);
    final rows = [...first.rows];
    while (rows.length < first.total) {
      final next = await getPage(q, offset: rows.length, limit: chunk);
      if (next.rows.isEmpty) break;
      rows.addAll(next.rows);
    }
    return GraphReportPage(
        total: first.total, totals: first.totals, rows: rows);
  }

  Future<List<Map<String, dynamic>>> getReturnItems(String returnId) =>
      _client
          .from('stock_return_items')
          .select(
              'product_name, unit, quantity_returned, total_cost, total_sale_price')
          .eq('return_id', returnId)
          .isFilter('deleted_at', null)
          .order('product_name');
}
