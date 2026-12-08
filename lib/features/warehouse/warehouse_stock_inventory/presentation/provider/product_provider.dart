// Updated on 2026-12-02 10:47 AM
// =============================================================
// product_provider.dart
// UPDATED: barcode String? → barcodes List<String>
// UPDATED: dependency injection — ProductRemoteDataSource inject ho
// UPDATED: AppConfig.warehouseId inject ho — test mein mock ho sake
// =============================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/config/app_config.dart';
import 'package:jan_ghani_final/features/warehouse/auth/local/auth_local_storage.dart';
import '../../data/datasource/product_remote_datasource.dart';
import '../../data/model/product_model.dart';

// ── State ─────────────────────────────────────────────────────
class ProductState {
  final List<ProductModel> allProducts;
  final String             searchQuery;
  final String             filterStatus;
  final String             filterCategory;
  final String             filterCompany;
  final bool               isLoading;
  final String?            errorMessage;
  final List<ProductModel> filteredProducts; // ✅ ab cached field hai, getter nahi

  const ProductState({
    this.allProducts     = const [],
    this.searchQuery     = '',
    this.filterStatus    = 'all',
    this.filterCategory  = 'all',
    this.filterCompany   = 'all',
    this.isLoading       = false,
    this.errorMessage,
    this.filteredProducts = const [], // ✅
  });

  // ✅ Sirf yahan calculate hota hai — copyWith ke andar
  ProductState copyWith({
    List<ProductModel>? allProducts,
    String?             searchQuery,
    String?             filterStatus,
    String?             filterCategory,
    String?             filterCompany,
    bool?               isLoading,
    String?             errorMessage,
  }) {
    final newAllProducts    = allProducts    ?? this.allProducts;
    final newSearchQuery    = searchQuery    ?? this.searchQuery;
    final newFilterStatus   = filterStatus   ?? this.filterStatus;
    final newFilterCategory = filterCategory ?? this.filterCategory;
    final newFilterCompany  = filterCompany  ?? this.filterCompany;

    // ✅ Sirf tab recalculate hoga jab in mein se koi change ho
    final newFiltered = (allProducts != null || searchQuery != null ||
        filterStatus != null || filterCategory != null || filterCompany != null)
        ? _computeFiltered(newAllProducts, newSearchQuery, newFilterStatus,
            newFilterCategory, newFilterCompany)
        : filteredProducts; // ← same list reuse, no loop

    return ProductState(
      allProducts:      newAllProducts,
      searchQuery:      newSearchQuery,
      filterStatus:     newFilterStatus,
      filterCategory:   newFilterCategory,
      filterCompany:    newFilterCompany,
      isLoading:        isLoading  ?? this.isLoading,
      errorMessage:     errorMessage,
      filteredProducts: newFiltered,
    );
  }

