// Updated on 2026-12-27
// =============================================================
// deleted_products_datasource.dart — LOCAL Postgres (S37)
//
//   • getDeleted       — soft-deleted products (deleted_at NOT NULL)
//   • barcodeConflicts — kaun se barcode ab kisi aur product/pack par hain
//   • restore          — ek transaction: deleted_at = NULL + is_synced=false
//                        (Supabase par sync khud le jati hai) + audit log
//
// SKU ka takraav mumkin nahi: UNIQUE (warehouse_id, sku) deleted rows par
// bhi lagta hai. Barcode ka UNIQUE poore array par hai, isliye ek barcode
// naye product par lag sakta hai — wohi yahan check hota hai.
// =============================================================

import 'dart:convert';

import 'package:jan_ghani_final/core/service/database_service/database_service.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_stock_inventory/data/model/product_model.dart';
import 'package:postgres/postgres.dart';

import '../domain/deleted_product_model.dart';

class DeletedProductsDatasource {
  Future<Connection> get _db => DatabaseService.getConnection();

  // ── LIST (taaza delete upar) ──────────────────────────────
  Future<List<DeletedProduct>> getDeleted(String warehouseId) async {
    final conn = await _db;
    final result = await conn.execute(
      Sql.named('''
        SELECT
          p.id, p.warehouse_id, p.sku, p.barcode, p.name, p.description,
          p.category_id, c.name  AS category_name,
          p.company_id,  co.name AS company_name,
          p.unit_of_measure, p.purchase_price, p.selling_price,
          p.wholesale_price, p.tax_rate,
          p.min_stock_level, p.max_stock_level, p.reorder_point,
          p.is_active, p.is_track_stock,
          p.created_at, p.updated_at, p.deleted_at,
          COALESCE(i.quantity, 0)          AS quantity,
          COALESCE(i.reserved_quantity, 0) AS reserved_quantity,
          a.user_name                      AS deleted_by
        FROM warehouse_products p
        LEFT JOIN warehouse_categories c  ON c.id  = p.category_id
        LEFT JOIN warehouse_companies  co ON co.id = p.company_id
        LEFT JOIN warehouse_inventory  i  ON i.product_id = p.id
          AND i.warehouse_id = p.warehouse_id
        LEFT JOIN LATERAL (
          SELECT user_name FROM product_audit_log
          WHERE product_id = p.id AND change_type = 'delete'
          ORDER BY changed_at DESC
          LIMIT 1
        ) a ON true
        WHERE p.warehouse_id = @warehouseId
          AND p.deleted_at IS NOT NULL
        ORDER BY p.deleted_at DESC, p.id
      '''),
      parameters: {'warehouseId': warehouseId},
    );
    return result.map((row) {
      final m = row.toColumnMap();
      return DeletedProduct(
        product:   ProductModel.fromMap(m),
        deletedBy: m['deleted_by']?.toString(),
      );
    }).toList();
  }

  // ── BARCODE TAKRAAV ───────────────────────────────────────
  Future<List<BarcodeConflict>> barcodeConflicts(String productId) async =>
      _conflicts(await _db, productId);

  Future<List<BarcodeConflict>> _conflicts(Session s, String productId) async {
    final found = <String, String>{};

    final products = await s.execute(
      Sql.named('''
        SELECT b.code, p.name
        FROM warehouse_products d
        CROSS JOIN LATERAL unnest(d.barcode) AS b(code)
        JOIN warehouse_products p
          ON  p.warehouse_id = d.warehouse_id
          AND p.id <> d.id
          AND p.deleted_at IS NULL
          AND b.code = ANY(p.barcode)
        WHERE d.id = @id
      '''),
      parameters: {'id': productId},
    );
    for (final r in products) {
      final m = r.toColumnMap();
      found[m['code'].toString()] = m['name'].toString();
    }

    // S33 pack barcodes — table abhi har DB par na ho to check skip
    final hasPacks = await s.execute(
        "SELECT to_regclass('public.product_pack_sizes') IS NOT NULL");
    if (hasPacks.first[0] == true) {
      final packs = await s.execute(
        Sql.named('''
          SELECT b.code, k.pack_label
          FROM warehouse_products d
          CROSS JOIN LATERAL unnest(d.barcode) AS b(code)
          JOIN public.product_pack_sizes k
            ON  k.warehouse_id = d.warehouse_id
            AND k.barcode = b.code
            AND k.deleted_at IS NULL
          WHERE d.id = @id
        '''),
        parameters: {'id': productId},
      );
      for (final r in packs) {
        final m = r.toColumnMap();
        found.putIfAbsent(
            m['code'].toString(), () => 'Pack size ${m['pack_label']}');
      }
    }

    return [
      for (final e in found.entries)
        BarcodeConflict(barcode: e.key, usedBy: e.value),
    ];
  }

