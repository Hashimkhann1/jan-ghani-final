// Updated on 2026-12-27
// =============================================================
// deleted_products_screen.dart — Deleted Products (S37)
// Session 19 list pattern: TopBar · search · table · footer + pager.
// Row tap → poori detail; Recover → product wapas active stock mein.
// Access: `deleted_products.view / .restore` — default sirf Owner.
// =============================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/color/warehouse_color.dart';
import 'package:jan_ghani_final/core/extension/app_extention.dart';
import 'package:jan_ghani_final/features/warehouse/branch_returns/presentation/widgets/branch_return_parts.dart'
    show fmtReturnDate, fmtReturnQty;
import 'package:jan_ghani_final/features/warehouse/warehouse_permissions/presentation/provider/warehouse_permissions_provider.dart';

import '../../domain/deleted_product_model.dart';
import '../provider/deleted_products_provider.dart';
import '../widgets/deleted_product_dialogs.dart';

// Column flex
const _cProduct  = 30;
const _cCategory = 18;
const _cPrice    = 12;
const _cStock    = 12;
const _cDeleted  = 20;
const _cAction   = 130.0;
const _minWidth  = 980.0;

class DeletedProductsScreen extends ConsumerStatefulWidget {
  const DeletedProductsScreen({super.key});

  @override
  ConsumerState<DeletedProductsScreen> createState() =>
      _DeletedProductsScreenState();
}

