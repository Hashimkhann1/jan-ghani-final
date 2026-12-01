import 'package:postgres/postgres.dart';

import '../../../../../core/service/db/db_service.dart';
import '../model/stock_exchange_model.dart';

/// Stock Exchange — ek product ka stock nikal kar doosre product mein
/// daalna (misal: sabit chicken → khula chicken). Cost bhi saath jati hai.
class StockExchangeDataSource {
  static bool _tableReady = false;

  Future<void> _ensureTable(Connection conn) async {
    if (_tableReady) return;
    await conn.execute('''
      CREATE TABLE IF NOT EXISTS public.branch_stock_exchanges (
        id                    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        store_id              text    NOT NULL,
        from_product_id       text    NOT NULL,
        from_product_name     text    NOT NULL,
        from_unit             text    NOT NULL,
        from_quantity         numeric NOT NULL,
        to_product_id         text    NOT NULL,
        to_product_name       text    NOT NULL,
        to_unit               text    NOT NULL,
        to_quantity           numeric NOT NULL,
        moved_cost            numeric NOT NULL,
        to_old_purchase_price numeric NOT NULL,
        to_new_purchase_price numeric NOT NULL,
        to_old_sale_price     numeric NOT NULL,
        to_new_sale_price     numeric NOT NULL,
        user_id               text,
        user_name             text,
        created_at            timestamptz NOT NULL DEFAULT now()
      )
    ''');
    _tableReady = true;
  }

  double _d(dynamic v) => double.tryParse('${v ?? 0}') ?? 0;

