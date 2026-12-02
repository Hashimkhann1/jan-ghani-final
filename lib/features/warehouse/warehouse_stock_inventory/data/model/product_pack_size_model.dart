// Updated on 2026-11-29 12:01 PM
// =============================================================
// product_pack_size_model.dart — S33 custom PACK barcodes
// Ek row = ek pack size: product + pack_qty (product ki unit mein) +
// apna barcode. Misaal: Chini (kg) → "1 KG" = 1.0, "500 g" = 0.5
// =============================================================

class ProductPackSize {
  final String    id;
  final String    warehouseId;
  final String    productId;
  final String    barcode;
  final String    packLabel;
  final double    packQty;
  final double?   salePrice;     // null = product price × packQty
  final bool      isActive;
  final int       sortOrder;
  final String?   createdByName;
  final DateTime  createdAt;

  const ProductPackSize({
    required this.id,
    required this.warehouseId,
    required this.productId,
    required this.barcode,
    required this.packLabel,
    required this.packQty,
    this.salePrice,
    required this.isActive,
    this.sortOrder = 0,
    this.createdByName,
    required this.createdAt,
  });

  /// Pack ki qeemat — apni ho to wahi, warna product price × qty (round)
  double effectivePrice(double productSellingPrice) =>
      salePrice ?? (productSellingPrice * packQty).roundToDouble();

  factory ProductPackSize.fromMap(Map<String, dynamic> m) => ProductPackSize(
        id:            m['id'].toString(),
        warehouseId:   m['warehouse_id'].toString(),
        productId:     m['product_id'].toString(),
        barcode:       m['barcode'].toString(),
        packLabel:     m['pack_label'].toString(),
        packQty:       _d(m['pack_qty']) ?? 0,
        salePrice:     _d(m['sale_price']),
        isActive:      m['is_active'] == true || m['is_active'] == 't',
        sortOrder:     (m['sort_order'] as num?)?.toInt() ?? 0,
        createdByName: m['created_by_name']?.toString(),
        createdAt:     m['created_at'] is DateTime
            ? m['created_at'] as DateTime
            : DateTime.tryParse(m['created_at']?.toString() ?? '') ??
                DateTime.now(),
      );

  static double? _d(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }
}

/// Pack size helpers (label / barcode) — UI + datasource dono use karte
class PackSizeHelper {
  PackSizeHelper._();

  /// Qty ko saaf likho: 1.0 → "1", 0.5 → "0.5", 1.25 → "1.25"
  static String trimQty(double q) {
    final s = q.toStringAsFixed(3);
    return s.contains('.') ? s.replaceAll(RegExp(r'\.?0+$'), '') : s;
  }

  /// Product unit ke hisaab se label — kg 0.5 → "500 g", kg 2 → "2 KG",
  /// liter 0.25 → "250 ml", pcs 12 → "12 PCS"
  static String autoLabel(double qty, String unit) {
    final u = unit.toLowerCase();
    if (u == 'kg' && qty < 1) return '${(qty * 1000).round()} g';
    if (u == 'liter' && qty < 1) return '${(qty * 1000).round()} ml';
    final name = switch (u) {
      'kg'    => 'KG',
      'g'     => 'g',
      'liter' => 'Liter',
      'ml'    => 'ml',
      _       => u.toUpperCase(),
    };
    return '${trimQty(qty)} $name';
  }

  /// EAN-13 check digit (12 digit body par)
  static int ean13Check(String body12) {
    var sum = 0;
    for (var i = 0; i < 12; i++) {
      final d = int.parse(body12[i]);
      sum += i.isEven ? d : d * 3;
    }
    return (10 - (sum % 10)) % 10;
  }

  /// "20" + 10 digit sequence + check → 13 digit (GS1 in-store range)
  static String buildBarcode(int seq) {
    final body = '20${seq.toString().padLeft(10, '0')}';
    return '$body${ean13Check(body)}';
  }

  static bool isValidEan13(String code) =>
      RegExp(r'^\d{13}$').hasMatch(code) &&
      ean13Check(code.substring(0, 12)) == int.parse(code[12]);
}
