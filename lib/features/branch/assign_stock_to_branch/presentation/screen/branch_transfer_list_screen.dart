// Branch Transfer List Screen — updated with inventory-style summary header
import 'package:jan_ghani_final/core/widget/responsive.dart';
import 'dart:async';

import 'package:jan_ghani_final/core/color/branch_color.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/color/app_color.dart';
import '../../../../../core/widget/app_icon.dart';
import '../../../../../core/widget/pagination_bar.dart';
import '../../../reports/presentation/widget/report_table.dart';
import '../../data/datasource/stock_transfer_remote_datasource.dart';
import '../../data/model/stock_transfer_model.dart';
import '../provider/stock_transfer_provider.dart';
import 'stock_transfer_detail_screen.dart';

final _transferDateFmt = DateFormat('dd MMM yyyy');

const _kTabStatus = ['pending', 'accepted', 'rejected'];

// ── Shortcuts ───────────────────────────────────────────────────
//  Ctrl+1..3 : Pending / Accepted / Rejected      F5 : refresh
//  PageUp / PageDown : previous / next page      Ctrl+F : search
//  ↑↓ row select → Enter open      Esc : panel band / selection clear
//  Pending panel khula ho:  Ctrl+Enter / Ctrl+S accept    Ctrl+R reject
class BranchTransferListScreen extends ConsumerStatefulWidget {
  const BranchTransferListScreen({super.key});

  @override
  ConsumerState<BranchTransferListScreen> createState() =>
      _BranchTransferListScreenState();
}

