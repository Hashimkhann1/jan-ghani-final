// Updated on 2026-12-27
// =============================================================
// sidebar_widget.dart — WAREHOUSE app shell (Stitch "Improved Sidebar")
//
//   • Default COLLAPSED 72px rail  ⇄  Expanded 248px (chevron button)
//   • Search menu (Ctrl/Cmd + K) — Enter = pehla match kholo
//   • Groups: OVERVIEW · INVENTORY · PURCHASING · FINANCE · ADMIN
//   • Footer: sync status (unsynced count) + user card + logout
//   • Reports: main sidebar chhupa, full-width shell (pehle jaisa)
//   • Dashboard "Needs attention" → dashboardNavRequestProvider se screen
//   • Cash request card har screen ke top-right (pehle jaisa)
//   • Branch Returns (S25): teeno roles; realtime toast "New return from
//     <branch>" + app start par safety net (watcher initState mein)
//   • Shortcuts (S26): Alt + harf → us screen par (branch app jaisa).
//     Global HardwareKeyboard handler — sirf user ke role wale items,
//     dialog / pushed screen khuli ho to kuch nahi
//   • Permissions (S31): har NavItem ka permKey → `<permKey>.view` granted
//     ho to hi dikhta (WarehouseAccessProvider). Role menus ab role
//     defaults (WarehousePermissionCatalog) mein; Manager = sab kuch.
//     Selection label se (permission badle to galat screen na khule)
// =============================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/color/warehouse_color.dart';
import 'package:jan_ghani_final/core/config/app_config.dart';
import 'package:jan_ghani_final/core/widget/app_logo_widget.dart';
import 'package:jan_ghani_final/features/warehouse/assign_stock/presentation/screens/assign_stock_screen.dart';
import 'package:jan_ghani_final/features/warehouse/auth/presentation/provider/auth_provider.dart';
import 'package:jan_ghani_final/features/warehouse/auth/presentation/screens/login_screen.dart';
import 'package:jan_ghani_final/features/warehouse/branch_returns/presentation/provider/branch_returns_provider.dart';
import 'package:jan_ghani_final/features/warehouse/branch_returns/presentation/screens/branch_returns_screen.dart';
import 'package:jan_ghani_final/features/warehouse/category/presentation/screens/all_category_screen.dart';
import 'package:jan_ghani_final/features/warehouse/company/presentation/screens/all_company_screen.dart';
import 'package:jan_ghani_final/features/warehouse/deleted_products/presentation/screens/deleted_products_screen.dart';
import 'package:jan_ghani_final/features/warehouse/employee/presentation/screens/salary_tracking_screen.dart';
import 'package:jan_ghani_final/features/warehouse/inventory_balance/presentation/screens/inventory_balance_screen.dart';
import 'package:jan_ghani_final/features/warehouse/link_stores/presentation/screens/linked_stores_screen.dart';
import 'package:jan_ghani_final/features/warehouse/purchase_invoice/presentation/screens/purchase_order_screen.dart';
import 'package:jan_ghani_final/features/warehouse/supplier/presentation/screens/all_supplier_screen/all_supplier_screen.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_backup/presentation/screens/warehouse_backup_screen.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_cash_requests/data/model/warehouse_cash_request_model.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_cash_requests/presentation/provider/warehouse_cash_requests_provider.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_cash_requests/presentation/widget/cash_request_dialog.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_dashboard/presentation/provider/warehouse_dashboard_provider.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_dashboard/presentation/screens/warehouse_dashboard_screen.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_expense/presentation/screens/warehouse_expense_screen.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_finance/presentation/screens/warehouse_finance_screen/warehouse_finance_screen.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_permissions/domain/warehouse_permission_catalog.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_permissions/presentation/provider/warehouse_permissions_provider.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_permissions/presentation/screens/warehouse_permissions_screen.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_reports/presentation/screens/warehouse_reports_shell.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_stock_inventory/presentation/screen/warehouse_stock_inventory_screen.dart';
import 'package:jan_ghani_final/features/warehouse/warehouse_user/data/model/user_model.dart';
// User screen sidebar se band (23 Nov 2026) — naam / role / password ab
// Permissions screen se. Wapas chahiye to yeh import + _user + _allItems
// wali line uncomment karo.
// import 'package:jan_ghani_final/features/warehouse/warehouse_user/presentation/screens/user_screen.dart';

