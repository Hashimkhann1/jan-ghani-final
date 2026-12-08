import 'package:intl/intl.dart';

/// Safi Shoes ke branch panel jaisi reports. [kinds] = RPC
/// `get_branch_report_page` ki kinds — har kind ki apni table.
enum BranchGraphReport {
  dailySale('Daily Sale Report',
      'Sales, quantity, returns, discount and expense — day by day', ['daily']),
  hourlySale('Hourly Sale Report', 'Sale by hour of the day', ['hourly']),
  topProducts('Top Selling Products', 'Best selling products by quantity sold',
      ['top_products']),
  stockAlert('Stock Alert Report',
      'Fast selling products with low stock, and dead stock',
      ['low_stock', 'dead_stock']),
  staffSale('Staff Wise Sale', 'Sale by cashier', ['staff']),
  topCustomers('Top Customers', 'Customers with the highest purchases',
      ['top_customers']);

  final String title;
  final String subtitle;
  final List<String> kinds;
  const BranchGraphReport(this.title, this.subtitle, this.kinds);
}

/// Cards + table + row detail wali reports.
enum SimpleReport {
  expense('Expense Report', 'expense', 'Search head, note…'),
  stockReturn('Stock Return Report', 'stock_return', 'Search number, status…');

  final String title;
  final String kind;
  final String searchHint;
  const SimpleReport(this.title, this.kind, this.searchHint);
}

/// Server se aaya data: [total] rows, poore filtered data ke [totals], aur
/// ab tak load hui [rows].
class GraphReportPage {
  final int total;
  final Map<String, num> totals;
  final List<Map<String, dynamic>> rows;

  const GraphReportPage({
    this.total = 0,
    this.totals = const {},
    this.rows = const [],
  });

  num t(String key) => totals[key] ?? 0;

  factory GraphReportPage.fromJson(Map<String, dynamic> json) =>
      GraphReportPage(
        total: (json['total'] as num? ?? 0).toInt(),
        totals: {
          for (final e in (json['totals'] as Map? ?? const {}).entries)
            if (e.value is num) e.key as String: e.value as num,
        },
        rows: [
          for (final r in json['rows'] as List? ?? const [])
            Map<String, dynamic>.from(r as Map),
        ],
      );
}

num numOf(Map<String, dynamic> row, String key) => row[key] as num? ?? 0;

final _qtyFmt = NumberFormat('#,##0.##');
final _amountFmt = NumberFormat('#,##0');
final _dayFmt = DateFormat('d MMM yyyy');

String qty(num v) => _qtyFmt.format(v);
String rs(num v) => 'Rs ${_amountFmt.format(v)}';
String day(DateTime d) => _dayFmt.format(d);
String share(num part, num total) =>
    total <= 0 ? '0%' : '${(part / total * 100).toStringAsFixed(1)}%';

/// 0–23 → "9 AM".
String hourLabel(int h) {
  final x = h % 24;
  return '${x % 12 == 0 ? 12 : x % 12} ${x < 12 ? 'AM' : 'PM'}';
}
