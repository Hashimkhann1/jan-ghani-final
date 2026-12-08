import 'package:flutter_test/flutter_test.dart';
import 'package:jan_ghani_final/features/branch/sale_invoice/data/model/pack_barcode_model.dart';
import 'package:jan_ghani_final/features/branch/sale_invoice/data/model/sale_invoice_model.dart';

PackBarcode _pack({String qty = '1.000', String? price}) => PackBarcode.fromMap({
      'id': 'p1',
      'warehouse_id': 'w1',
      'product_id': 'chini',
      'barcode': '2000000000015',
      'pack_label': '1 KG',
      'pack_qty': qty,
      'sale_price': price,
    });

void main() {
  test('apni price ho to wahi, warna product price × qty (round)', () {
    expect(_pack(price: '150.00').priceFor(160), 150);
    expect(_pack(qty: '0.250').priceFor(163), 41);
  });

  test('rate × pack qty = pack ki qeemat', () {
    final pack = _pack(qty: '0.300', price: '95');
    expect(pack.unitPriceFor(300) * pack.qty, closeTo(95, 0.0001));
  });

  test('held invoice mein pack line yaad rehti hai', () {
    final json = {
      'cartId': 'c1', 'packId': 'p1', 'productId': 'chini',
      'productName': 'Chini (1 KG)', 'sku': 'S1', 'costPrice': 140,
      'sellingPrice': 160, 'quantity': 1, 'salePrice': 150,
    };
    final item = CartItem.fromJson(json).copyWith(quantity: 2);
    expect(item.packId, 'p1');
    expect(CartItem.fromJson(item.toJson()).packId, 'p1');
    expect(item.subTotal, 300);
  });
}