import 'nav_tile_widget.dart';
import 'sidebar_sync_status_provider.dart';

const _kBg = Color(0xFFF8F8F8);

const double _kExpandedW  = 248;
const double _kCollapsedW = 72;

// Groups (is order mein dikhte hain)
const _gOverview   = 'OVERVIEW';
const _gInventory  = 'INVENTORY';
const _gPurchasing = 'PURCHASING';
const _gFinance    = 'FINANCE';
const _gAdmin      = 'ADMIN';
const _groupOrder  = [_gOverview, _gInventory, _gPurchasing, _gFinance, _gAdmin];

class NavItem {
  final IconData            icon;
  final String              label;
  final Widget              screen;
  final String              group;
  final LogicalKeyboardKey? shortcutKey;   // Alt + ye harf
  /// WarehousePermissionCatalog module key — `<permKey>.view` chahiye
  final String              permKey;

  const NavItem({
    required this.icon,
    required this.label,
    required this.screen,
    required this.permKey,
    this.group = _gOverview,
    this.shortcutKey,
  });

  /// "Alt S" — chip / tooltip ke liye
  String? get shortcutLabel =>
      shortcutKey == null ? null : 'Alt ${shortcutKey!.keyLabel.toUpperCase()}';
}

class SideBar extends ConsumerStatefulWidget {
  const SideBar({super.key});

  @override
  ConsumerState<SideBar> createState() => _SideBarState();
}

class _SideBarState extends ConsumerState<SideBar> {
  String? _selectedLabel;   // null = home (pehla non-Reports item)
  bool _collapsed = true;   // default band (rail)
  String _query   = '';

  final _searchCtrl  = TextEditingController();
  final _searchFocus = FocusNode();
  Timer? _syncTimer;