  /// Poora exchange EK transaction mein — beech mein error aaye to kuch
  /// bhi nahi badalta. Stock/price DB se lock karke taza parhe jate hain
  /// (screen wali value purani ho sakti hai, doosre counter ki sale se).
  Future<void> exchange({
    required String storeId,
    required String fromProductId,
    required String toProductId,
    required double fromQuantity,
    required double toQuantity,
    double? newSalePrice, // null = sale price na badlo
    required String userId,
    required String userName,
  }) async {
    if (fromProductId == toProductId) {
      throw Exception('Both products must be different');
    }
    if (fromQuantity <= 0 || toQuantity <= 0) {
      throw Exception('Quantity must be greater than 0');
    }

    final conn = await DataBaseService.getConnection();
    await _ensureTable(conn);

    await conn.runTx((tx) async {
      // Dono rows ek hi query mein, id ke order se lock — do counters
      // ulti direction mein exchange karein to bhi deadlock na ho.
      final result = await tx.execute(
        Sql.named('''
          SELECT product_id::text AS product_id, product_name, unit, stock,
                 purchase_price, sale_price, product_type
          FROM public.branch_stock_inventory
          WHERE store_id = @storeId
            AND (product_id = @fromId OR product_id = @toId)
            AND deleted_at IS NULL
          ORDER BY id
          FOR UPDATE
        '''),
        parameters: {
          'storeId': storeId,
          'fromId':  fromProductId,
          'toId':    toProductId,
        },
      );

      final byId = {
        for (final row in result)
          row.toColumnMap()['product_id'].toString(): row.toColumnMap(),
      };
      final from = byId[fromProductId];
      final to   = byId[toProductId];
      if (from == null || to == null) {
        throw Exception('Product not found in branch stock');
      }
      if ('${from['product_type']}' != 'physical' ||
          '${to['product_type']}' != 'physical') {
        throw Exception('Digital products cannot be exchanged');
      }

      final fromStock = _d(from['stock']);
      if (fromQuantity > fromStock + 0.0001) {
        throw Exception(
            '${from['product_name']}: not enough stock (available $fromStock)');
      }

      final math = StockExchangeMath(
        fromCostPrice: _d(from['purchase_price']),
        fromQuantity:  fromQuantity,
        toStock:       _d(to['stock']),
        toCostPrice:   _d(to['purchase_price']),
        toQuantity:    toQuantity,
      );
      final oldSale = _d(to['sale_price']);
      final newSale = newSalePrice ?? oldSale;

      await tx.execute(
        Sql.named('''
          UPDATE public.branch_stock_inventory SET
            stock      = stock - @qty,
            updated_at = NOW()
          WHERE store_id = @storeId AND product_id = @productId
        '''),
        parameters: {
          'qty':       fromQuantity,
          'storeId':   storeId,
          'productId': fromProductId,
        },
      );

      await tx.execute(
        Sql.named('''
          UPDATE public.branch_stock_inventory SET
            stock          = stock + @qty,
            purchase_price = @cost,
            sale_price     = @sale,
            updated_at     = NOW()
          WHERE store_id = @storeId AND product_id = @productId
        '''),
        parameters: {
          'qty':       toQuantity,
          'cost':      math.newToCostPrice,
          'sale':      newSale,
          'storeId':   storeId,
          'productId': toProductId,
        },
      );

      await tx.execute(
        Sql.named('''
          INSERT INTO public.branch_stock_exchanges (
            store_id,
            from_product_id, from_product_name, from_unit, from_quantity,
            to_product_id,   to_product_name,   to_unit,   to_quantity,
            moved_cost,
            to_old_purchase_price, to_new_purchase_price,
            to_old_sale_price,     to_new_sale_price,
            user_id, user_name
          ) VALUES (
            @storeId,
            @fromId, @fromName, @fromUnit, @fromQty,
            @toId,   @toName,   @toUnit,   @toQty,
            @movedCost,
            @oldCost, @newCost,
            @oldSale, @newSale,
            @userId, @userName
          )
        '''),
        parameters: {
          'storeId':   storeId,
          'fromId':    fromProductId,
          'fromName':  '${from['product_name']}',
          'fromUnit':  '${from['unit']}',
          'fromQty':   fromQuantity,
          'toId':      toProductId,
          'toName':    '${to['product_name']}',
          'toUnit':    '${to['unit']}',
          'toQty':     toQuantity,
          'movedCost': math.movedCost,
          'oldCost':   _d(to['purchase_price']),
          'newCost':   math.newToCostPrice,
          'oldSale':   oldSale,
          'newSale':   newSale,
          'userId':    userId,
          'userName':  userName,
        },
      );

      // Maujooda inventory log (Supabase sync + accountant report) —
      // dono products ke liye ek ek entry.
      Future<void> log(String productId, Map<String, dynamic> old,
          double newStock, double newCost, double newSalePrice) async {
        await tx.execute(
          Sql.named('''
            INSERT INTO public.branch_stock_inventory_logs (
              store_id, product_id, product_name, change_type,
              old_stock,          new_stock,
              old_purchase_price, new_purchase_price,
              old_sale_price,     new_sale_price
            ) VALUES (
              @storeId, @productId, @productName, 'full_update',
              @oldStock, @newStock,
              @oldCost,  @newCost,
              @oldSale,  @newSale
            )
          '''),
          parameters: {
            'storeId':     storeId,
            'productId':   productId,
            'productName': '${old['product_name']}',
            'oldStock':    old['stock'],
            'newStock':    newStock,
            'oldCost':     old['purchase_price'],
            'newCost':     newCost,
            'oldSale':     old['sale_price'],
            'newSale':     newSalePrice,
          },
        );
      }

      await log(fromProductId, from, fromStock - fromQuantity,
          _d(from['purchase_price']), _d(from['sale_price']));
      await log(toProductId, to, _d(to['stock']) + toQuantity,
          math.newToCostPrice, newSale);
    });
  }

  Future<List<StockExchangeRecord>> fetchHistory(String storeId,
      {int limit = 100}) async {
    final conn = await DataBaseService.getConnection();
    await _ensureTable(conn);
    final result = await conn.execute(
      Sql.named('''
        SELECT * FROM public.branch_stock_exchanges
        WHERE store_id = @storeId
        ORDER BY created_at DESC
        LIMIT @limit
      '''),
      parameters: {'storeId': storeId, 'limit': limit},
    );
    return result
        .map((r) => StockExchangeRecord.fromMap(r.toColumnMap()))
        .toList();
  }
}
