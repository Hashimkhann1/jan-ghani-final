/// DB se barcode `text[]` ban kar "{111,222}" jaisa aata hai. Kuch purana
/// data bar bar escape ho kar "\"\\\"...111" jaisa bhi save hai. Is liye
/// brackets, quotes aur backslash hata kar saaf codes alag karo.
List<String> splitBarcodes(String? raw) => (raw ?? '')
    .split(RegExp(r'[{},"\\]'))
    .map((c) => c.trim())
    .where((c) => c.isNotEmpty)
    .toList();

class BranchStockModel {
  final String   id;
  final String   storeId;
  final String   productId;
  final String   sku;
  final String?  barcode;
  final String   name;
  final String?  description;
  final String   unitOfMeasure;
  final double   costPrice;
  final double   sellingPrice;
  final double?  wholesalePrice;
  final double   taxRate;
  final double   discount;
  final int      minStockLevel;
  final int      maxStockLevel;
  final int      reorderPoint;
  final bool     isActive;
  final bool     isTrackStock;
  final double   quantity;
  final double   reservedQuantity;
  final DateTime? lastCountedAt;
  final DateTime? lastMovementAt;
  final DateTime  updatedAt;
  final String?  shelfName; // ✅ NEW
  final String   productType; // physical | digital | digital_withdraw

  const BranchStockModel({
    required this.id,
    required this.storeId,
    required this.productId,
    required this.sku,
    this.barcode,
    required this.name,
    this.description,
    required this.unitOfMeasure,
    required this.costPrice,
    required this.sellingPrice,
    this.wholesalePrice,
    required this.taxRate,
    required this.discount,
    required this.minStockLevel,
    required this.maxStockLevel,
    required this.reorderPoint,
    required this.isActive,
    required this.isTrackStock,
    required this.quantity,
    required this.reservedQuantity,
    this.lastCountedAt,
    this.lastMovementAt,
    required this.updatedAt,
    this.shelfName, // ✅ NEW
    this.productType = 'physical',
  });

  /// Pack wali cart line ke liye: naam mein label, barcode pack ka — yehi
  /// receipt aur sale items mein save hota hai. Baqi sab wahi.
  BranchStockModel asPackLine(String label, String packBarcode) =>
      BranchStockModel(
        id: id, storeId: storeId, productId: productId, sku: sku,
        barcode: packBarcode, name: '$name ($label)',
        description: description, unitOfMeasure: unitOfMeasure,
        costPrice: costPrice, sellingPrice: sellingPrice,
        wholesalePrice: wholesalePrice, taxRate: taxRate, discount: discount,
        minStockLevel: minStockLevel, maxStockLevel: maxStockLevel,
        reorderPoint: reorderPoint, isActive: isActive,
        isTrackStock: isTrackStock, quantity: quantity,
        reservedQuantity: reservedQuantity, lastCountedAt: lastCountedAt,
        lastMovementAt: lastMovementAt, updatedAt: updatedAt,
        shelfName: shelfName, productType: productType,
      );

  // ── Getters ───────────────────────────────────────────────
  bool get isDigital         => productType != 'physical';
  bool get isDigitalWithdraw => productType == 'digital_withdraw';
  bool get isSimLoad         => sku == 'DIG-SIM';
  /// All digital products (Bank Transfer / Pay Bill / SIM Load / Cash
  /// Withdraw): cashier types the amount, the fee (= our profit) is added
  /// automatically.
  bool get usesFeeRule       => isDigital;

  /// SIM Load: flat Rs 10 per transaction. Others: Rs 10 per Rs 1000.
  double feeFor(double amount) {
    if (amount <= 0) return 0;
    return isSimLoad ? 10 : amount * 10 / 1000;
  }

  double get availableQuantity => quantity - reservedQuantity;

  bool get isLowStock =>
      isTrackStock && quantity <= reorderPoint && quantity > 0;
  bool get isOutOfStock => isTrackStock && quantity <= 0;

  String get stockStatus {
    if (isOutOfStock) return 'Out of Stock';
    if (isLowStock)   return 'Low Stock';
    return 'In Stock';
  }

  static String _fmt(double v) {
    if (v == v.truncateToDouble()) return v.toInt().toString();
    return v.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '');
  }

  String get costPriceLabel      => 'Rs ${_fmt(costPrice)}';
  String get sellingPriceLabel   => 'Rs ${_fmt(sellingPrice)}';
  String get wholesalePriceLabel =>
      wholesalePrice != null ? 'Rs ${_fmt(wholesalePrice!)}' : '—';
  String get taxRateLabel        => '${taxRate.toStringAsFixed(1)}%';
  String get discountLabel       => '${discount.toStringAsFixed(1)}%';
  String get quantityLabel       => _fmt(quantity);
  String get availableLabel      => '${_fmt(availableQuantity)} $unitOfMeasure';

  factory BranchStockModel.fromMap(Map<String, dynamic> map) {
    return BranchStockModel(
      id:               _str(map['inv_id'])           ?? '',
      storeId:          _str(map['store_id'])          ?? '',
      productId:        _str(map['product_id'])        ?? '',
      sku:              _str(map['sku'])               ?? '',
      barcode:          _str(map['barcode']),
      name:             _str(map['name'])              ?? '',
      description:      _str(map['description']),
      unitOfMeasure:    _str(map['unit_of_measure'])   ?? 'pcs',
      costPrice:        _dbl(map['cost_price'])        ?? 0.0,
      sellingPrice:     _dbl(map['selling_price'])     ?? 0.0,
      wholesalePrice:   _dbl(map['wholesale_price']),
      taxRate:          _dbl(map['tax_rate'])          ?? 0.0,
      discount:         _dbl(map['discount'])          ?? 0.0,
      minStockLevel:    _int(map['min_stock_level'])   ?? 0,
      maxStockLevel:    _int(map['max_stock_level'])   ?? 0,
      reorderPoint:     _int(map['reorder_point'])     ?? 0,
      isActive:         map['is_active']      as bool? ?? true,
      isTrackStock:     map['is_track_stock'] as bool? ?? true,
      quantity:         _dbl(map['quantity'])          ?? 0.0,
      reservedQuantity: _dbl(map['reserved_quantity']) ?? 0.0,
      lastCountedAt:    _date(map['last_counted_at']),
      lastMovementAt:   _date(map['last_movement_at']),
      updatedAt:        _date(map['updated_at'])       ?? DateTime.now(),
      shelfName:        _str(map['shelf_name']),       // ✅ NEW
      productType:      _str(map['product_type'])      ?? 'physical',
    );
  }

  static String?   _str(dynamic v) => v?.toString();
  static double?   _dbl(dynamic v) {
    if (v == null) return null;
    if (v is num)  return v.toDouble();
    return double.tryParse(v.toString());
  }
  static int?      _int(dynamic v) {
    if (v == null) return null;
    if (v is int)  return v;
    if (v is num)  return v.toInt();
    return int.tryParse(v.toString()) ?? double.tryParse(v.toString())?.toInt();
  }
  static DateTime? _date(dynamic v) {
    if (v == null)     return null;
    if (v is DateTime) return v.toLocal();
    return DateTime.tryParse(v.toString())?.toLocal();
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is BranchStockModel && id == other.id;
  @override
  int get hashCode => id.hashCode;
}