// Warehouse ka banaya pack barcode (Supabase `product_pack_sizes`).
// Pack sirf scan shortcut hai: barcode → product + qty. Stock product ki
// apni unit (kg, litre, pcs) mein hi katta hai.

class PackBarcode {
  final String  id;
  final String  warehouseId;
  final String  productId;
  final String  barcode;
  final String  label;     // "1 KG", "500 g"
  final double  qty;       // product ki base unit mein
  final double? salePrice; // null = product price × qty

  const PackBarcode({
    required this.id,
    required this.warehouseId,
    required this.productId,
    required this.barcode,
    required this.label,
    required this.qty,
    this.salePrice,
  });

  /// Poore pack ki qeemat.
  double priceFor(double productPrice) =>
      salePrice ?? (productPrice * qty).roundToDouble();

  /// Cart line ka rate fi unit, taake rate × qty = pack ki qeemat bane.
  double unitPriceFor(double productPrice) => priceFor(productPrice) / qty;

  /// Supabase row aur local `branch_pack_barcodes` row — columns same hain.
  factory PackBarcode.fromMap(Map<String, dynamic> m) => PackBarcode(
        id:          m['id'].toString(),
        warehouseId: m['warehouse_id'].toString(),
        productId:   m['product_id'].toString(),
        barcode:     m['barcode'].toString().trim(),
        label:       m['pack_label']?.toString() ?? '',
        qty:         double.tryParse('${m['pack_qty']}') ?? 0,
        salePrice:   double.tryParse('${m['sale_price']}'),
      );
}