  // ── RESTORE ───────────────────────────────────────────────
  /// Product wapas active inventory mein. Naam / qeemat / stock wahi jo delete
  /// ke waqt tha. [dropBarcodes] = takraav wale barcodes jo user ne hatane par
  /// haan ki; in ke ilawa koi takraav nikle to kuch save nahi hota.
  Future<void> restore({
    required String      productId,
    required String      warehouseId,
    required Set<String> dropBarcodes,
    required String?     userId,
    required String?     userName,
  }) async {
    final conn = await _db;
    try {
      await conn.runTx((tx) async {
        final res = await tx.execute(
          Sql.named('''
            SELECT name, barcode, deleted_at FROM warehouse_products
            WHERE id = @id AND warehouse_id = @wid
            FOR UPDATE
          '''),
          parameters: {'id': productId, 'wid': warehouseId},
        );
        if (res.isEmpty) {
          throw const RestoreException('Product database mein nahi mila');
        }
        final row = res.first.toColumnMap();
        if (row['deleted_at'] == null) {
          throw const RestoreException('Ye product pehle hi recover ho chuka hai');
        }
        final oldBarcodes = ((row['barcode'] as List?) ?? const [])
            .whereType<Object>().map((e) => e.toString()).toList();

        // Isi waqt koi doosra computer yehi barcode na laga de
        // (addBarcode wala hi lock; tarteeb se = deadlock nahi)
        for (final code in [...oldBarcodes]..sort()) {
          await tx.execute(
            Sql.named("SELECT pg_advisory_xact_lock(hashtext('product_barcode:' || @code))"),
            parameters: {'code': code},
          );
        }

        final conflicts = await _conflicts(tx, productId);
        for (final c in conflicts) {
          if (!dropBarcodes.contains(c.barcode)) {
            throw RestoreException(
                "Barcode '${c.barcode}' abhi '${c.usedBy}' par lag gaya hai — "
                'dobara koshish karein');
          }
        }
        final taken       = conflicts.map((c) => c.barcode).toSet();
        final newBarcodes = oldBarcodes.where((b) => !taken.contains(b)).toList();

        await tx.execute(
          Sql.named('''
            UPDATE warehouse_products SET
              deleted_at = NULL,
              updated_at = NOW(),
              is_synced  = false
            WHERE id = @id
          '''),
          parameters: {'id': productId},
        );
        if (taken.isNotEmpty) {
          // Koi barcode na bache to NULL ('{}' par UNIQUE doosre bina-barcode
          // product se takra jata)
          await tx.execute(
            Sql.named('UPDATE warehouse_products SET barcode = @barcode WHERE id = @id'),
            parameters: {
              'barcode': newBarcodes.isEmpty ? null : newBarcodes,
              'id':      productId,
            },
          );
        }

        // Kuch purane products ki inventory row hi nahi — us ke baghair baad
        // mein stock edit save nahi hota. Mojood stock ko nahi chhoota.
        await tx.execute(
          Sql.named('''
            INSERT INTO warehouse_inventory (
              warehouse_id, product_id, location_id, quantity, reserved_quantity
            ) VALUES (@wid, @id, NULL, 0, 0)
            ON CONFLICT (warehouse_id, product_id) DO NOTHING
          '''),
          parameters: {'wid': warehouseId, 'id': productId},
        );

        // change_type CHECK mein 'restore' nahi (migration se bachne ke liye
        // 'update'); history dialog 'deleted' field se "Recover" pehchanta hai
        await tx.execute(
          Sql.named('''
            INSERT INTO product_audit_log (
              product_id, user_id, user_name, change_type, old_data, new_data
            ) VALUES (@id, @userId, @userName, 'update', @oldData, @newData)
          '''),
          parameters: {
            'id':       productId,
            'userId':   userId,
            'userName': userName ?? 'Unknown',
            'oldData':  jsonEncode({'deleted': 'Haan', 'barcodes': oldBarcodes}),
            'newData':  jsonEncode({'deleted': 'Nahi', 'barcodes': newBarcodes}),
          },
        );
      });
    } on ServerException catch (e) {
      if (e.code == '23505') {
        throw const RestoreException(
            'Is ke barcode kisi aur deleted product se mil rahe hain — '
            'recover nahi ho saka');
      }
      rethrow;
    }
  }
}
