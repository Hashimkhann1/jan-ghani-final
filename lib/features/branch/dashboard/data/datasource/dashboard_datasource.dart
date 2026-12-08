import 'package:postgres/postgres.dart';

import '../../../../../core/service/db/db_service.dart';
import '../model/dashboard_model.dart';

class DashboardDatasource {

  Future<DashboardData> load({
    required String  storeId,
    required String? counterId,
  }) async {
    final conn = await DataBaseService.getConnection();

    final counterFilter = counterId != null
        ? 'AND counter_id = @counterId::uuid'
        : '';

    final params = <String, dynamic>{
      'storeId': storeId,
      if (counterId != null) 'counterId': counterId,
    };

    // ── 1. Today summary ──────────────────────────────────
    final summaryResult = await conn.execute(
      Sql.named('''
        SELECT
          COALESCE(SUM(cash_sale),   0) AS cash_sale,
          COALESCE(SUM(card_sale),   0) AS card_sale,
          COALESCE(SUM(credit_sale), 0) AS credit_sale,
          COALESCE(SUM(installment), 0) AS installment,
          COALESCE(SUM(total_sale),  0) AS total_sale,
          COALESCE(SUM(total_amount),0) AS total_amount
        FROM public.branch_cash_counter
        WHERE store_id    = @storeId::uuid
          AND counter_date = CURRENT_DATE
          $counterFilter
      '''),
      parameters: params,
    );

    final sm = summaryResult.isNotEmpty
        ? summaryResult.first.toColumnMap()
        : <String, dynamic>{};

    // ── 2. Last 7 days sales ──────────────────────────────
    final weekResult = await conn.execute(
      Sql.named('''
        SELECT
          counter_date,
          SUM(total_sale) AS day_sale
        FROM public.branch_cash_counter
        WHERE store_id    = @storeId::uuid
          AND counter_date >= CURRENT_DATE - INTERVAL '6 days'
          AND counter_date <= CURRENT_DATE
          $counterFilter
        GROUP BY counter_date
        ORDER BY counter_date ASC
      '''),
      parameters: params,
    );

    // Bucket by actual date so the chart stays chronological (last 7 days
    // ending today), not a fixed Mon→Sun order.
    final Map<String, double> dateMap = {};
    for (final row in weekResult) {
      final m    = row.toColumnMap();
      final date = m['counter_date'] is DateTime
          ? m['counter_date'] as DateTime
          : DateTime.tryParse(m['counter_date'].toString()) ?? DateTime.now();
      dateMap[_dateKey(date)] = _dbl(m['day_sale']) ?? 0;
    }

    final today = DateTime.now();
    final weeklySales = List<WeeklySale>.generate(7, (i) {
      final d = DateTime(today.year, today.month, today.day)
          .subtract(Duration(days: 6 - i));
      return WeeklySale(_dayLabel(d.weekday), dateMap[_dateKey(d)] ?? 0);
    });

    // ── 3. Top 10 Products ────────────────────────────────
    final productResult = await conn.execute(
      Sql.named('''
        SELECT
          MIN(sii.product_name)          AS product_name,
          CAST(SUM(sii.quantity) AS INT) AS total_qty,
          SUM(sii.total_amount)          AS total_amount
        FROM public.sale_invoice_items sii
        JOIN public.sale_invoices si ON si.id = sii.invoice_id
        WHERE si.store_id   = @storeId::uuid
          AND si.deleted_at IS NULL
          AND si.status     = 'completed'
          ${counterId != null ? 'AND si.counter_id = @counterId::uuid' : ''}
        GROUP BY sii.product_id
        ORDER BY total_qty DESC
        LIMIT 10
      '''),
      parameters: params,
    );

    final topProducts = productResult.asMap().entries.map((e) {
      final m = e.value.toColumnMap();
      return TopProduct(
        e.key + 1,
        m['product_name']?.toString() ?? '',
        (_dbl(m['total_qty'])?.toInt()) ?? 0,
        _dbl(m['total_amount']) ?? 0,
      );
    }).toList();

    // ── 4. Top 10 Customers ───────────────────────────────
    final customerResult = await conn.execute(
      Sql.named('''
        SELECT
          COALESCE(c.name, 'Walk In') AS customer_name,
          COUNT(si.id)                AS orders,
          SUM(si.grand_total)         AS total_amount
        FROM public.sale_invoices si
        LEFT JOIN public.customer c ON c.id = si.customer_id
        WHERE si.store_id   = @storeId::uuid
          AND si.deleted_at IS NULL
          AND si.status     = 'completed'
          ${counterId != null ? 'AND si.counter_id = @counterId::uuid' : ''}
        GROUP BY c.name, si.customer_id
        ORDER BY total_amount DESC
        LIMIT 10
      '''),
      parameters: params,
    );

    final topCustomers = customerResult.asMap().entries.map((e) {
      final m = e.value.toColumnMap();
      return TopCustomer(
        e.key + 1,
        m['customer_name']?.toString() ?? 'Walk In',
        int.tryParse(m['orders']?.toString() ?? '0') ?? 0,
        _dbl(m['total_amount']) ?? 0,
      );
    }).toList();

    return DashboardData(
      cashSale:     _dbl(sm['cash_sale'])    ?? 0,
      cardSale:     _dbl(sm['card_sale'])    ?? 0,
      creditSale:   _dbl(sm['credit_sale'])  ?? 0,
      installment:  _dbl(sm['installment'])  ?? 0,
      totalSale:    _dbl(sm['total_sale'])   ?? 0,
      totalAmount:  _dbl(sm['total_amount']) ?? 0,
      weeklySales:  weeklySales,
      topProducts:  topProducts,
      topCustomers: topCustomers,
    );
  }

