import 'package:postgres/postgres.dart';

import '../../../../../core/service/db/db_service.dart';

/// Inventory Ground Stock — Stock Officer ground par jo physical (available)
/// stock gin kar likhta hai woh system stock ke saath is table mein jata hai.
/// Har product ki ek row; dobara save karne par wahi row update hoti hai.
/// `branch_stock_inventory` ka stock KHUD NAHI badalta.
class GroundStockDataSource {
  static bool _tableReady = false;

  Future<void> _ensureTable(Connection conn) async {
    if (_tableReady) return;
    await conn.execute('''
      CREATE TABLE IF NOT EXISTS public.inventory_ground_stock (
        id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        store_id         text    NOT NULL,
        product_id       text    NOT NULL,
        product_name     text    NOT NULL,
        barcode          text,
        category_id      text,
        category_name    text,
        sale_price       numeric NOT NULL DEFAULT 0,
        purchase_price   numeric NOT NULL DEFAULT 0,
        system_stock     numeric NOT NULL DEFAULT 0,
        available_stock  numeric NOT NULL DEFAULT 0,
        user_id          text,
        user_name        text,
        created_at       timestamptz NOT NULL DEFAULT now(),
        updated_at       timestamptz NOT NULL DEFAULT now(),
        UNIQUE (store_id, product_id)
      )
    ''');
    _tableReady = true;
  }

  /// Product ki taaza row `branch_stock_inventory` se parh kar (system stock
  /// DB se taaza, screen wali purani ho sakti hai) ground table mein save.
  Future<void> save({
    required String storeId,
    required String productId,
    required double availableStock,
    required String userId,
    required String userName,
  }) async {
    if (availableStock < 0) {
      throw Exception('Available stock cannot be negative');
    }
    final conn = await DataBaseService.getConnection();
    await _ensureTable(conn);

    final res = await conn.execute(
      Sql.named('''
        SELECT product_id::text AS product_id, product_name,
               barcode::text    AS barcode,
               category_id::text AS category_id,
               sale_price, purchase_price, stock
        FROM public.branch_stock_inventory
        WHERE store_id = @storeId
          AND product_id::text = @productId
          AND deleted_at IS NULL
        LIMIT 1
      '''),
      parameters: {'storeId': storeId, 'productId': productId},
    );
    if (res.isEmpty) throw Exception('Product not found');
    final r = res.first.toColumnMap();

    // Category ka naam: warehouse_categories local DB mein ho to; warna null.
    String? categoryName;
    final categoryId = r['category_id']?.toString();
    if (categoryId != null && categoryId.isNotEmpty) {
      try {
        final c = await conn.execute(
          Sql.named('SELECT name FROM public.warehouse_categories '
              'WHERE id::text = @id LIMIT 1'),
          parameters: {'id': categoryId},
        );
        if (c.isNotEmpty) categoryName = c.first.toColumnMap()['name']?.toString();
      } catch (_) {
        categoryName = null;
      }
    }

    double d(dynamic v) => double.tryParse('${v ?? 0}') ?? 0;

    await conn.execute(
      Sql.named('''
        INSERT INTO public.inventory_ground_stock
          (store_id, product_id, product_name, barcode, category_id,
           category_name, sale_price, purchase_price, system_stock,
           available_stock, user_id, user_name)
        VALUES
          (@storeId, @productId, @name, @barcode, @categoryId,
           @categoryName, @sale, @purchase, @system,
           @available, @userId, @userName)
        ON CONFLICT (store_id, product_id) DO UPDATE SET
          product_name    = EXCLUDED.product_name,
          barcode         = EXCLUDED.barcode,
          category_id     = EXCLUDED.category_id,
          category_name   = EXCLUDED.category_name,
          sale_price      = EXCLUDED.sale_price,
          purchase_price  = EXCLUDED.purchase_price,
          system_stock    = EXCLUDED.system_stock,
          available_stock = EXCLUDED.available_stock,
          user_id         = EXCLUDED.user_id,
          user_name       = EXCLUDED.user_name,
          updated_at      = now()
      '''),
      parameters: {
        'storeId':      storeId,
        'productId':    productId,
        'name':         r['product_name']?.toString() ?? '',
        'barcode':      r['barcode']?.toString(),
        'categoryId':   categoryId,
        'categoryName': categoryName,
        'sale':         d(r['sale_price']),
        'purchase':     d(r['purchase_price']),
        'system':       d(r['stock']),
        'available':    availableStock,
        'userId':       userId,
        'userName':     userName,
      },
    );
  }
}