  // ── Screens (ek hi instance) ───────────────────────────────
  // shortcutKey = Alt + harf (har harf alag; S/C takraav: Supplier=V,
  // Salary=Y, Company=M, Backup=K, Permissions=G, Deleted Products=T/trash)
  // permKey = WarehousePermissionCatalog module (`<permKey>.view`)
  static const _dashboard = NavItem(icon: Icons.dashboard_outlined, label: 'Dashboard',
      screen: WarehouseDashboardScreen(), group: _gOverview,
      permKey: WarehousePermissionCatalog.dashboard,
      shortcutKey: LogicalKeyboardKey.keyD);
  static const _reports   = NavItem(icon: Icons.bar_chart_rounded, label: 'Reports',
      screen: SizedBox.shrink(), group: _gOverview,
      permKey: WarehousePermissionCatalog.reports,
      shortcutKey: LogicalKeyboardKey.keyR);
  static const _stock     = NavItem(icon: Icons.inventory_2_outlined, label: 'Stock',
      screen: WarehouseStockInventoryScreen(), group: _gInventory,
      permKey: WarehousePermissionCatalog.stock,
      shortcutKey: LogicalKeyboardKey.keyS);
  static const _assign    = NavItem(icon: Icons.move_to_inbox_outlined, label: 'Assign Stock',
      screen: AssignStockScreen(), group: _gInventory,
      permKey: WarehousePermissionCatalog.assignStock,
      shortcutKey: LogicalKeyboardKey.keyA);
  static const _returns   = NavItem(icon: Icons.assignment_return_outlined, label: 'Branch Returns',
      screen: BranchReturnsScreen(), group: _gInventory,
      permKey: WarehousePermissionCatalog.branchReturns,
      shortcutKey: LogicalKeyboardKey.keyB);
  static const _balance   = NavItem(icon: Icons.rule_folder_outlined, label: 'Inventory Balance',
      screen: InventoryBalanceScreen(), group: _gInventory,
      permKey: WarehousePermissionCatalog.inventoryBalance,
      shortcutKey: LogicalKeyboardKey.keyI);
  static const _category  = NavItem(icon: Icons.category_outlined, label: 'Category',
      screen: AllCategoryScreen(), group: _gInventory,
      permKey: WarehousePermissionCatalog.category,
      shortcutKey: LogicalKeyboardKey.keyC);
  static const _company   = NavItem(icon: Icons.business_outlined, label: 'Company',
      screen: AllCompanyScreen(), group: _gInventory,
      permKey: WarehousePermissionCatalog.company,
      shortcutKey: LogicalKeyboardKey.keyM);
  // S37: access sirf Owner de sakta hai (kisi role ke default mein nahi)
  static const _deleted   = NavItem(icon: Icons.auto_delete_outlined, label: 'Deleted Products',
      screen: DeletedProductsScreen(), group: _gInventory,
      permKey: WarehousePermissionCatalog.deletedProducts,
      shortcutKey: LogicalKeyboardKey.keyT);
  static const _po        = NavItem(icon: Icons.receipt_long_outlined, label: 'Purchase Order',
      screen: PurchaseOrderScreen(), group: _gPurchasing,
      permKey: WarehousePermissionCatalog.purchaseOrder,
      shortcutKey: LogicalKeyboardKey.keyP);
  static const _supplier  = NavItem(icon: Icons.local_shipping_outlined, label: 'Supplier',
      screen: AllSupplierScreen(), group: _gPurchasing,
      permKey: WarehousePermissionCatalog.supplier,
      shortcutKey: LogicalKeyboardKey.keyV);
  static const _finance   = NavItem(icon: Icons.account_balance_wallet_outlined, label: 'Finance',
      screen: WarehouseFinanceScreen(), group: _gFinance,
      permKey: WarehousePermissionCatalog.finance,
      shortcutKey: LogicalKeyboardKey.keyF);
  static const _expense   = NavItem(icon: Icons.money_off_outlined, label: 'Expense',
      screen: WarehouseExpenseScreen(), group: _gFinance,
      permKey: WarehousePermissionCatalog.expense,
      shortcutKey: LogicalKeyboardKey.keyE);
  static const _salary    = NavItem(icon: Icons.badge_outlined, label: 'Salary',
      screen: SalaryTrackingScreen(), group: _gFinance,
      permKey: WarehousePermissionCatalog.salary,
      shortcutKey: LogicalKeyboardKey.keyY);
  // static const _user      = NavItem(icon: Icons.person_outline, label: 'User',
  //     screen: AllUserScreen(), group: _gAdmin,
  //     permKey: WarehousePermissionCatalog.users,
  //     shortcutKey: LogicalKeyboardKey.keyU);
  static const _permissions = NavItem(icon: Icons.verified_user_outlined, label: 'Permissions',
      screen: WarehousePermissionsScreen(), group: _gAdmin,
      permKey: WarehousePermissionCatalog.permissions,
      shortcutKey: LogicalKeyboardKey.keyG);
  static const _backup    = NavItem(icon: Icons.backup_outlined, label: 'Backup',
      screen: WarehouseBackupScreen(), group: _gAdmin,
      permKey: WarehousePermissionCatalog.backup,
      shortcutKey: LogicalKeyboardKey.keyK);
  late final NavItem _linkStores = NavItem(icon: Icons.store_outlined, label: 'Link Stores',
      screen: LinkedStoresScreen(warehouseId: AppConfig.warehouseId), group: _gAdmin,
      permKey: WarehousePermissionCatalog.linkStores,
      shortcutKey: LogicalKeyboardKey.keyL);

