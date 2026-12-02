// Updated on 2026-11-29 12:01 PM
// =============================================================
// product_pack_datasource.dart — S33 custom PACK barcodes (LOCAL DB)
//
// Table `product_pack_sizes` (migration: …/zero_start_schema/
// product_pack_sizes_migration_local.sql + _supabase.sql).
//   • add()      → naya barcode ("20" + sequence + check) generate +
//                  insert — ek transaction mein, advisory lock ke saath
//                  (do computer ek saath banayein to bhi same number nahi)
//   • barcode kabhi kisi product ke `barcode[]` ya doosre pack se nahi
//     milta (check + agla number)
//   • pack_qty / barcode kabhi edit nahi — sirf label / price / band
//   • har write par is_synced = false → sync service Supabase bhejti hai
// =============================================================

import 'package:flutter/foundation.dart';
import 'package:jan_ghani_final/core/config/app_config.dart';
import 'package:jan_ghani_final/core/service/database_service/database_service.dart';
import 'package:postgres/postgres.dart';

import '../model/product_pack_size_model.dart';

class ProductPackDatasource {
  ProductPackDatasource._();
  /// Test mein fake subclass ke liye
  @visibleForTesting
  ProductPackDatasource.test();

  /// Test fake se badal sakte (warna hamesha yahi ek)
  static ProductPackDatasource instance = ProductPackDatasource._();

  String get _wid => AppConfig.warehouseId;
  bool _tableReady = false;

  /// Migration file bhi hai — yeh safety net (Backup screen jaisa)
  Future<void> ensureTable() async {
    if (_tableReady) return;
    final conn = await DatabaseService.getConnection();
    await conn.execute('''
      CREATE TABLE IF NOT EXISTS public.product_pack_sizes (
          id               uuid          NOT NULL DEFAULT public.uuid_generate_v4() PRIMARY KEY,
          warehouse_id     uuid          NOT NULL,
          product_id       uuid          NOT NULL,
          barcode          text          NOT NULL,
          pack_label       text          NOT NULL,
          pack_qty         numeric(12,3) NOT NULL CHECK (pack_qty > 0),
          sale_price       numeric(12,2),
          is_active        boolean       NOT NULL DEFAULT true,
          sort_order       integer       NOT NULL DEFAULT 0,
          created_by       uuid,
          created_by_name  character varying(150),
          created_at       timestamptz   NOT NULL DEFAULT now(),
          updated_at       timestamptz   NOT NULL DEFAULT now(),
          deleted_at       timestamptz,
          is_synced        boolean       NOT NULL DEFAULT false,
          synced_at        timestamptz,
          CONSTRAINT uq_pack_sizes_wh_barcode UNIQUE (warehouse_id, barcode)
      )
    ''');
    await conn.execute('CREATE INDEX IF NOT EXISTS idx_pack_sizes_product '
        'ON public.product_pack_sizes (product_id)');
    await conn.execute('CREATE INDEX IF NOT EXISTS idx_pack_sizes_barcode '
        'ON public.product_pack_sizes (barcode)');
    _tableReady = true;
  }

  static const _cols = '''
    id::text AS id, warehouse_id::text AS warehouse_id,
    product_id::text AS product_id, barcode, pack_label, pack_qty,
    sale_price, is_active, sort_order, created_by_name, created_at
  ''';

  /// Ek product ke saare packs (band bhi — chhapa hua barcode yaad rahe)
  Future<List<ProductPackSize>> getForProduct(String productId) async {
    await ensureTable();
    final conn = await DatabaseService.getConnection();
    final res = await conn.execute(
      Sql.named('''
        SELECT $_cols FROM public.product_pack_sizes
        WHERE warehouse_id = @wid AND product_id = @pid AND deleted_at IS NULL
        ORDER BY is_active DESC, pack_qty ASC, created_at ASC
      '''),
      parameters: {'wid': _wid, 'pid': productId},
    );
    return res.map((r) => ProductPackSize.fromMap(r.toColumnMap())).toList();
  }

  /// productId → active packs ki ginti (stock screen par chhota tag)
  Future<Map<String, int>> activeCountByProduct() async {
    await ensureTable();
    final conn = await DatabaseService.getConnection();
    final res = await conn.execute(
      Sql.named('''
        SELECT product_id::text AS pid, count(*)::int AS n
        FROM public.product_pack_sizes
        WHERE warehouse_id = @wid AND is_active AND deleted_at IS NULL
        GROUP BY product_id
      '''),
      parameters: {'wid': _wid},
    );
    return {
      for (final r in res)
        r.toColumnMap()['pid'].toString(): r.toColumnMap()['n'] as int,
    };
  }