class _BranchTransferListScreenState
    extends ConsumerState<BranchTransferListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Slide-over transfer panel ─────────────────────────────
  String?        _selectedId;
  StockTransfer? _selectedTransfer;   // cache — page badalne par bhi rahe
  bool           _panelOpen = false;
  String?        _cursorId;           // arrow keys se select hui row

  // ── Search ────────────────────────────────────────────────
  final _searchController = TextEditingController();
  final _searchFocus      = FocusNode();
  Timer? _searchDebounce;

  void _onSearchChanged(String value) {
    setState(() {}); // clear (✕) button show/hide
    _searchDebounce?.cancel();
    _searchDebounce =
        Timer(const Duration(milliseconds: 400), () => _runSearch(value));
  }

  void _runSearch(String value) {
    _searchDebounce?.cancel();
    if (!mounted) return;
    setState(() => _cursorId = null);
    ref.read(stockTransferProvider.notifier).setSearch(value);
  }

  void _clearSearch() {
    _searchController.clear();
    _runSearch('');
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    // Dialog khula ho ya doosri screen top par ho to kuch na karo.
    if (!(ModalRoute.of(context)?.isCurrent ?? true) ||
        Navigator.of(context, rootNavigator: true).canPop()) {
      return false;
    }

    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed) return false; // sidebar shortcuts
    final ctrl = keyboard.isControlPressed;
    final key  = event.logicalKey;
    final data = ref.read(stockTransferProvider).value;
    final rows = data?.rows ?? const <StockTransfer>[];

    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      if (ctrl || _panelOpen || rows.isEmpty) return false;
      final step    = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
      final current = rows.indexWhere((t) => t.id == _cursorId);
      final next =
          current < 0 ? 0 : (current + step).clamp(0, rows.length - 1);
      setState(() => _cursorId = rows[next].id);
      return true;
    }
    if (event is! KeyDownEvent) return false;

    if (key == LogicalKeyboardKey.escape) {
      if (_panelOpen) {
        _closePanel();
        return true;
      }
      if (_cursorId != null) {
        setState(() => _cursorId = null);
        return true;
      }
      if (_searchController.text.isNotEmpty) {
        _clearSearch();
        return true;
      }
      return false;
    }
    if (key == LogicalKeyboardKey.f5) {
      ref.read(stockTransferProvider.notifier).refresh();
      return true;
    }

    const pageSteps = [LogicalKeyboardKey.pageUp, LogicalKeyboardKey.pageDown];
    if (pageSteps.contains(key)) {
      if (_panelOpen || data == null) return false;
      final step = key == LogicalKeyboardKey.pageDown ? 1 : -1;
      final next = (data.page + step).clamp(0, data.pageCount - 1);
      if (next != data.page) {
        setState(() => _cursorId = null);
        ref.read(stockTransferProvider.notifier).setPage(next);
      }
      return true;
    }

    if (ctrl) {
      if (key == LogicalKeyboardKey.keyF) {
        if (_panelOpen) return false;
        _searchFocus.requestFocus();
        _searchController.selection = TextSelection(
            baseOffset: 0, extentOffset: _searchController.text.length);
        return true;
      }
      final tab = [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
      ].indexOf(key);
      if (tab >= 0) {
        _tabController.animateTo(tab);
        return true;
      }
      return false;
    }

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_panelOpen) return false;
      final t = rows.firstWhereOrNull((t) => t.id == _cursorId);
      if (t == null) return false;
      _openTransfer(t);
      return true;
    }
    return false;
  }

  void _openTransfer(StockTransfer t) => setState(() {
        _searchFocus.unfocus();
        _cursorId         = t.id;
        _selectedId       = t.id;
        _selectedTransfer = t;
        _panelOpen        = true;
      });

  void _closePanel() {
    setState(() => _panelOpen = false);
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted && !_panelOpen) {
        setState(() { _selectedId = null; _selectedTransfer = null; });
      }
    });
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    _searchController.text =
        ref.read(stockTransferProvider).value?.query ?? '';
    // Provider global hai — pichli dafa jo tab khula tha wahi select ho.
    final lastStatus = ref.read(stockTransferProvider).value?.status;
    final lastTab    = _kTabStatus.indexOf(lastStatus ?? 'pending');
    _tabController = TabController(
        length: 3, vsync: this, initialIndex: lastTab < 0 ? 0 : lastTab);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      final status = _kTabStatus[_tabController.index];
      if (ref.read(stockTransferProvider).value?.status != status) {
        ref.read(stockTransferProvider.notifier).setStatus(status);
        _cursorId = null;
        _closePanel();
      }
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _tabController.dispose();
    _searchDebounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asyncTransfers = ref.watch(stockTransferProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor:  Colors.white,
        elevation:        0,
        surfaceTintColor: Colors.transparent,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Stock Transfers",
                style: TextStyle(
                    color: Color(0xFF1A1D23),
                    fontWeight: FontWeight.w700,
                    fontSize: 18)),
            Text("Assign Stock to My Branch",
                style: TextStyle(color: AppColor.textHint, fontSize: 11)),
          ],
        ),
        actions: [
          IconButton(
            icon: const AppIcon('ic_refresh', size: 20, color: AppColor.textSecondary),
            tooltip: 'Refresh (F5)',
            onPressed: () => ref.read(stockTransferProvider.notifier).refresh(),
          ),
          const SizedBox(width: 4),
        ],
        bottom: asyncTransfers.when(
          skipLoadingOnReload: true,
          data: (data) {
            return _TransferTabBar(
              controller: _tabController,
              tabs: [
                _TransferTabSpec(
                    iconAsset: 'ic_pending',
                    label: 'Pending  (Ctrl+1)',
                    color: AppColor.warning,
                    count: data.aggFor('pending').count),
                _TransferTabSpec(
                    iconAsset: 'ic_accepted',
                    label: 'Accepted  (Ctrl+2)',
                    color: AppColor.success,
                    count: data.aggFor('accepted').count),
                _TransferTabSpec(
                    iconAsset: 'ic_rejected',
                    label: 'Rejected  (Ctrl+3)',
                    color: AppColor.error,
                    count: data.aggFor('rejected').count),
              ],
            );
          },
          loading: () => null,
          error: (_, __) => null,
        ),
      ),
      body: asyncTransfers.when(
        skipLoadingOnReload: true,
        loading: () => const Center(
            child: CircularProgressIndicator(color: BranchColor.navy)),
        error: (e, _) => _ErrorState(
          message: '$e',
          onRetry: () => ref.read(stockTransferProvider.notifier).refresh(),
        ),
        data: (data) {
          final status = data.status;
          final accent = status == 'pending'
              ? AppColor.warning
              : status == 'accepted'
                  ? AppColor.success
                  : AppColor.error;

          final fresh = _selectedId == null
              ? null
              : data.rows.firstWhereOrNull((t) => t.id == _selectedId);
          final selected = fresh ?? _selectedTransfer;

          return Stack(
            fit: StackFit.expand,
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: _SearchField(
                      controller: _searchController,
                      focusNode:  _searchFocus,
                      onChanged:  _onSearchChanged,
                      onSubmitted: _runSearch,
                      onClear:    _clearSearch,
                    ),
                  ),
                  // Search / page load hote waqt patli si progress line
                  SizedBox(
                    height: 2,
                    child: asyncTransfers.isLoading
                        ? const LinearProgressIndicator(color: BranchColor.navy)
                        : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: context.isMobileWidth ? const SizedBox.shrink() : Text(
                        'Ctrl+1–3 tabs  •  Ctrl+F search  •  F5 refresh  •  ↑↓ select → Enter open  •  '
                        'PgUp/PgDn page  •  Panel: Ctrl+Enter accept, Ctrl+R reject, '
                        'Esc close',
                        style: TextStyle(
                            fontSize: 11, color: AppColor.textSecondary),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _TransferList(
                data:        data,
                cursorId:    _cursorId,
                accentColor: accent,
                emptyIcon:   status == 'pending'
                    ? Icons.schedule_rounded
                    : status == 'accepted'
                        ? Icons.check_circle_outline_rounded
                        : Icons.cancel_outlined,
                emptyTitle: data.query.isNotEmpty
                    ? 'No matching transfers'
                    : status == 'pending'
                    ? 'No pending transfers'
                    : status == 'accepted'
                        ? 'No accepted transfers yet'
                        : 'No rejected transfers',
                emptySubtitle: data.query.isNotEmpty
                    ? 'Nothing in this tab matches "${data.query}"'
                    : status == 'pending'
                    ? 'New stock assignments from the warehouse will show up here'
                    : status == 'accepted'
                        ? 'Transfers you accept get added to your branch stock'
                        : 'Transfers you decline will be listed here',
                onView:  _openTransfer,
                onPage:  (p) =>
                    ref.read(stockTransferProvider.notifier).setPage(p),
                    ),
                  ),
                ],
              ),
              ReportSlideOver(
                open:       _panelOpen && selected != null,
                onClose:    _closePanel,
                title:      selected?.transferNumber ?? 'Transfer',
                width:      520,
                scrollable: false,
                child: selected == null
                    ? const SizedBox.shrink()
                    : StockTransferDetailBody(
                        transfer: selected,
                        onActionDone: _closePanel,
                        shortcutsEnabled: _panelOpen,
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// Search Field
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode             focusNode;
  final ValueChanged<String>  onChanged;
  final ValueChanged<String>  onSubmitted;
  final VoidCallback          onClear;

  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: color),
        );

    return TextField(
      controller:  controller,
      focusNode:   focusNode,
      onChanged:   onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText:
            'Search by transfer #, product name, SKU, barcode or sender  (Ctrl+F)',
        hintStyle: const TextStyle(fontSize: 12.5, color: AppColor.textHint),
        prefixIcon: const Icon(Icons.search_rounded,
            size: 19, color: AppColor.textSecondary),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, size: 17),
                tooltip: 'Clear (Esc)',
                onPressed: onClear,
              ),
        isDense:        true,
        filled:         true,
        fillColor:      Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        enabledBorder:  border(const Color(0xFFE5E7EB)),
        focusedBorder:  border(BranchColor.navy),
      ),
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// Tab Bar — pill segmented control, each tab keeps its own status
// color (matches the badges/cards below) instead of a flat underline.
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _TransferTabSpec {
  final String   iconAsset;
  final String   label;
  final Color    color;
  final int      count;
  const _TransferTabSpec({
    required this.iconAsset,
    required this.label,
    required this.color,
    required this.count,
  });
}