  // ── Saare items (group order mein) — user ko sirf granted ─
  // (S31 se pehle role-wise 3 lists thin; ab wahi menus role defaults
  //  ke zariye — WarehousePermissionCatalog.defaultsForRole)
  late final List<NavItem> _allItems = [
    _dashboard, _reports,
    _stock, _assign, _returns, _balance, _category, _company, _deleted,
    _po, _supplier,
    _finance, _expense, _salary,
    _linkStores, /* _user, */ _permissions, _backup,
  ];

  List<NavItem> _visibleItems(WarehouseAccess access) =>
      _allItems.where((it) => access.canView(it.permKey)).toList();

  // Login ke baad / Reports se wapsi par — pehla item jo Reports nahi
  int _homeIndex(List<NavItem> items) {
    final i = items.indexWhere((it) => it.label != 'Reports');
    return i < 0 ? 0 : i;
  }

  @override
  void initState() {
    super.initState();
    // Sync status har minute taaza
    _syncTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted) ref.invalidate(sidebarSyncStatusProvider);
    });
    // Branch returns: realtime (naya return → toast) + safety net
    ref.read(branchReturnsWatcherProvider);
    // Alt + harf → screen (focus kahin bhi ho)
    HardwareKeyboard.instance.addHandler(_onKey);
    // User ke saved permissions (sidebar + buttons) — S31
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(warehousePermissionsProvider.notifier).load(force: true);
    });
  }

  // ── Keyboard shortcuts: Alt + harf ─────────────────────────
  OverlayEntry? _shortcutPill;
  Timer?        _shortcutPillTimer;

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) return false;
    final kb = HardwareKeyboard.instance;
    // Sirf Alt (Windows AltGr = Ctrl+Alt → ignore; Cmd/Shift ke saath bhi nahi)
    if (!kb.isAltPressed ||
        kb.isControlPressed || kb.isMetaPressed || kb.isShiftPressed) {
      return false;
    }
    // Dialog ya upar push hui screen (jaise New Purchase Invoice) khuli ho
    // → kuch nahi (peeche screen badalne se adhoora form gum ho jata)
    if (ModalRoute.of(context)?.isCurrent != true) return false;

    final items = _visibleItems(ref.read(warehouseAccessProvider));
    final i = items.indexWhere((it) => it.shortcutKey == event.logicalKey);
    if (i < 0) return false;   // access nahi / harf kisi ka nahi

    _select(i);
    _showShortcutPill(items[i].label);
    return true;                // event yahin khatam (Mac par ß wagaira nahi likhta)
  }

  void _showShortcutPill(String label) {
    _shortcutPillTimer?.cancel();
    _shortcutPill?.remove();
    _shortcutPill = null;
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    _shortcutPill = OverlayEntry(
      builder: (_) => Positioned(
        bottom: 24, left: 0, right: 0,
        child: IgnorePointer(
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color:        WarehouseAppColor.grey900.withOpacity(0.88),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.keyboard_alt_outlined,
                        size: 15, color: Colors.white70),
                    const SizedBox(width: 8),
                    Text('$label khul raha hai',
                        style: const TextStyle(
                            color: WarehouseAppColor.white, fontSize: 13,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_shortcutPill!);
    _shortcutPillTimer = Timer(const Duration(milliseconds: 1000), () {
      _shortcutPill?.remove();
      _shortcutPill = null;
    });
  }

  // Naya branch return aaya → right-bottom toast + "Dekhein"
  void _showReturnToast(BranchReturnNotice n, List<NavItem> items) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final width = MediaQuery.of(context).size.width;
    final i = items.indexWhere((it) => it.label == 'Branch Returns');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: WarehouseAppColor.primary,
        margin: EdgeInsets.only(
            left: width > 460 ? width - 440 : 16, right: 20, bottom: 20),
        duration: const Duration(seconds: 8),
        content: Text(
          'New return from ${n.storeName}'
          '${n.returnNumber.isEmpty ? '' : ' (${n.returnNumber})'}',
          style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.w600,
              color: WarehouseAppColor.white),
        ),
        action: i < 0
            ? null
            : SnackBarAction(
                label: 'Dekhein',
                textColor: WarehouseAppColor.white,
                onPressed: () { if (mounted) _select(i); },
              ),
      ));
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _shortcutPillTimer?.cancel();
    _shortcutPill?.remove();
    _syncTimer?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _select(int i) {
    final items = _visibleItems(ref.read(warehouseAccessProvider));
    if (i < 0 || i >= items.length) return;
    setState(() {
      _selectedLabel = items[i].label;
      _query = '';
      _searchCtrl.clear();
    });
    _searchFocus.unfocus();
  }

  void _focusSearch() {
    if (_collapsed) setState(() => _collapsed = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
      );
    }
  }

  // Accountant se aayi pending cash request → warehouse ki KISI bhi screen ke
  // top-right corner par non-blocking card (user peeche navigate kar sakta hai).
  // Dedicated Cash Requests screen par suppress (wahan pehle se cards hain).
  Widget _wrapWithCashCard(Widget child) {
    final async = ref.watch(pendingCashRequestsProvider);
    final onCashScreen = ref.watch(cashRequestsScreenActiveProvider);
    final list = async.valueOrNull ?? const <WarehouseCashRequestModel>[];
    // S31: card sirf unhein jo cash request accept/reject kar sakte hain
    final canCash = ref.watch(warehouseAccessProvider)
        .can('${WarehousePermissionCatalog.cashRequest}.approve');
    final req = (list.isEmpty || onCashScreen || !canCash) ? null : list.first;

    return Stack(
      children: [
        child,
        if (req != null)
          Positioned(
            top: 16,
            right: 16,
            child: SizedBox(
              width: 380,
              child: CashRequestCard(
                key: ValueKey(req.id),
                request: req,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user   = ref.watch(authProvider).user;
    final access = ref.watch(warehouseAccessProvider);
    final items  = _visibleItems(access);

    // Dashboard ke "Needs attention" tiles / links → us label wali screen
    ref.listen<String?>(dashboardNavRequestProvider, (_, label) {
      if (label == null) return;
      final i = items.indexWhere((it) => it.label == label);
      if (i >= 0) _select(i);
      ref.read(dashboardNavRequestProvider.notifier).state = null;
    });

    ref.listen<BranchReturnNotice?>(branchReturnNoticeProvider, (_, n) {
      if (n != null) _showReturnToast(n, items);
    });

    // Sync status (Reports par bhi watch — provider zinda rahe)
    final sync = ref.watch(sidebarSyncStatusProvider).valueOrNull;

    // Koi screen granted nahi → khaali-access screen (logout ke saath)
    if (items.isEmpty) {
      return _wrapWithCashCard(Scaffold(
        backgroundColor: _kBg,
        body: _NoAccessView(
          userName: user?.fullName ?? '',
          onLogout: _logout,
        ),
      ));
    }

    final sel         = items.indexWhere((it) => it.label == _selectedLabel);
    final current     = sel < 0 ? _homeIndex(items) : sel;
    final currentItem = items[current];

    // Reports screen: no main sidebar — full width shell
    if (currentItem.label == 'Reports') {
      return _wrapWithCashCard(Scaffold(
        backgroundColor: _kBg,
        body: WarehouseReportsShell(
          onBack: () => setState(() => _selectedLabel = null),
        ),
      ));
    }

    final target = _collapsed ? _kCollapsedW : _kExpandedW;

    // Normal layout: sidebar + content
    return _wrapWithCashCard(Scaffold(
      backgroundColor: _kBg,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, control: true): _focusSearch,
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true):    _focusSearch,
        },
        child: Focus(
          autofocus: true,
          child: Row(
            children: [
              // Animated width — OverflowBox + SizedBox + Clip.hardEdge
              // (animation ke dauran overflow errors se bachne ka pattern)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                width: target,
                clipBehavior: Clip.hardEdge,
                decoration: const BoxDecoration(
                  color:  WarehouseAppColor.surface,
                  border: Border(right: BorderSide(color: WarehouseAppColor.grey200)),
                ),
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth:  target,
                  maxWidth:  target,
                  child: SizedBox(
                    width: target,
                    child: _collapsed
                        ? _buildRail(items, current, sync, user)
                        : _buildPanel(items, current, sync, user),
                  ),
                ),
              ),
              Expanded(child: currentItem.screen),
            ],
          ),
        ),
      ),
    ));
  }

  // ═════════════════════════════════════════════════════════
  // EXPANDED PANEL (248px)
  // ═════════════════════════════════════════════════════════
  Widget _buildPanel(List<NavItem> items, int current,
      SidebarSyncStatus? sync, UserModel? user) {
    final q = _query.trim().toLowerCase();

    final children = <Widget>[];
    for (final g in _groupOrder) {
      final inGroup = <int>[
        for (var i = 0; i < items.length; i++)
          if (items[i].group == g &&
              (q.isEmpty || items[i].label.toLowerCase().contains(q))) i,
      ];
      if (inGroup.isEmpty) continue;
      children.add(Padding(
        padding: EdgeInsets.fromLTRB(12, children.isEmpty ? 4 : 16, 12, 6),
        child: Text(g,
            style: const TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700,
              color: WarehouseAppColor.textSecondary, letterSpacing: 0.8,
            )),
      ));
      for (final i in inGroup) {
        children.add(NavTile(
          item:     items[i],
          selected: i == current,
          onTap:    () => _select(i),
        ));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Header ──────────────────────────────────────────
        Container(
          height: 64,
          padding: const EdgeInsets.only(left: 16, right: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: WarehouseAppColor.grey200)),
          ),
          child: Row(
            children: [
              const AppLogo(size: 40, radius: 10),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Jan Ghani',
                        style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700,
                          color: WarehouseAppColor.textPrimary,
                        )),
                    Text(
                      AppConfig.warehouseCode.isEmpty
                          ? 'Warehouse'
                          : 'Warehouse · ${AppConfig.warehouseCode}',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: WarehouseAppColor.textSecondary),
                    ),
                  ],
                ),
              ),
              _IconBtn(
                icon:    Icons.chevron_left_rounded,
                tooltip: 'Collapse',
                onTap:   () => setState(() => _collapsed = true),
              ),
            ],
          ),
        ),

        // ── Search ──────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
          child: SizedBox(
            height: 38,
            child: TextField(
              controller: _searchCtrl,
              focusNode:  _searchFocus,
              onChanged:  (v) => setState(() => _query = v),
              onSubmitted: (_) {
                // Enter → pehla match kholo
                final qq = _query.trim().toLowerCase();
                if (qq.isEmpty) return;
                final i = items.indexWhere(
                    (it) => it.label.toLowerCase().contains(qq));
                if (i >= 0) _select(i);
              },
              style: const TextStyle(fontSize: 13, color: WarehouseAppColor.textPrimary),
              decoration: InputDecoration(
                hintText:  'Search menu…',
                hintStyle: const TextStyle(fontSize: 13, color: WarehouseAppColor.textSecondary),
                prefixIcon: const Icon(Icons.search_rounded,
                    size: 18, color: WarehouseAppColor.textSecondary),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16),
                        onPressed: () => setState(() {
                          _query = '';
                          _searchCtrl.clear();
                        }),
                      )
                    : const Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: _KeyHint(text: 'Ctrl K'),
                      ),
                suffixIconConstraints:
                    const BoxConstraints(minWidth: 0, minHeight: 0),
                filled:         true,
                fillColor:      WarehouseAppColor.grey100,
                isDense:        true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide:   BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: WarehouseAppColor.primary, width: 1.2),
                ),
              ),
            ),
          ),
        ),

        // ── Menu ────────────────────────────────────────────
        Expanded(
          child: children.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Koi menu nahi mila',
                      style: TextStyle(fontSize: 13, color: WarehouseAppColor.textSecondary)),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: children,
                ),
        ),

        // ── Footer: sync + user ─────────────────────────────
        Container(
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: WarehouseAppColor.grey200)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SyncStatus(
                sync:      sync,
                onRefresh: () => ref.invalidate(sidebarSyncStatusProvider),
              ),
              const SizedBox(height: 10),
              _UserCard(user: user, onLogout: _logout),
            ],
          ),
        ),
      ],
    );
  }

  // ═════════════════════════════════════════════════════════
  // COLLAPSED RAIL (72px)
  // ═════════════════════════════════════════════════════════
  Widget _buildRail(List<NavItem> items, int current,
      SidebarSyncStatus? sync, UserModel? user) {
    final children = <Widget>[];
    for (final g in _groupOrder) {
      final inGroup = [
        for (var i = 0; i < items.length; i++) if (items[i].group == g) i,
      ];
      if (inGroup.isEmpty) continue;
      if (children.isNotEmpty) {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          child: Divider(height: 1, color: WarehouseAppColor.grey200),
        ));
      }
      for (final i in inGroup) {
        children.add(NavTile(
          item:      items[i],
          selected:  i == current,
          collapsed: true,
          onTap:     () => _select(i),
        ));
      }
    }

    final unsynced = sync?.unsynced ?? 0;

    return Column(
      children: [
        Container(
          height: 64,
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: WarehouseAppColor.grey200)),
          ),
          alignment: Alignment.center,
          child: const AppLogo(size: 40, radius: 10),
        ),
        const SizedBox(height: 8),
        _IconBtn(
          icon:    Icons.chevron_right_rounded,
          tooltip: 'Expand (Ctrl K = search)',
          onTap:   () => setState(() => _collapsed = false),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            children: children,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: WarehouseAppColor.grey200)),
          ),
          child: Column(
            children: [
              Tooltip(
                message: sync == null
                    ? 'Sync status maloom nahi'
                    : unsynced == 0 ? 'Synced' : '$unsynced unsynced',
                child: Container(
                  width: 10, height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: sync == null
                        ? WarehouseAppColor.grey400
                        : unsynced == 0 ? WarehouseAppColor.success : WarehouseAppColor.error,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              PopupMenuButton<String>(
                tooltip: user?.fullName ?? '',
                offset: const Offset(60, -40),
                onSelected: (v) { if (v == 'logout') _logout(); },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'logout',
                    child: Row(children: [
                      Icon(Icons.logout_rounded, size: 18, color: WarehouseAppColor.error),
                      SizedBox(width: 10),
                      Text('Logout'),
                    ]),
                  ),
                ],
                child: _Avatar(name: user?.fullName ?? ''),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// SMALL PARTS
// ─────────────────────────────────────────────────────────────
class _IconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _IconBtn({required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 32, height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: WarehouseAppColor.grey200),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 18, color: WarehouseAppColor.textSecondary),
        ),
      ),
    );
  }
}