  static String _dayLabel(int weekday) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[(weekday - 1).clamp(0, 6)];
  }

  static String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static double? _dbl(dynamic v) {
    if (v == null) return null;
    if (v is num)  return v.toDouble();
    return double.tryParse(v.toString());
  }
}

// ─── Low Stock Datasource ─────────────────────────────────────────────────

class LowStockDatasource {

  Future<List<LowStockItem>> getAll({required String storeId}) async {
    final conn = await DataBaseService.getConnection();

    final result = await conn.execute(
      Sql.named('''
        SELECT
          id              AS inv_id,
          product_name,
          sku,
          barcode::text   AS barcode,
          unit            AS unit_of_measure,
          stock           AS quantity,
          min_stock       AS min_stock_level,
          sale_price      AS selling_price,
          purchase_price  AS cost_price,
          updated_at
        FROM public.branch_stock_inventory
        WHERE store_id = @storeId
          AND deleted_at IS NULL
          AND (
            stock <= 0
            OR stock < min_stock
          )
        ORDER BY stock ASC, product_name ASC
      '''),
      parameters: {'storeId': storeId},
    );

    return result.map((row) {
      final m = row.toColumnMap();
      return LowStockItem(
        id:           m['inv_id']?.toString() ?? '',
        name:         m['product_name']?.toString() ?? '',
        sku:          m['sku']?.toString() ?? '',
        barcode:      m['barcode']?.toString(),
        unit:         m['unit_of_measure']?.toString() ?? '',
        quantity:     _dbl(m['quantity'])      ?? 0,
        minStock:     _dbl(m['min_stock_level']) ?? 0,
        sellingPrice: _dbl(m['selling_price']) ?? 0,
        costPrice:    _dbl(m['cost_price'])    ?? 0,
        updatedAt:    m['updated_at'] is DateTime
            ? (m['updated_at'] as DateTime).toLocal()
            : DateTime.tryParse(m['updated_at'].toString()),
      );
    }).toList();
  }

  static double? _dbl(dynamic v) {
    if (v == null) return null;
    if (v is num)  return v.toDouble();
    return double.tryParse(v.toString());
  }
}