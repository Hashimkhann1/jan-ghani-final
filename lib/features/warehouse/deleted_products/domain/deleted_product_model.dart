// Updated on 2026-12-27
// =============================================================
// deleted_product_model.dart — Deleted Products (S37)
// =============================================================

import 'package:jan_ghani_final/features/warehouse/warehouse_stock_inventory/data/model/product_model.dart';

/// Soft-deleted product + kis ne delete kiya (product_audit_log se).
class DeletedProduct {
  final ProductModel product;
  final String?      deletedBy;   // null = audit log mein record nahi

  const DeletedProduct({required this.product, this.deletedBy});

  String   get id        => product.id;
  DateTime get deletedAt => product.deletedAt ?? product.updatedAt;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return product.name.toLowerCase().contains(q) ||
        product.sku.toLowerCase().contains(q) ||
        product.barcodes.any((b) => b.toLowerCase().contains(q)) ||
        (product.categoryName?.toLowerCase().contains(q) ?? false) ||
        (product.companyName?.toLowerCase().contains(q) ?? false);
  }
}

/// Deleted product ka barcode jo ab kisi aur (chalte) product / pack par hai.
class BarcodeConflict {
  final String barcode;
  final String usedBy;

  const BarcodeConflict({required this.barcode, required this.usedBy});
}

/// User-friendly message wala error (screen par seedha dikhta hai).
class RestoreException implements Exception {
  final String message;
  const RestoreException(this.message);

  @override
  String toString() => message;
}
