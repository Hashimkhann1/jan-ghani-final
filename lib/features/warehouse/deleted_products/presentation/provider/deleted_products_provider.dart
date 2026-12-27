// Updated on 2026-12-27
// =============================================================
// deleted_products_provider.dart (S37)
// List ek dafa load; search + pages client-side.
// =============================================================

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/config/app_config.dart';
import 'package:jan_ghani_final/features/warehouse/auth/presentation/provider/auth_provider.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_permissions/domain/warehouse_permission_catalog.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_permissions/presentation/provider/warehouse_permissions_provider.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_stock_inventory/presentation/provider/product_provider.dart';

import '../../data/deleted_products_datasource.dart';
import '../../domain/deleted_product_model.dart';

const kDeletedRestoreKey = '${WarehousePermissionCatalog.deletedProducts}.restore';

class DeletedProductsState {
  static const pageSize = 50;

  final List<DeletedProduct> all;
  final String               search;
  final int                  page;
  final bool                 isLoading;
  final String?              error;

  const DeletedProductsState({
    this.all       = const [],
    this.search    = '',
    this.page      = 0,
    this.isLoading = false,
    this.error,
  });

  List<DeletedProduct> get filtered =>
      all.where((d) => d.matches(search)).toList();

  DeletedProductsState copyWith({
    List<DeletedProduct>? all,
    String?               search,
    int?                  page,
    bool?                 isLoading,
    String?               error,
    bool                  clearError = false,
  }) =>
      DeletedProductsState(
        all:       all       ?? this.all,
        search:    search    ?? this.search,
        page:      page      ?? this.page,
        isLoading: isLoading ?? this.isLoading,
        error:     clearError ? null : (error ?? this.error),
      );
}

class DeletedProductsNotifier extends StateNotifier<DeletedProductsState> {
  DeletedProductsNotifier(this._ref, this._ds, this._wid)
      : super(const DeletedProductsState());

  final Ref                       _ref;
  final DeletedProductsDatasource _ds;
  final String                    _wid;

  Future<void> load() async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _ds.getDeleted(_wid);
      if (!mounted) return;
      state = state.copyWith(all: list, isLoading: false, page: 0);
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(isLoading: false, error: '$e');
    }
  }

  void onSearch(String q) => state = state.copyWith(search: q, page: 0);
  void onPage(int p)      => state = state.copyWith(page: p);

  Future<List<BarcodeConflict>> conflicts(String productId) =>
      _ds.barcodeConflicts(productId);

  /// null = kamyab, warna error message.
  Future<String?> restore(DeletedProduct d, Set<String> dropBarcodes) async {
    if (!_ref.read(warehouseAccessProvider).can(kDeletedRestoreKey)) {
      return 'Aap ko recover karne ki ijazat nahi';
    }
    final user = _ref.read(authProvider).user;
    // Stock list: dialog ke beech screen band ho to bhi taaza ho
    final products = _ref.read(productProvider.notifier);
    try {
      await _ds.restore(
        productId:    d.id,
        warehouseId:  _wid,
        dropBarcodes: dropBarcodes,
        userId:       user?.id,
        userName:     user?.fullName,
      );
    } catch (e) {
      return e is RestoreException ? e.message : 'Recover nahi hua: $e';
    }
    products.loadProducts();
    if (mounted) {
      final left = state.all.where((x) => x.id != d.id).toList();
      state = state.copyWith(all: left);
      final pages = (state.filtered.length / DeletedProductsState.pageSize).ceil();
      if (state.page > 0 && state.page >= pages) onPage(pages < 1 ? 0 : pages - 1);
    }
    return null;
  }
}

final deletedProductsDatasourceProvider =
    Provider<DeletedProductsDatasource>((ref) => DeletedProductsDatasource());

final deletedProductsProvider = StateNotifierProvider.autoDispose<
    DeletedProductsNotifier, DeletedProductsState>(
  (ref) => DeletedProductsNotifier(
      ref, ref.watch(deletedProductsDatasourceProvider), AppConfig.warehouseId),
);
