import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasource/graph_report_datasource.dart';
import '../../data/model/graph_report_model.dart';

class GraphReportState {
  final GraphReportPage data;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;

  const GraphReportState({
    this.data = const GraphReportPage(),
    this.isLoading = true,
    this.isLoadingMore = false,
    this.error,
  });
}

/// Pehla page load karta hai; scroll par [loadMore] agla page jorta hai.
class GraphReportNotifier extends StateNotifier<GraphReportState> {
  GraphReportNotifier(this.query) : super(const GraphReportState()) {
    load();
  }

  final ReportQuery query;
  final _ds = GraphReportDatasource();

  Future<void> load() async {
    state = const GraphReportState();
    try {
      final data = await _ds.getPage(query);
      if (mounted) state = GraphReportState(data: data, isLoading: false);
    } catch (e) {
      if (mounted) {
        state = GraphReportState(isLoading: false, error: 'Error: $e');
      }
    }
  }

  Future<void> loadMore() async {
    final data = state.data;
    if (state.isLoading ||
        state.isLoadingMore ||
        data.rows.length >= data.total) {
      return;
    }
    state =
        GraphReportState(data: data, isLoading: false, isLoadingMore: true);
    try {
      final next = await _ds.getPage(query, offset: data.rows.length);
      if (!mounted) return;
      state = GraphReportState(
        isLoading: false,
        data: GraphReportPage(
          total: next.total,
          totals: next.totals,
          rows: [...data.rows, ...next.rows],
        ),
      );
    } catch (_) {
      // Agla scroll dobara koshish karega.
      if (mounted) state = GraphReportState(data: data, isLoading: false);
    }
  }
}

final graphReportProvider = StateNotifierProvider.autoDispose
    .family<GraphReportNotifier, GraphReportState, ReportQuery>(
  (ref, query) => GraphReportNotifier(query),
);

final simpleReportProvider = FutureProvider.autoDispose
    .family<GraphReportPage, ReportQuery>(
  (ref, query) => GraphReportDatasource().getAll(query),
);
