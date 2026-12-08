import 'package:postgres/postgres.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../../core/service/db/db_service.dart';
import '../model/pack_barcode_model.dart';

/// Pack barcodes: Supabase se padhna, local copy `branch_pack_barcodes`
/// mein rakhna taake internet ke baghair bhi scan chale.
class PackBarcodeDatasource {
  static const _pageSize = 1000; // Supabase ek request mein itni hi rows deta

  Future<void> _ensureTable(Connection conn) => conn.execute('''
        CREATE TABLE IF NOT EXISTS public.branch_pack_barcodes (
          id           uuid PRIMARY KEY,
          warehouse_id uuid NOT NULL,
          product_id   uuid NOT NULL,
          barcode      text NOT NULL,
          pack_label   text NOT NULL,
          pack_qty     numeric(12,3) NOT NULL,
          sale_price   numeric(12,2)
        )
      ''');

  Future<List<PackBarcode>> getLocal() async {
    final conn = await DataBaseService.getConnection();
    await _ensureTable(conn);
    final rows =
        await conn.execute('SELECT * FROM public.branch_pack_barcodes');
    return rows.map((r) => PackBarcode.fromMap(r.toColumnMap())).toList();
  }

  /// Branch ke linked warehouse ke active packs.
  /// `null` = warehouse link nahi mila, local copy ko mat chhero.
  Future<List<PackBarcode>?> getRemote(String storeId) async {
    final client = Supabase.instance.client;
    final links = await client
        .from('linked_stores')
        .select('warehouse_id')
        .eq('store_id', storeId)
        .eq('is_active', true)
        .isFilter('deleted_at', null);
    final warehouseIds = [
      for (final l in links)
        if (l['warehouse_id'] != null) l['warehouse_id'].toString(),
    ];
    if (warehouseIds.isEmpty) return null;

    final packs = <PackBarcode>[];
    for (var from = 0;; from += _pageSize) {
      final page = await client
          .from('product_pack_sizes')
          .select('id, warehouse_id, product_id, barcode, '
              'pack_label, pack_qty, sale_price')
          .inFilter('warehouse_id', warehouseIds)
          .eq('is_active', true)
          .isFilter('deleted_at', null)
          .order('id')
          .range(from, from + _pageSize - 1);
      packs.addAll(page.map(PackBarcode.fromMap));
      if (page.length < _pageSize) return packs;
    }
  }

  /// Poori copy badal do — band (inactive) hue packs local se bhi hat jayen.
  Future<void> replaceLocal(List<PackBarcode> packs) async {
    final conn = await DataBaseService.getConnection();
    await _ensureTable(conn);
    await conn.runTx((tx) async {
      await tx.execute('DELETE FROM public.branch_pack_barcodes');
      for (final p in packs) {
        await tx.execute(
          Sql.named('''
            INSERT INTO public.branch_pack_barcodes (
              id, warehouse_id, product_id, barcode,
              pack_label, pack_qty, sale_price
            ) VALUES (
              @id::uuid, @warehouseId::uuid, @productId::uuid, @barcode,
              @label, @qty, @salePrice
            )
            ON CONFLICT (id) DO NOTHING
          '''),
          parameters: {
            'id':          p.id,
            'warehouseId': p.warehouseId,
            'productId':   p.productId,
            'barcode':     p.barcode,
            'label':       p.label,
            'qty':         p.qty,
            'salePrice':   p.salePrice,
          },
        );
      }
    });
  }
}