class _DeletedProductsScreenState extends ConsumerState<DeletedProductsScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(deletedProductsProvider.notifier).load();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _open(DeletedProduct d, bool canRestore) async {
    final restore =
        await DeletedProductDetailDialog.show(context, d, canRestore: canRestore);
    if (restore && mounted) await _restore(d);
  }

  Future<void> _restore(DeletedProduct d) async {
    final ok = await RestoreProductDialog.show(context, d);
    if (!ok || !mounted) return;
    final width = MediaQuery.of(context).size.width;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: WarehouseAppColor.success,
        margin: EdgeInsets.only(
            left: width > 460 ? width - 440 : 16, right: 20, bottom: 20),
        content: Text('"${d.product.name}" Stock mein wapas aa gaya',
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600,
                color: WarehouseAppColor.white)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final s          = ref.watch(deletedProductsProvider);
    final n          = ref.read(deletedProductsProvider.notifier);
    final canRestore = ref.watch(warehouseAccessProvider).can(kDeletedRestoreKey);

    return Scaffold(
      backgroundColor: WarehouseAppColor.grey100,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TopBar(total: s.all.length, loading: s.isLoading, onRefresh: n.load),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: _SearchCard(
              controller: _searchCtrl,
              onChanged:  n.onSearch,
            ),
          ),
          if (s.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: _ErrorBanner(message: s.error!, onRetry: n.load),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: _Table(
                state:     s,
                onPage:    n.onPage,
                onOpen:    (d) => _open(d, canRestore),
                onRestore: canRestore ? _restore : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// TOP BAR
// ─────────────────────────────────────────────────────────────
class _TopBar extends StatelessWidget {
  final int          total;
  final bool         loading;
  final VoidCallback onRefresh;
  const _TopBar({
    required this.total,
    required this.loading,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: const BoxDecoration(
        color:  WarehouseAppColor.surface,
        border: Border(bottom: BorderSide(color: WarehouseAppColor.grey200)),
      ),
      child: Row(
        children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color:        WarehouseAppColor.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: const Icon(Icons.auto_delete_outlined,
                size: 20, color: WarehouseAppColor.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Deleted Products',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w700,
                        color: WarehouseAppColor.textPrimary)),
                Text('$total delete hue products. Recover karne par Stock mein wapas aate hain',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, color: WarehouseAppColor.textSecondary)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: loading ? null : onRefresh,
            style: deletedOutlineStyle(),
            icon: loading
                ? const SizedBox(
                    width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Refresh'),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// SEARCH
// ─────────────────────────────────────────────────────────────
class _SearchCard extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String>  onChanged;
  const _SearchCard({required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c, width: w));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:        WarehouseAppColor.surface,
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: WarehouseAppColor.grey200),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SizedBox(
            height: 40,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (_, value, __) => TextField(
                controller: controller,
                onChanged:  onChanged,
                style:      const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText:  'Naam, SKU, barcode, category ya company...',
                  hintStyle: const TextStyle(
                      color: WarehouseAppColor.textHint, fontSize: 13),
                  prefixIcon: const Icon(Icons.search_rounded,
                      color: WarehouseAppColor.grey400, size: 18),
                  suffixIcon: value.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 16),
                          onPressed: () {
                            controller.clear();
                            onChanged('');
                          }),
                  filled:         true,
                  fillColor:      WarehouseAppColor.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  border:         border(WarehouseAppColor.grey300),
                  enabledBorder:  border(WarehouseAppColor.grey300),
                  focusedBorder:  border(WarehouseAppColor.primary, 1.5),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String       message;
  final VoidCallback onRetry;
  const _ErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color:        WarehouseAppColor.errorLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        const Icon(Icons.error_outline_rounded,
            size: 18, color: WarehouseAppColor.error),
        const SizedBox(width: 10),
        Expanded(
          child: Text('Load nahi hua: $message',
              maxLines: 3, overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 13, color: WarehouseAppColor.error)),
        ),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// TABLE
// ─────────────────────────────────────────────────────────────
class _Table extends StatelessWidget {
  final DeletedProductsState          state;
  final ValueChanged<int>             onPage;
  final ValueChanged<DeletedProduct>  onOpen;
  final ValueChanged<DeletedProduct>? onRestore;

  const _Table({
    required this.state,
    required this.onPage,
    required this.onOpen,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    const size  = DeletedProductsState.pageSize;
    final list  = state.filtered;
    final rows  = list.skip(state.page * size).take(size).toList();

    Widget body;
    if (state.isLoading && state.all.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (rows.isEmpty) {
      body = _EmptyState(
          text: state.all.isEmpty
              ? 'Koi deleted product nahi'
              : 'Search se koi product nahi mila');
    } else {
      body = ListView.builder(
        itemCount:  rows.length,
        itemExtent: 65,
        itemBuilder: (_, i) => _Row(
          key:       ValueKey(rows[i].id),
          item:      rows[i],
          onTap:     () => onOpen(rows[i]),
          onRestore: onRestore == null ? null : () => onRestore!(rows[i]),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color:        WarehouseAppColor.surface,
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: WarehouseAppColor.grey200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: c.maxWidth < _minWidth ? _minWidth : c.maxWidth,
                child: Column(children: [
                  const _Header(),
                  Expanded(child: body),
                ]),
              ),
            ),
          ),
        ),
        _Footer(
          page:   state.page,
          total:  list.length,
          shown:  rows.length,
          onPage: onPage,
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    Widget th(String t, int flex, [TextAlign a = TextAlign.left]) => Expanded(
        flex: flex,
        child: Text(t,
            textAlign: a,
            style: const TextStyle(
                fontSize: 11, fontWeight: FontWeight.w600,
                color: WarehouseAppColor.textSecondary, letterSpacing: 0.6)));
    return Container(
      height:  46,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color:  Color(0xFFF8FAFC),
        border: Border(bottom: BorderSide(color: WarehouseAppColor.grey200)),
      ),
      child: Row(children: [
        th('PRODUCT', _cProduct),
        th('CATEGORY / COMPANY', _cCategory),
        th('PURCHASE', _cPrice, TextAlign.right),
        th('SALE', _cPrice, TextAlign.right),
        th('STOCK', _cStock, TextAlign.right),
        const SizedBox(width: 28),
        th('DELETE HUA', _cDeleted),
        const SizedBox(width: _cAction),
      ]),
    );
  }
}

class _Row extends StatefulWidget {
  final DeletedProduct item;
  final VoidCallback   onTap;
  final VoidCallback?  onRestore;
  const _Row({super.key, required this.item, required this.onTap, this.onRestore});

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _hover = false;

  @override
  void deactivate() {
    _hover = false;
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.item.product;
    const strong = TextStyle(
        fontSize: 13.5, fontWeight: FontWeight.w600,
        color: WarehouseAppColor.textPrimary);
    const muted = TextStyle(
        fontSize: 12, color: WarehouseAppColor.textSecondary);

    Widget two(String a, String b, {TextStyle top = strong}) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(a, maxLines: 1, overflow: TextOverflow.ellipsis, style: top),
            const SizedBox(height: 2),
            Text(b, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
          ],
        );
    Widget num(String t, int flex) => Expanded(
        flex: flex,
        child: Text(t,
            maxLines: 1, overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right, style: strong));

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit:  (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: _hover ? WarehouseAppColor.grey100 : Colors.transparent,
            border: const Border(
                bottom: BorderSide(color: WarehouseAppColor.grey100)),
          ),
          child: Row(children: [
            Expanded(
              flex: _cProduct,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: two(
                  p.name,
                  p.primaryBarcode == null
                      ? p.sku
                      : '${p.sku} · ${p.primaryBarcode}'
                        '${p.barcodes.length > 1 ? ' +${p.barcodes.length - 1}' : ''}',
                ),
              ),
            ),
            Expanded(
              flex: _cCategory,
              child: two(p.categoryName ?? '—', p.companyName ?? '—',
                  top: strong.copyWith(fontWeight: FontWeight.w500)),
            ),
            num('Rs ${p.purchasePrice.pkrFormat}', _cPrice),
            num('Rs ${p.sellingPrice.pkrFormat}', _cPrice),
            num('${fmtReturnQty(p.quantity)} ${p.unitOfMeasure}', _cStock),
            const SizedBox(width: 28),
            Expanded(
              flex: _cDeleted,
              child: two(fmtReturnDate(widget.item.deletedAt),
                  widget.item.deletedBy ?? '—',
                  top: strong.copyWith(fontWeight: FontWeight.w500)),
            ),
            SizedBox(
              width: _cAction,
              child: Align(
                alignment: Alignment.centerRight,
                child: widget.onRestore == null
                    ? const Icon(Icons.visibility_outlined,
                        size: 20, color: WarehouseAppColor.textSecondary)
                    : OutlinedButton.icon(
                        onPressed: widget.onRestore,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: WarehouseAppColor.success,
                          side: BorderSide(
                              color: WarehouseAppColor.success.withOpacity(0.5)),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          textStyle: kDeletedBtnText,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.restore_rounded, size: 16),
                        label: const Text('Recover'),
                      ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String text;
  const _EmptyState({required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.auto_delete_outlined,
              size: 44, color: WarehouseAppColor.grey300),
          const SizedBox(height: 10),
          Text(text,
              style: const TextStyle(
                  fontSize: 14, color: WarehouseAppColor.textSecondary)),
        ]),
      );
}

class _Footer extends StatelessWidget {
  final int page, total, shown;
  final ValueChanged<int> onPage;
  const _Footer({
    required this.page,
    required this.total,
    required this.shown,
    required this.onPage,
  });

  @override
  Widget build(BuildContext context) {
    const size  = DeletedProductsState.pageSize;
    final pages = total == 0 ? 1 : (total / size).ceil();
    final first = shown == 0 ? 0 : page * size + 1;
    final last  = shown == 0 ? 0 : page * size + shown;
    const muted = TextStyle(
        fontSize: 12.5, color: WarehouseAppColor.textSecondary);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: WarehouseAppColor.grey200))),
      child: Row(children: [
        Expanded(
          child: Text('Showing $first–$last of $total',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
        ),
        IconButton(
          tooltip: 'Pichla page',
          onPressed: page > 0 ? () => onPage(page - 1) : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Text('Page ${page + 1} / $pages', style: muted),
        IconButton(
          tooltip: 'Agla page',
          onPressed: page < pages - 1 ? () => onPage(page + 1) : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ]),
    );
  }
}