  /// Naya pack size + naya barcode. Error par friendly message throw.
  Future<ProductPackSize> add({
    required String  productId,
    required String  packLabel,
    required double  packQty,
    double?          salePrice,
    String?          userId,
    String?          userName,
  }) async {
    if (packQty <= 0) throw Exception('Qty 0 se zyada honi chahiye');
    await ensureTable();
    final conn = await DatabaseService.getConnection();

    return conn.runTx<ProductPackSize>((tx) async {
      // Barcode number ek waqt mein ek hi computer le (race se bachao)
      await tx.execute(Sql.named(
          "SELECT pg_advisory_xact_lock(hashtext('pack_barcode:' || @wid))"),
          parameters: {'wid': _wid});

      // Product mojood + delete nahi
      final p = await tx.execute(
        Sql.named('''
          SELECT 1 FROM public.warehouse_products
          WHERE id = @pid AND warehouse_id = @wid AND deleted_at IS NULL
        '''),
        parameters: {'pid': productId, 'wid': _wid},
      );
      if (p.isEmpty) throw Exception('Product nahi mila (delete ho chuka?)');

      // Same product ka same qty wala ACTIVE pack pehle se?
      final dup = await tx.execute(
        Sql.named('''
          SELECT pack_label FROM public.product_pack_sizes
          WHERE warehouse_id = @wid AND product_id = @pid
            AND is_active AND deleted_at IS NULL
            AND pack_qty = @qty::numeric
          LIMIT 1
        '''),
        parameters: {'wid': _wid, 'pid': productId, 'qty': packQty.toString()},
      );
      if (dup.isNotEmpty) {
        throw Exception(
            'Is product ka ${dup.first[0]} pack pehle se bana hua hai');
      }

      // Agla number = sab "20…" pack barcodes ka max + 1
      final mx = await tx.execute(
        Sql.named('''
          SELECT COALESCE(MAX(substring(barcode, 3, 10)::bigint), 0) AS mx
          FROM public.product_pack_sizes
          WHERE warehouse_id = @wid AND barcode ~ '^20[0-9]{11}\$'
        '''),
        parameters: {'wid': _wid},
      );
      var seq = ((mx.first[0] as num?)?.toInt() ?? 0) + 1;

      // Kisi product ke barcode[] ya pack se na mile — mile to agla number
      String code;
      var guard = 0;
      while (true) {
        code = PackSizeHelper.buildBarcode(seq);
        final used = await tx.execute(
          Sql.named('''
            SELECT 1 FROM public.warehouse_products
              WHERE @code = ANY(barcode) AND deleted_at IS NULL
            UNION ALL
            SELECT 1 FROM public.product_pack_sizes WHERE barcode = @code
            LIMIT 1
          '''),
          parameters: {'code': code},
        );
        if (used.isEmpty) break;
        seq++;
        if (++guard > 1000) throw Exception('Barcode number nahi mil saka');
      }

      final res = await tx.execute(
        Sql.named('''
          INSERT INTO public.product_pack_sizes
            (warehouse_id, product_id, barcode, pack_label, pack_qty,
             sale_price, created_by, created_by_name, is_synced)
          VALUES
            (@wid, @pid, @code, @label, @qty::numeric,
             @price::numeric, @by::uuid, @byName, false)
          RETURNING $_cols
        '''),
        parameters: {
          'wid':    _wid,
          'pid':    productId,
          'code':   code,
          'label':  packLabel.trim(),
          'qty':    packQty.toString(),
          'price':  salePrice?.toString(),
          'by':     (userId == null || userId.isEmpty) ? null : userId,
          'byName': userName,
        },
      );
      return ProductPackSize.fromMap(res.first.toColumnMap());
    });
  }

  /// Label / qeemat badlo (barcode + qty kabhi nahi)
  Future<void> update(String id,
      {required String packLabel, double? salePrice}) async {
    await ensureTable();
    final conn = await DatabaseService.getConnection();
    await conn.execute(
      Sql.named('''
        UPDATE public.product_pack_sizes
        SET pack_label = @label, sale_price = @price::numeric,
            updated_at = now(), is_synced = false
        WHERE id = @id::uuid AND warehouse_id = @wid
      '''),
      parameters: {
        'id': id, 'wid': _wid,
        'label': packLabel.trim(),
        'price': salePrice?.toString(),
      },
    );
  }

  /// Band / chalu. Chalu karte waqt same qty ka doosra active na ho.
  Future<void> setActive(String id, bool active) async {
    await ensureTable();
    final conn = await DatabaseService.getConnection();
    if (active) {
      final clash = await conn.execute(
        Sql.named('''
          SELECT o.pack_label FROM public.product_pack_sizes me
          JOIN public.product_pack_sizes o
            ON o.product_id = me.product_id AND o.id <> me.id
           AND o.pack_qty = me.pack_qty AND o.is_active
           AND o.deleted_at IS NULL
          WHERE me.id = @id::uuid
          LIMIT 1
        '''),
        parameters: {'id': id},
      );
      if (clash.isNotEmpty) {
        throw Exception('Isi qty ka "${clash.first[0]}" pack pehle se chalu hai '
            '— pehle usay band karein');
      }
    }
    await conn.execute(
      Sql.named('''
        UPDATE public.product_pack_sizes
        SET is_active = @a, updated_at = now(), is_synced = false
        WHERE id = @id::uuid AND warehouse_id = @wid
      '''),
      parameters: {'id': id, 'wid': _wid, 'a': active},
    );
  }
}