  // ✅ Static method — class ke bahar koi dependency nahi
  static List<ProductModel> _computeFiltered(
      List<ProductModel> all,
      String query,
      String status,
      String category,
      String company,
      ) {
    return all.where((p) {
      if (p.deletedAt != null)                               return false;
      if (status == 'active'    && !p.isActive)   return false;
      if (status == 'inactive'  &&  p.isActive)   return false;
      if (status == 'low_stock' && !p.isLowStock) return false;
      if (status == 'out_stock' && !p.isOutOfStock) return false;
      if (status == 'in_stock'  &&  p.quantity <= 0) return false;
      if (category != 'all' && p.categoryId != category)    return false;
      if (company  != 'all' && p.companyId  != company)     return false;
      if (query.isNotEmpty) {
        final q = query.toLowerCase();
        return p.name.toLowerCase().contains(q)              ||
            p.sku.toLowerCase().contains(q)               ||
            p.barcodes.any((b) => b.toLowerCase().contains(q)) ||
            (p.categoryName?.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();
  }

  int get totalCount    => allProducts.where((p) => p.deletedAt == null).length;
  int get activeCount   => allProducts.where((p) => p.isActive && p.deletedAt == null).length;
  int get lowStockCount => allProducts.where((p) => p.isLowStock && p.deletedAt == null).length;
}

// ── Notifier ──────────────────────────────────────────────────
class ProductNotifier extends StateNotifier<ProductState> {
  final ProductRemoteDataSource _ds;
  final String _wid;             // ✅ inject — AppConfig direct nahi

  // ✅ warehouseId bhi inject — test mein 'wh-001' pass kar sako
  ProductNotifier(this._ds, this._wid) : super(const ProductState());

  Future<({String? id, String? name})> _currentUser() async {
    try {
      final userMap = await AuthLocalStorage.loadUser();
      if (userMap == null) return (id: null, name: null);
      return (
      id:   userMap['id']?.toString(),
      name: userMap['full_name']?.toString() ?? userMap['username']?.toString(),
      );
    } catch (_) {
      // Test environment mein SharedPreferences nahi hoti
      return (id: null, name: null);
    }
  }

  // ── Load ──────────────────────────────────────────────────
  Future<void> loadProducts() async {
    state = state.copyWith(isLoading: true);
    try {
      final products = await _ds.getAll(_wid);
      state = state.copyWith(allProducts: products, isLoading: false);
    } catch (e) {
      state = state.copyWith(
          isLoading: false, errorMessage: 'Load karne mein masla: $e');
    }
  }

  // ── Add ───────────────────────────────────────────────────
  Future<void> addProduct({
    required String  sku,
    required String  name,
    List<String>     barcodes = const [],
    String?          description,
    String?          categoryId,
    String?          companyId,
    required String  unitOfMeasure,
    required double  purchasePrice,
    required double  sellingPrice,
    double?          wholesalePrice,
    required double  taxRate,
    required int     minStockLevel,
    int?             maxStockLevel,
    required int     reorderPoint,
    required bool    isActive,
    required bool    isTrackStock,
    required double  initialQty,
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      final exists = await _ds.skuExists(sku, _wid);
      if (exists) {
        state = state.copyWith(
            isLoading: false, errorMessage: 'SKU "$sku" already exists');
        return;
      }

      final user    = await _currentUser();
      final product = ProductModel(
        id: '', warehouseId: _wid, sku: sku,
        barcodes: barcodes,
        name: name, description: description,
        categoryId: categoryId,
        companyId: companyId,
        unitOfMeasure: unitOfMeasure,
        purchasePrice: purchasePrice, sellingPrice: sellingPrice,
        wholesalePrice: wholesalePrice,
        taxRate: taxRate, minStockLevel: minStockLevel,
        maxStockLevel: maxStockLevel, reorderPoint: reorderPoint,
        isActive: isActive, isTrackStock: isTrackStock,
        createdAt: DateTime.now(), updatedAt: DateTime.now(),
      );

      final saved = await _ds.add(
        product: product, initialQty: initialQty,
        userId: user.id, userName: user.name,
      );
      state = state.copyWith(
          allProducts: [...state.allProducts, saved], isLoading: false);
    } catch (e) {
      state = state.copyWith(
          isLoading: false,
          errorMessage: await _friendlyError(e, 'Add', barcodes: barcodes));
    }
  }

  // Postgres ki ugly DB error ko aam user ke samajhne layak message banata hai.
  // Khaas tor par duplicate barcode (products_warehouse_id_barcode_key / 23505)
  // ko pakad kar saaf message deta hai — saath us product ka NAAM bhi jis par
  // yeh barcode pehle se hai.
  //
  // RELIABLE tareeqa: error string parse karne ke bajaye, jo barcodes add/update
  // ho rahe the unhi ko DB mein check karte hain — pehla jo clash kare uska
  // product naam dikha dete hain. (Regex sirf aakhri fallback.)
  Future<String> _friendlyError(
    Object e,
    String action, {
    List<String> barcodes = const [],
    String? excludeId,
  }) async {
    final s   = e.toString();
    final low = s.toLowerCase();

    final isDuplicateBarcode =
        low.contains('products_warehouse_id_barcode_key') ||
            (low.contains('23505') && low.contains('barcode'));

    if (isDuplicateBarcode) {
      // 1) Actual barcodes me se konsa pehle se kisi product par hai?
      for (final bc in barcodes) {
        final code = bc.trim();
        if (code.isEmpty) continue;
        try {
          final owner =
              await _ds.productNameByBarcode(code, _wid, excludeId: excludeId);
          if (owner != null && owner.isNotEmpty) {
            return 'Barcode "$code" pehle se "$owner" par mojood hai. '
                'Please alag barcode use karein.';
          }
        } catch (_) {
          // is barcode ka lookup fail — agla try karo
        }
      }

      // 2) Fallback: error string se barcode nikaal kar (naam ke baghair)
      final bc = _extractDuplicateBarcode(s);
      final bcPart =
          (bc != null && bc.isNotEmpty) ? 'Barcode "$bc"' : 'Yeh barcode';
      return '$bcPart pehle se kisi aur product par mojood hai. '
          'Please alag barcode use karein.';
    }
    return '$action karne mein masla: $e';
  }

  // Error detail se duplicate barcode value nikalta hai, e.g.
  // "Key (warehouse_id, barcode)=(<uuid>, f) already exists" → "f".
  String? _extractDuplicateBarcode(String err) {
    final m = RegExp(r'=\([^,]+,\s*([^)]*)\)\s*already exists')
        .firstMatch(err);
    return m?.group(1)?.trim();
  }

  // ── Update ────────────────────────────────────────────────
  Future<void> updateProduct(ProductModel updated, {double? newQty}) async {
    state = state.copyWith(isLoading: true);
    try {
      final exists = await _ds.skuExists(updated.sku, _wid,
          excludeId: updated.id);
      if (exists) {
        state = state.copyWith(
            isLoading: false,
            errorMessage: 'SKU "${updated.sku}" already exists');
        return;
      }

      final oldProduct =
      state.allProducts.firstWhere((p) => p.id == updated.id);
      final user = await _currentUser();

      final fresh = await _ds.update(
        oldProduct: oldProduct, newProduct: updated,
        newQty: newQty ?? updated.quantity,
        userId: user.id, userName: user.name,
      );
      final list = state.allProducts
          .map((p) => p.id == fresh.id ? fresh : p)
          .toList();
      state = state.copyWith(allProducts: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(
          isLoading: false,
          errorMessage: await _friendlyError(e, 'Update',
              barcodes: updated.barcodes, excludeId: updated.id));
    }
  }

  // ── Add one barcode (New Purchase Invoice → barcode dialog) ──
  // Return: null = kamyab (state mein product taaza), warna error message.
  // isLoading/errorMessage NAHI chhoota — Stock screen ka spinner/snackbar
  // purchase invoice ke dialog se na bhadke.
  Future<String?> addBarcode(String productId, String barcode) async {
    try {
      final user  = await _currentUser();
      final fresh = await _ds.addBarcode(
        productId: productId, warehouseId: _wid, barcode: barcode,
        userId: user.id, userName: user.name,
      );
      final found = state.allProducts.any((p) => p.id == fresh.id);
      final list  = found
          ? state.allProducts.map((p) => p.id == fresh.id ? fresh : p).toList()
          : [...state.allProducts, fresh];
      state = state.copyWith(allProducts: list);
      return null;
    } catch (e) {
      final msg = e.toString();
      return msg.startsWith('Exception: ') ? msg.substring(11) : 'Barcode save nahi hua: $msg';
    }
  }

  // ── Delete ────────────────────────────────────────────────
  Future<void> deleteProduct(String id) async {
    state = state.copyWith(isLoading: true);
    try {
      final product = state.allProducts.firstWhere((p) => p.id == id);
      final user    = await _currentUser();

      await _ds.delete(
        id: id, product: product,
        userId: user.id, userName: user.name,
      );
      final updated = state.allProducts
          .map((p) => p.id == id
          ? p.copyWith(deletedAt: DateTime.now())
          : p)
          .toList();
      state = state.copyWith(allProducts: updated, isLoading: false);
    } catch (e) {
      state = state.copyWith(
          isLoading: false, errorMessage: 'Delete karne mein masla: $e');
    }
  }

  // ── Filters ───────────────────────────────────────────────
  void onSearchChanged(String q)         => state = state.copyWith(searchQuery: q);
  void onFilterStatusChanged(String f)   => state = state.copyWith(filterStatus: f);
  void onFilterCategoryChanged(String c) => state = state.copyWith(filterCategory: c);
  void onFilterCompanyChanged(String c)  => state = state.copyWith(filterCompany: c);
  void clearError()                      => state = state.copyWith(errorMessage: null);
}

// ── Datasource Provider ───────────────────────────────────────
// ✅ Alag provider — test mein override karna easy
final productDataSourceProvider = Provider<ProductRemoteDataSource>(
      (ref) => ProductRemoteDataSource(),
);

// ── Main Provider ─────────────────────────────────────────────
// ✅ ds aur warehouseId dono inject
final productProvider =
StateNotifierProvider<ProductNotifier, ProductState>((ref) {
  final ds       = ref.watch(productDataSourceProvider);
  final wid      = AppConfig.warehouseId;           // sirf yahan AppConfig
  final notifier = ProductNotifier(ds, wid);
  notifier.loadProducts();
  return notifier;
});