class _KeyHint extends StatelessWidget {
  final String text;
  const _KeyHint({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color:        WarehouseAppColor.surface,
        borderRadius: BorderRadius.circular(5),
        border:       Border.all(color: WarehouseAppColor.grey300),
      ),
      child: Text(text,
          style: const TextStyle(
              fontSize: 10, fontWeight: FontWeight.w600,
              color: WarehouseAppColor.textSecondary)),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String name;
  const _Avatar({required this.name});

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36, height: 36,
      decoration: BoxDecoration(
        shape:  BoxShape.circle,
        color:  WarehouseAppColor.primary.withOpacity(0.10),
        border: Border.all(color: WarehouseAppColor.primary.withOpacity(0.25)),
      ),
      alignment: Alignment.center,
      child: Text(_initials,
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.w700,
              color: WarehouseAppColor.primary)),
    );
  }
}

class _SyncStatus extends StatelessWidget {
  final SidebarSyncStatus? sync;
  final VoidCallback onRefresh;
  const _SyncStatus({required this.sync, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final b       = sync;
    final unknown = b == null;
    final ok      = !unknown && b.unsynced == 0;

    final color = unknown ? WarehouseAppColor.textSecondary
                : ok      ? WarehouseAppColor.success : WarehouseAppColor.error;
    final bg    = unknown ? WarehouseAppColor.grey100
                : ok      ? WarehouseAppColor.successLight : WarehouseAppColor.errorLight;

    String ago() {
      final m = DateTime.now().difference(b!.checkedAt).inMinutes;
      return m < 1 ? 'abhi' : '${m}m ago';
    }

    final text = unknown
        ? 'Sync status maloom nahi'
        : ok ? 'Synced · ${ago()}' : '${b.unsynced} unsynced · ${ago()}';

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color:        bg,
        borderRadius: BorderRadius.circular(10),
        border:       Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Container(width: 8, height: 8,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: color)),
          ),
          Tooltip(
            message: 'Dobara check karo',
            child: InkWell(
              onTap: onRefresh,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.refresh_rounded, size: 16, color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  final UserModel?   user;
  final VoidCallback onLogout;
  const _UserCard({required this.user, required this.onLogout});

  static String _roleLabel(String? r) {
    switch (r) {
      case 'warehouse_manager': return 'Manager';
      case 'warehouse_owner':   return 'Owner';
      case 'warehouse_staff':   return 'Staff';
      case 'data_entry':        return 'Data Entry';
      default:                  return r ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = user?.fullName ?? '';
    final role = _roleLabel(user?.role);
    final code = AppConfig.warehouseCode;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border:       Border.all(color: WarehouseAppColor.grey200),
      ),
      child: Row(
        children: [
          _Avatar(name: name),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name.isEmpty ? 'User' : name,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600,
                        color: WarehouseAppColor.textPrimary)),
                Text(code.isEmpty ? role : '$role · $code',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, color: WarehouseAppColor.textSecondary)),
              ],
            ),
          ),
          Tooltip(
            message: 'Logout',
            child: InkWell(
              onTap: onLogout,
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.logout_rounded,
                    size: 18, color: WarehouseAppColor.error),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════
// S31: user ke paas koi screen ka access nahi
// ═════════════════════════════════════════════════════════════
class _NoAccessView extends StatelessWidget {
  final String       userName;
  final VoidCallback onLogout;
  const _NoAccessView({required this.userName, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color:        WarehouseAppColor.surface,
          borderRadius: BorderRadius.circular(16),
          border:       Border.all(color: WarehouseAppColor.grey200),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: WarehouseAppColor.warningLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_outline_rounded,
                  size: 30, color: WarehouseAppColor.warningDark),
            ),
            const SizedBox(height: 14),
            Text(userName.isEmpty ? 'Koi access nahi' : '$userName — koi access nahi',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700,
                    color: WarehouseAppColor.textPrimary)),
            const SizedBox(height: 6),
            const Text(
              'Aap ko abhi kisi screen ki permission nahi di gayi. '
              'Manager se Permissions screen par access lein.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.4,
                  color: WarehouseAppColor.textSecondary),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: onLogout,
              style: OutlinedButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                foregroundColor: WarehouseAppColor.error,
                side: const BorderSide(color: WarehouseAppColor.error),
              ),
              icon: const Icon(Icons.logout_rounded, size: 16),
              label: const Text('Logout'),
            ),
          ],
        ),
      ),
    );
  }
}