class _TransferTabBar extends StatefulWidget implements PreferredSizeWidget {
  final TabController          controller;
  final List<_TransferTabSpec> tabs;

  const _TransferTabBar({required this.controller, required this.tabs});

  @override
  Size get preferredSize => const Size.fromHeight(62);

  @override
  State<_TransferTabBar> createState() => _TransferTabBarState();
}

class _TransferTabBarState extends State<_TransferTabBar> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTick);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return Container(
      color:   Colors.white,
      height:  62,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color:        AppColor.grey100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: List.generate(widget.tabs.length, (i) {
            final spec     = widget.tabs[i];
            final selected = widget.controller.index == i;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap:    () => widget.controller.animateTo(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve:    Curves.easeOut,
                  margin:   const EdgeInsets.symmetric(horizontal: 2),
                  padding:  const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color:        selected ? spec.color : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    boxShadow: selected
                        ? [
                      BoxShadow(
                        color:      spec.color.withOpacity(0.35),
                        blurRadius: 8,
                        offset:     const Offset(0, 3),
                      ),
                    ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIcon(spec.iconAsset,
                          size:  15,
                          color: selected ? Colors.white : AppColor.textSecondary),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          spec.label,
                          maxLines:  1,
                          overflow:  TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize:   12,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                            color:      selected ? Colors.white : AppColor.textSecondary,
                          ),
                        ),
                      ),
                      if (spec.count > 0) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.white.withOpacity(0.25)
                                : spec.color.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${spec.count}',
                            style: TextStyle(
                              fontSize:   10,
                              fontWeight: FontWeight.w700,
                              color:      selected ? Colors.white : spec.color,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// Inventory-style horizontal summary stat cards
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _SummaryBar extends StatelessWidget {
  final TransferStatusAgg agg;
  final Color accentColor;

  const _SummaryBar({
    required this.agg,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    if (agg.count == 0) return const SizedBox.shrink();

    final items = [
      _SummaryItem(
        iconAsset: 'ic_transfer',
        iconBg: accentColor.withOpacity(0.1),
        iconColor: accentColor,
        value: "${agg.count}",
        label: "Total Transfers",
        valueColor: accentColor,
      ),
      _SummaryItem(
        iconAsset: 'ic_total_quantity',
        iconBg: BranchColor.navy.withOpacity(0.1),
        iconColor: BranchColor.navy,
        value: "${agg.totalUnits}",
        label: "Total Quantity",
      ),
      _SummaryItem(
        iconAsset: 'ic_purchase_price',
        iconBg: AppColor.warning.withOpacity(0.1),
        iconColor: AppColor.warning,
        value: "Rs ${_fmt(agg.totalCost)}",
        label: "Total Purchase Price",
      ),
      _SummaryItem(
        iconAsset: 'ic_sale_price_trend',
        iconBg: AppColor.success.withOpacity(0.1),
        iconColor: AppColor.success,
        value: "Rs ${_fmt(agg.totalSale)}",
        label: "Total Sale Price",
      ),
    ];

    return Container(
      color:   Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        children: [
          // Full-width stat cards — each card grows to fit its full value
          ResponsiveRow(
            spacing: 12,
            children: [for (final item in items) _StatCard(item: item)],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),
        ],
      ),
    );
  }

  String _fmt(double v) {
    // Decimal nahi hai to integer show karo
    if (v % 1 == 0) {
      return v.toInt().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
              (m) => '${m[1]},');
    }
    return v.toStringAsFixed(2).replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (m) => '${m[1]},');
  }
}

class _SummaryItem {
  final String iconAsset;
  final Color iconBg;
  final Color iconColor;
  final String value;
  final String label;
  final Color? valueColor;
  const _SummaryItem({
    required this.iconAsset,
    required this.iconBg,
    required this.iconColor,
    required this.value,
    required this.label,
    this.valueColor,
  });
}

class _StatCard extends StatelessWidget {
  final _SummaryItem item;
  const _StatCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color:        item.iconColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: item.iconColor.withOpacity(0.15)),
      ),
      child: Row(
        children: [
          // Icon box
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: item.iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: AppIcon(item.iconAsset, color: item.iconColor, size: 21),
          ),
          const SizedBox(width: 12),
          // Value + label — FittedBox shrinks the number instead of
          // ellipsis-cutting it, so the full amount is always readable.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit:       BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    item.value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize:      19,
                      fontWeight:    FontWeight.w800,
                      color:         item.valueColor ?? const Color(0xFF1A1D23),
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColor.textHint,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// Transfer List — summary bar + transfer cards (pull-to-refresh)
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _TransferList extends ConsumerWidget {
  final TransferPageData data;
  final Color accentColor;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptySubtitle;
  final void Function(StockTransfer) onView;
  final void Function(int) onPage;
  final String? cursorId;

  const _TransferList({
    required this.data,
    required this.cursorId,
    required this.accentColor,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.onView,
    required this.onPage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transfers = data.rows;
    final agg       = data.aggFor(data.status);

    if (transfers.isEmpty) {
      return RefreshIndicator(
        color: accentColor,
        onRefresh: () => ref.read(stockTransferProvider.notifier).refresh(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.65,
            child: _EmptyState(
              icon:     emptyIcon,
              color:    accentColor,
              title:    emptyTitle,
              subtitle: emptySubtitle,
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: accentColor,
      onRefresh: () => ref.read(stockTransferProvider.notifier).refresh(),
      child: CollapsingColumn(
        children: [
          // ← Inventory-style summary bar at top
          _SummaryBar(agg: agg, accentColor: accentColor),

          // Transfer table
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: ReportTable(
                rowsPerPage: 100000, // server-paged — table khud paginate na kare
                columns: const [
                  ReportColumn('Transfer #', flex: 3),
                  ReportColumn('Date', flex: 2),
                  ReportColumn('From', flex: 3),
                  ReportColumn('Products', flex: 2,
                      align: Alignment.center),
                  ReportColumn('Units', flex: 2,
                      align: Alignment.center),
                  ReportColumn('Purchase', flex: 2,
                      align: Alignment.centerRight),
                  ReportColumn('Sale', flex: 2,
                      align: Alignment.centerRight),
                  ReportColumn('Status', flex: 2,
                      align: Alignment.centerRight),
                ],
                rowCount: transfers.length,
                selectedIndex: () {
                  final i = transfers.indexWhere((t) => t.id == cursorId);
                  return i < 0 ? null : i;
                }(),
                onView: (i) => onView(transfers[i]),
                cellsBuilder: (i) {
                  final t = transfers[i];
                  return [
                    Text(t.transferNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: BranchColor.navy)),
                    Text(_transferDateFmt.format(t.assignedAt),
                        style: const TextStyle(fontSize: 11.5)),
                    Text(t.assignedByName ?? 'Warehouse',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text('${t.items.length}'),
                    Text('${t.totalItems}'),
                    Text('Rs ${t.totalCost.toStringAsFixed(0)}'),
                    Text('Rs ${t.totalSalePrice.toStringAsFixed(0)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColor.success)),
                    Text(
                      t.isPending
                          ? 'Pending'
                          : t.isAccepted
                              ? 'Accepted'
                              : 'Rejected',
                      style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: t.isPending
                              ? AppColor.warning
                              : t.isAccepted
                                  ? AppColor.success
                                  : AppColor.error),
                    ),
                  ];
                },
              ),
            ),
          ),

          // ── Server-side pagination bar ──────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: PaginationBar(
              total:   agg.count,
              page:    data.page,
              perPage: kTransferPageSize,
              onPageChanged: onPage,
            ),
          ),
        ],
      ),
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// Empty State
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final Color    color;
  final String   title;
  final String   subtitle;

  const _EmptyState({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: color.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: color),
          ),
          const SizedBox(height: 16),
          Text(title,
              style: const TextStyle(
                  fontSize:   15,
                  fontWeight: FontWeight.w700,
                  color:      Color(0xFF1A1D23))),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5, color: AppColor.textHint, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// Error State
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class _ErrorState extends StatelessWidget {
  final String       message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColor.error.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.error_outline_rounded,
                  size: 32, color: AppColor.error),
            ),
            const SizedBox(height: 16),
            const Text('Something went wrong',
                style: TextStyle(
                    fontSize:   15,
                    fontWeight: FontWeight.w700,
                    color:      Color(0xFF1A1D23))),
            const SizedBox(height: 6),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, color: AppColor.textHint)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon:  const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: BranchColor.navy,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
