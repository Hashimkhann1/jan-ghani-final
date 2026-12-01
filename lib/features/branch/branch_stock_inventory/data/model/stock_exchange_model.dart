/// Exchange ka hisaab — screen ka preview aur DB save dono yahi use karte
/// hain taake dono mein farq na aaye.
class StockExchangeMath {
  final double fromCostPrice;
  final double fromQuantity;
  final double toStock;
  final double toCostPrice;
  final double toQuantity;

  const StockExchangeMath({
    required this.fromCostPrice,
    required this.fromQuantity,
    required this.toStock,
    required this.toCostPrice,
    required this.toQuantity,
  });

  /// Nikale gaye maal ki total cost.
  double get movedCost => fromCostPrice * fromQuantity;

  /// Target ki nayi cost — pehle se mojood stock ke saath weighted average.
  /// Negative stock ko 0 gina jata hai warna average bigar jata hai.
  double get newToCostPrice {
    final existing = toStock > 0 ? toStock : 0.0;
    final total    = existing + toQuantity;
    if (total <= 0) return toCostPrice;
    final cost = (existing * toCostPrice + movedCost) / total;
    return (cost * 100).roundToDouble() / 100;
  }
}

class StockExchangeRecord {
  final String   fromName;
  final String   fromUnit;
  final double   fromQuantity;
  final String   toName;
  final String   toUnit;
  final double   toQuantity;
  final double   movedCost;
  final String   userName;
  final DateTime createdAt;

  const StockExchangeRecord({
    required this.fromName,
    required this.fromUnit,
    required this.fromQuantity,
    required this.toName,
    required this.toUnit,
    required this.toQuantity,
    required this.movedCost,
    required this.userName,
    required this.createdAt,
  });

  /// Waste sirf tab matlab rakhta hai jab dono ka unit same ho.
  double? get waste => fromUnit.toLowerCase() == toUnit.toLowerCase()
      ? fromQuantity - toQuantity
      : null;

  factory StockExchangeRecord.fromMap(Map<String, dynamic> m) {
    double d(dynamic v) => double.tryParse('${v ?? 0}') ?? 0;
    final at = m['created_at'];
    return StockExchangeRecord(
      fromName:     '${m['from_product_name']}',
      fromUnit:     '${m['from_unit']}',
      fromQuantity: d(m['from_quantity']),
      toName:       '${m['to_product_name']}',
      toUnit:       '${m['to_unit']}',
      toQuantity:   d(m['to_quantity']),
      movedCost:    d(m['moved_cost']),
      userName:     '${m['user_name'] ?? ''}',
      createdAt:    at is DateTime ? at.toLocal() : DateTime.now(),
    );
  }
}
