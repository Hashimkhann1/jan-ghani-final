<!-- Updated on 2026-12-27 -->

# Jan Ghani POS — Project Context

## Overview
Flutter desktop POS (Point of Sale) system. Currently sirf **Warehouse module** develop ho raha hai. App macOS/Windows desktop per run karta hai. Teen features hain: **Warehouse**, **Branch (Store)**, aur **Accountant** — lekin abhi sirf **Warehouse per kaam kar rahe hain**, baaki koo bilkul touch nahi karna.

---

## Tech Stack

| | |
|---|---|
| **Framework** | Flutter (Desktop — macOS/Windows) |
| **State Management** | Riverpod (`flutter_riverpod: ^2.6.1`) — sirf `StateNotifierProvider` aur `Provider` use hote hain |
| **Local DB** | PostgreSQL via `postgres: ^3.5.9` — seedha local postgres se connect |
| **Remote DB** | Supabase (`supabase_flutter: ^2.12.4`) — local se sync hota hai |
| **Charts** | `fl_chart: ^1.2.0` |
| **PDF/Print** | `pdf`, `printing` |
| **Config** | `assets/json/config.json` se load hota hai `AppConfig` class ke through |

---

## App Configuration (`AppConfig`)
```dart
AppConfig.warehouseId   // current warehouse UUID
AppConfig.warehouseName // warehouse display name
AppConfig.warehouseCode
AppConfig.dbHost / dbPort / dbName / dbUser / dbPassword
AppConfig.appMode       // 'warehouse' ya 'store'
```

---

## Database
- **Local**: PostgreSQL (direct connection via `postgres` package, `DatabaseService.getConnection()` — async)
- **Remote**: Supabase (sync service chalti hai background mein)
- **Schema location**: `/Users/hashimkhan/Desktop/janghani pos resourses/db releated/schema v3/zero_start_schema/warehouse_zero_start_schema_v3.11.sql` (v3.11 = Session 15)

### Key Tables (Warehouse)
| Table | Description |
|---|---|
| `warehouse_products` | Products (barcode `text[]`, sku, prices, stock levels) |
| `warehouse_inventory` | Stock quantities per product (qty, reserved_quantity) |
| `warehouse_stock_movements` | Movement log (purchase_in, transfer_out, return_in, **return_out**, adjustment, opening) |
| `warehouse_categories` | Product categories |
| `purchase_orders` | POs (status: draft/ordered/partial/received/cancelled; **`po_type`: purchase/return**) |
| `purchase_order_items` | PO line items |
| `suppliers` | Suppliers (outstanding_balance auto-updated via trigger) |
| `supplier_ledger` | Supplier payment ledger (entry_type: opening/purchase/payment/return/adjustment/**payment_reversal** ← S15; `reversal_of` → reversed payment id) |
| `stock_transfers` | Stock sent to stores (status: pending/accepted) |
| `stock_transfer_items` | Transfer line items |
| `linked_stores` | Stores linked to this warehouse |
| `warehouse_cash_transactions` | Cash entries (cash_in, purchase, supplier_payment, expense, **salary** ← Session 7, **supplier_payment_reversal** ← S15 = cash wapas) |
| `warehouse_companies` | ⭐ Session 7 — Product companies (name-only master); `warehouse_products.company_id` FK |
| `warehouse_employees` | ⭐ Session 7 — Employees (name, phone, address, monthly_salary, max_advance_percent) |
| `warehouse_salary_payments` | ⭐ Session 7 — Salary/advance payments (payment_type salary/advance, salary_month, cash_transaction_id link) |
| `warehouse_finance` | Cash in hand (auto-updated via trigger) |
| `warehouse_expenses` | Expense records |
| `warehouse_users` | Users (roles: warehouse_owner, warehouse_manager, warehouse_staff, data_entry) |

### Key DB Views
- `v_reorder_needed` — products below reorder point
- `v_supplier_balances` — supplier outstanding balances
- `v_daily_summary` — today's cash summary
- `v_warehouse_stock` — stock with available quantity

### Reports — Supabase READ-ONLY objects (Session 3, web support ke liye)
> Sirf Supabase par (web fetch ke liye). Local schema unchanged. Table/data ko touch nahi karte.
- **Views:** `warehouse_inventory_summary_v` (per-warehouse: total/low/out/reorder counts + purchase/selling value), `warehouse_inventory_category_v` (per-warehouse, per-category value + count)
- **RPC functions (7):** `purchase_report_summary`, `purchase_report_status_dist`, `purchase_report_top_suppliers`, `purchase_report_monthly_trend`, `purchase_report_supplier_completion`, `purchase_report_recent_pos`, `purchase_report_pending_pos` — params `(p_wid, p_from, p_to[, p_limit])`, `LANGUAGE sql STABLE`

---

## Project Structure

```
lib/
├── core/
│   ├── color/app_color.dart          ← AppColor class (branch / accountant / baaki app)
│   ├── color/warehouse_color.dart    ← ⭐ S21 WarehouseAppColor — SIRF warehouse feature + warehouse sidebar
│   ├── config/app_config.dart        ← AppConfig (loads config.json)
│   ├── extension/app_extention.dart  ← Extensions (pkrFormat, timeAgo, etc.)
│   ├── service/
│   │   ├── database_service/         ← DatabaseService.connection (postgres)
│   │   ├── stock_assign_services/    ← stock transfer sync
│   │   └── warehouse_supabase_sync_service/
│   └── widget/
│       └── sidebar/
│           ├── sidebar_widget.dart              ← Warehouse sidebar (S17: grouped, collapsible 72⇄248)
│           ├── nav_tile_widget.dart             ← menu item (expanded / collapsed)
│           ├── sidebar_sync_status_provider.dart ← S17: footer sync status (v_unsynced)
│           └── branch_sidebar_widget.dart
│
└── features/
    ├── warehouse/                    ← HUM SIRF YAHAN KAM KARTE HAIN
    │   ├── auth/                     ← Login, AuthProvider
    │   ├── branch_returns/           ← ⭐ S25 — Branch se wapas aaya stock (Accept/Reject)
    │   ├── category/                 ← Product categories CRUD
    │   ├── deleted_products/         ← ⭐ S37 — Delete hue products ki list + detail + Recover (access sirf Owner deta hai)
    │   ├── assign_stock/             ← Stock assign to stores
    │   │   ├── data/datasources/
    │   │   │   ├── assign_stock_local_datasource.dart
    │   │   │   └── assign_stock_remote_datasource.dart
    │   │   └── presentation/providers/
    │   │       ├── assign_stock_provider.dart   ← cart state
    │   │       └── assign_stock_report_provider.dart  ← transferReportProvider
    │   ├── link_stores/              ← Link stores to warehouse
    │   │   ├── inventory/            ← Store-side inventory view (data + presentation)
    │   │   └── store_detail/presentation/screens/store_detail_shell.dart
    │   ├── purchase_invoice/         ← Purchase Orders
    │   ├── supplier/                 ← Supplier management + ledger
    │   ├── warehouse_cash_requests/
    │   ├── warehouse_dashboard/      ← Dashboard v2 (S17 — Stitch design)
    │   │   ├── data/warehouse_dashboard_remote_datasource.dart  ← summary/trend/dues/low stock/movements
    │   │   ├── domain/warehouse_dashboard_models.dart           ← DashboardPeriod, DashboardSummary…
    │   │   └── presentation/
    │   │       ├── provider/warehouse_dashboard_provider.dart   ← + dashboardNavRequestProvider
    │   │       ├── screens/warehouse_dashboard_screen.dart
    │   │       └── widgets/
    │   │           ├── dashboard_v2/dashboard_v2_widgets.dart   ← dashboard ke cards/chart
    │   │           └── warehouse_dashboard_widgets/warehouse_dashboard_widgets.dart ← DashStatCard, SectionCard (REPORTS use karti hain)
    │   ├── warehouse_expense/        ← Expenses
    │   ├── warehouse_finance/        ← Finance / Cash in hand
    │   ├── warehouse_stock_inventory/ ← Products + stock management
    │   │   └── presentation/provider/product_provider.dart  ← productProvider (ProductState)
    │   ├── warehouse_user/           ← User management
    │   ├── warehouse_permissions/    ← ⭐ S31 — user-wise permissions (catalog · local datasource · provider · screen)
    │   ├── company/                  ← ⭐ Session 7 — Product companies (Category ka FULL mirror: model/datasource/repo/usecases/provider/screen/dialog)
    │   ├── employee/                 ← ⭐ Session 7 — Employees + Salary tracking
    │   │   ├── domain/  (employee_model, salary_payment_model, employee_month_status)
    │   │   ├── data/employee_repository.dart   ← CRUD + paySalary + monthly status (Expense-repo pattern, singleton)
    │   │   └── presentation/
    │   │       ├── provider/ (employee_provider, salary_provider)
    │   │       ├── screens/  (salary_tracking_screen ← MAIN sidebar target, employees_screen)
    │   │       └── widgets/  (add_employee_dialog, pay_salary_dialog, employee_history_dialog)
    │   └── warehouse_reports/        ← *** NAYA FEATURE (humne banaya) ***
    │       ├── presentation/screens/
    │       │   └── warehouse_reports_shell.dart        ← Reports shell (drawer + routing)
    │       ├── overview/presentation/screens/
    │       │   └── reports_overview_screen.dart        ← Dashboard tab (sab reports ka overview + onOpenReport tap)
    │       ├── inventory/
    │       │   ├── data/datasources/inventory_report_remote_datasource.dart  ← WEB (Supabase views)
    │       │   └── presentation/
    │       │       ├── providers/inventory_report_provider.dart   ← kIsWeb branch + reportsWarehouseIdProvider
    │       │       └── screens/inventory_report_screen.dart
    │       ├── supplier/
    │       │   ├── data/datasources/
    │       │   │   ├── supplier_report_models.dart            ← models (shared)
    │       │   │   ├── supplier_report_source.dart            ← interface (local+remote follow)
    │       │   │   ├── supplier_report_local_datasource.dart  ← local postgres
    │       │   │   └── supplier_report_remote_datasource.dart ← WEB (raw fetch + Dart compute)
    │       │   └── presentation/
    │       │       ├── providers/supplier_report_provider.dart
    │       │       └── screens/supplier_report_screen.dart
    │       ├── purchase/
    │       │   ├── data/datasources/
    │       │   │   ├── purchase_report_models.dart
    │       │   │   ├── purchase_report_source.dart
    │       │   │   ├── purchase_report_local_datasource.dart
    │       │   │   └── purchase_report_remote_datasource.dart ← WEB (Supabase RPC functions)
    │       │   └── presentation/
    │       │       ├── providers/purchase_report_provider.dart
    │       │       └── screens/purchase_report_screen.dart
    │       └── cash_flow/
    │           ├── data/datasources/
    │           │   ├── cash_flow_report_models.dart
    │           │   ├── cash_flow_report_source.dart
    │           │   ├── cash_flow_report_local_datasource.dart
    │           │   └── cash_flow_report_remote_datasource.dart ← WEB (raw fetch + Dart compute)
    │           └── presentation/
    │               ├── providers/cash_flow_report_provider.dart
    │               └── screens/cash_flow_report_screen.dart
    │
    ├── accountant/                   ← TOUCH NAHI KARNA
    └── branch/                       ← TOUCH NAHI KARNA
```

---

## Core Colors (`WarehouseAppColor` — warehouse ke liye, S21)
> ⚠️ Warehouse code (`lib/features/warehouse/` + `core/widget/sidebar/sidebar_widget.dart` + `nav_tile_widget.dart`) **`WarehouseAppColor`** (`core/color/warehouse_color.dart`) use karta hai — `AppColor` NAHI. `AppColor` (`app_color.dart`, primary brand red `#ED0015`) branch/accountant ke liye hai, use warehouse mein mat lagao. Neeche ke naam dono class mein same hain.
```dart
WarehouseAppColor.primary       // #6C63FF (purple)
AppColor.success       // #4CAF50 (green)
AppColor.error         // #E53935 (red)
AppColor.warning       // #FFC107 (yellow)
AppColor.info          // #2196F3 (blue)
AppColor.successLight  // #E8F5E9
AppColor.errorLight    // #FFEBEE
AppColor.warningLight  // #FFF8E1
AppColor.infoLight     // #E3F2FD
AppColor.grey100-900   // greys
AppColor.textPrimary   // #212121
AppColor.textSecondary // #757575
AppColor.textHint      // #BDBDBD
AppColor.surface/white // #FFFFFF
AppColor.background    // white
```

---

## Navigation Structure (`sidebar_widget.dart`)

```
SideBar — S17: default COLLAPSED 72px rail ⇄ 248px expanded (Ctrl/Cmd+K = search), groups:
OVERVIEW · INVENTORY · PURCHASING · FINANCE · ADMIN  (badges nahi; footer = sync status + user/logout)
S31: menu ab PERMISSIONS se (har NavItem.permKey → `<permKey>.view`). Neeche = role DEFAULTS (Permissions screen se user-wise badal sakte):
├── Role: warehouse_owner → SAB, hamesha (full access, lock) — kisi ka bhi access de / le sakta hai
├── Role: warehouse_manager → SAB (default, **siwaye Deleted Products** — S37) — Dashboard, Reports | Stock, Assign Stock, Branch Returns, Inventory Balance, Category, Company | Purchase Order, Supplier | Finance, Expense, Salary | Link Stores, Permissions, Backup — Owner kam kar sakta hai
(⭐ S37: **Deleted Products** (INVENTORY, Company ke neeche) — default sirf Owner; Owner Permissions screen se kisi ko bhi de sakta hai)
(⚠️ 23 Nov 2026: **User** screen sidebar se COMMENT — `_user` NavItem + import + `_allItems` entry `sidebar_widget.dart` mein comment; Alt+U band. Naam / role / password ab Permissions screen se.)
├── Role: warehouse_staff → Reports | Stock, Branch Returns, Inventory Balance, Category, Company | Purchase Order, Supplier | Finance, Expense, Salary | Backup
└── Role: data_entry → Stock, Branch Returns, Category, Company | Supplier | Finance, Expense, Salary
Home (login / Reports se wapsi) = pehla non-Reports item (manager = Dashboard, baaki = Stock)
Shortcuts (S26) Alt + harf: D Dashboard · R Reports · S Stock · A Assign Stock · B Branch Returns · I Inventory Balance · C Category · M Company · T Deleted Products (S37) · P Purchase Order · V Supplier · F Finance · E Expense · Y Salary · L Link Stores · ~~U User~~ (band) · G Permissions (S31) · K Backup
```

**Special handling for Reports:**
```dart
// Reports item mein screen: const SizedBox.shrink()
// SideBar build() mein check:
if (currentItem.label == 'Reports') {
  return WarehouseReportsShell(
    onBack: () => setState(() => _index = -1), // home par wapis
  );
}
```
Jab Reports select ho, main sidebar HIDE ho jata hai, sirf shell full-screen show hoti hai.

**Dashboard se navigation:** `dashboardNavRequestProvider` (label) set karo → SideBar `ref.listen` karke us item par jata hai.

---

## Reports Shell (`WarehouseReportsShell`)

**File:** `lib/features/warehouse/warehouse_reports/presentation/screens/warehouse_reports_shell.dart`

- Apna **collapsible left drawer** hai (44px collapsed, 192px expanded)
- Default: **drawer closed**
- **Back button** → Dashboard (`onBack` callback)
- **Reports list** (7 items — index 0 par Dashboard tab add hui):
  0. **Dashboard**  — ACTIVE ✅ (`ReportsOverviewScreen`) — sab reports ka overview; card tap par `_selectReport(i)` se target report kholti hai. ⚠️ `_reports` list ka ORDER `reports_overview_screen.dart` ke `ReportTab` indices se match karta hai — order badla to wahan bhi update karo. Dashboard entry ka `screen` null hai → shell `build()` mein special-case (`_selected == 0` par `ReportsOverviewScreen(onOpenReport: _selectReport)` render hoti hai).
  1. Inventory  — ACTIVE ✅ (`InventoryReportScreen`)
  2. Purchases  — ACTIVE ✅ (`PurchaseReportScreen`)
  3. Transfers  — Coming Soon (abhi tak nahi bana)
  4. Suppliers  — ACTIVE ✅ (`SupplierReportScreen`)
  5. Cash Flow  — ACTIVE ✅ (`CashFlowReportScreen`) — Session 7 mein SIMPLIFIED (dekho Session 7)
  6. Expenses   — ACTIVE ✅ (`ExpenseReportScreen`) — ⭐ Session 7 naya (platform-aware: desktop=local, web=Supabase raw+compute)

**Animation fix:** `OverflowBox` + `SizedBox` inside `AnimatedContainer` with `Clip.hardEdge` — ye zaroori hai warna layout overflow errors aate hain during animation.
```dart
AnimatedContainer(
  width: _drawerOpen ? 192 : 44,
  clipBehavior: Clip.hardEdge,
  decoration: const BoxDecoration(),
  child: OverflowBox(
    minWidth: _drawerOpen ? 192 : 44,
    maxWidth: _drawerOpen ? 192 : 44,
    child: SizedBox(
      width: _drawerOpen ? 192 : 44,
      child: _drawerOpen ? _ExpandedDrawer(...) : _CollapsedRail(...),
    ),
  ),
)
```

---

## Reports — Web vs Desktop (Platform-aware Data Sources)

> **Session 3 addition.** Charon reports ab **dono platforms** par chalti hain. Data source `kIsWeb` ke hisaab se switch hota hai — UI/screen bilkul SAME rehta hai, sirf data kahan se aata hai woh badalta hai.

| Platform | Data source | Warehouse ID |
|---|---|---|
| **Windows / Mac / mobile** | Local postgres (`DatabaseService`) | `AppConfig.warehouseId` (config.json) — **unchanged** |
| **Website (`kIsWeb`)** | Supabase | **selected** warehouse (accountant ne jo choose kiya) |

### Architecture (Supplier / Purchase / Cash Flow)
Har report ke paas ab ek **interface + 2 implementations** hain (clean swap ke liye):
- `*_report_models.dart` — models alag file (dono datasources + interface share karte hain; local datasource inhe **re-export** karta hai taake provider/screen ke purane imports waise hi chalein)
- `*_report_source.dart` — abstract interface (`PurchaseReportSource`, `SupplierReportSource`, `CashFlowReportSource`)
- `*_report_local_datasource.dart` — local postgres, `implements <Source>` — **behaviour bilkul unchanged**
- `*_report_remote_datasource.dart` — Supabase, `implements <Source>`

Provider platform ke hisaab se source pick karta hai:
```dart
final xReportProvider = StateNotifierProvider.autoDispose<XNotifier, XState>((ref) {
  final XReportSource source = kIsWeb
      ? XReportRemoteDatasource(Supabase.instance.client,
          ref.watch(reportsWarehouseIdProvider) ?? AppConfig.warehouseId)
      : XReportLocalDatasource.instance;
  return XReportNotifier(source);
});
```
> **Inventory thoda alag hai** — uska koi `Source` interface nahi; provider khud `kIsWeb` par branch karta hai (desktop = `productProvider`, web = Supabase views).

### `reportsWarehouseIdProvider` (web par selected warehouse)
**Defined in:** `inventory_report_provider.dart` (shared — baaki report providers isko import karte hain)
```dart
final reportsWarehouseIdProvider = StateProvider<String?>((ref) => null);
```
- **null** → config warehouse (desktop / warehouse app)
- **value** → selected warehouse id; accountant ke **Reports card** par tap karte hi set hota hai
- Provider `autoDispose` + `ref.watch(reportsWarehouseIdProvider)` → warehouse badle to rebuild + reload

> **Kyun zaroori:** config.json ka `warehouse_id` LOCAL DB ki warehouse hai. Supabase par data alag warehouse id ke under hota hai → web par config-id se 0 results aate the. Ab selected warehouse use hota hai.

### Per-report web approach
| Report | Web approach | Supabase objects (READ-ONLY) |
|---|---|---|
| **Inventory** | Aggregate **VIEWS** (1396+ products → server-side exact + fast) + Stock-Health drill-down **on-demand** | ✅ `warehouse_inventory_summary_v`, `warehouse_inventory_category_v` |
| **Purchase** | **RPC functions** (date-filtered aggregates, local SQL ka exact mirror) | ✅ 7 functions: `purchase_report_summary/_status_dist/_top_suppliers/_monthly_trend/_supplier_completion/_recent_pos/_pending_pos` |
| **Suppliers** | **Raw fetch + Dart compute** (data chhota ~47, future ~600) | ❌ koi DB object nahi |
| **Cash Flow** | **Raw fetch + Dart compute** (data chhota ~250 txns) | ❌ koi DB object nahi |

> Inventory & Purchase ne DB objects banaye kyunki data bada/aggregate-heavy tha. Suppliers & Cash Flow chhote the → client-side compute, koi view/RPC nahi.

### Accountant se Reports kholna
> S18: isi dashboard par list ke aakhir mein **Salary** card bhi hai (read-only salary screen, Supabase) — Session 18 dekho.

**File:** `accountant/accountant_warehouse_dashboard/.../accountant_warehouse_dashboard_screen.dart`
- Dashboard mein **"Reports" card** — tap par `reportsWarehouseIdProvider = selected warehouseId` set karke `WarehouseReportsShell` kholta hai
- Shell ke sidebar back-button web par **"Back"** dikhata hai (Dashboard nahi) — `WarehouseReportsShell` ke naye `backLabel` / `backIcon` params se — tap par wapas accountant dashboard par pop

### ⚠️ 1000-row cap (PostgREST)
Supabase REST ek request mein max **~1000 rows** deta hai. Saare raw-fetch (`suppliers` / `purchase_orders` / `warehouse_cash_transactions` / `warehouse_products`) **`.range()` se paginated** hain (1000-1000 chunks), warna data cut ho jata. Date boundary `created_at::date <= to` ka mirror: `.gte(from-midnight)` + `.lt(to + 1 din)`.

### ⚠️ Supabase objects (schema rule exception)
Pehle "Supabase schema change nahi karna" rule tha. Reports ke web support ke liye **read-only** objects banaye gaye (table/data ko haath nahi lagaya):
- 2 views: `warehouse_inventory_summary_v`, `warehouse_inventory_category_v`
- 7 functions: `purchase_report_*`

---

## Inventory Report (`inventoryReportProvider` + `InventoryReportScreen`)

**Provider file:** `lib/features/warehouse/warehouse_reports/inventory/presentation/providers/inventory_report_provider.dart`
- `inventoryReportProvider` → `Provider<InventoryReportData>` — **platform-aware:**
  - **Desktop:** `productProvider` se derive hota hai, koi DB call nahi (pehle jaisा)
  - **Web (`kIsWeb`):** `_remoteReportProvider` (FutureProvider) → Supabase aggregate views (`warehouse_inventory_summary_v` + `warehouse_inventory_category_v`) — exact numbers, saari rows fetch nahi hoti
- Computes: totalActive, lowStockCount, outOfStockCount, needsReorderCount, totalPurchaseValue, totalSellingValue, categoryBreakdown, reorderProducts, activeProducts
- **Stock-Health drill-down (web):** `stockHealthProductsProvider` — products **on-demand** (user ke tap par) Supabase se fetch hote hain (`getProducts`, paginated)
- Shared: `reportsWarehouseIdProvider` yahin define hai (baaki report providers import karte hain)

**Screen file:** `lib/features/warehouse/warehouse_reports/inventory/presentation/screens/inventory_report_screen.dart`
- **4 Summary Cards** — Total products, Inventory value, Reorder needed, Out of stock
- **Pie Chart** — Category-wise stock value (fl_chart, touch interactive)
- **Stock Health Panel** — Good/Low/Out/Reorder counts with progress bars (`SectionCard` from dashboard)
- **Stock Transfers Section** — watches `transferReportProvider` (existing provider from assign_stock feature)
  - 4 stat tiles, store-wise horizontal bars, monthly bar chart (last 6 months), recent transfers table
- **Out of Stock Section** — sirf out-of-stock products (naam, SKU, category, reorder point, selling price)

---

## Supplier Report (`supplierReportProvider` + `SupplierReportScreen`)

**Datasource:** `lib/features/warehouse/warehouse_reports/supplier/data/datasources/supplier_report_local_datasource.dart`
- 6 queries: `getSummary()`, `getTopByBalance()`, `getTopByPurchase()`, `getMonthlyTrend()`, `getAllSuppliers()`, `getRecentLedger()`
- Models: `SupplierSummaryData`, `SupplierBalanceItem`, `SupplierPurchaseItem`, `MonthlyPurchaseData`, `RecentLedgerEntry`

**Provider:** `lib/features/warehouse/warehouse_reports/supplier/presentation/providers/supplier_report_provider.dart`
- `SupplierReportState` with `copyWith(clearError: bool)` pattern
- `Future.wait([...])` — 6 queries parallel

**Screen:** `lib/features/warehouse/warehouse_reports/supplier/presentation/screens/supplier_report_screen.dart`
- **4 Summary Cards** — Total active suppliers, Total outstanding, Cleared suppliers, Pending balance
- **PieChart** — Top 6 suppliers by outstanding balance (touch interactive, legend with amounts)
- **BarChart** — Top 6 suppliers by total purchase volume
- **LineChart** — Monthly purchase trend (last 6 months)
- **Suppliers Table** — All active suppliers (name, phone, code, orders, purchased, balance)
- **Recent Ledger** — Last 20 entries from `supplier_ledger` (type badge, amount, balance after)

---

## Purchase Report (`purchaseReportProvider` + `PurchaseReportScreen`)

**Datasource:** `lib/features/warehouse/warehouse_reports/purchase/data/datasources/purchase_report_local_datasource.dart`
- 7 queries: `getSummary()`, `getStatusDistribution()`, `getTopSuppliersByValue()`, `getMonthlyTrend()`, `getSupplierCompletion()`, `getRecentPos()`, `getPendingPos()`
- Models: `PurchaseSummaryData`, `PoStatusCount`, `SupplierPoValue`, `MonthlyPoData`, `SupplierCompletionData`, `RecentPoEntry`

**Provider:** `lib/features/warehouse/warehouse_reports/purchase/presentation/providers/purchase_report_provider.dart`

**Screen:** `lib/features/warehouse/warehouse_reports/purchase/presentation/screens/purchase_report_screen.dart`
- **4 Summary Cards** — Total POs, Total value, Received, Pending
- **PieChart** — PO status distribution (draft/ordered/partial/received/cancelled) with count + % legend
- **BarChart** — Top 6 suppliers by PO value
- **LineChart** — Monthly PO trend (last 6 months)
- **Progress bars** — Supplier delivery completion rate (green ≥90%, yellow ≥50%, red <50%)
- **Pending POs table** — All non-received POs with status badge
- **Recent POs table** — Last 10 POs

---

## Cash Flow Report (`cashFlowReportProvider` + `CashFlowReportScreen`)

**Datasource:** `lib/features/warehouse/warehouse_reports/cash_flow/data/datasources/cash_flow_report_local_datasource.dart`
- 4 queries: `getSummary()`, `getMonthlyData()`, `getExpenseBreakdown()`, `getTypeBreakdown()`
- Models: `CashFlowSummary`, `MonthlyCashFlowData`, `ExpenseCategoryData`, `TransactionTypeData`
- `_fillMissingMonths()` helper — 6 months guarantee even if DB has no data
- **SQL fix:** `getMonthlyData()` uses CTE + `DISTINCT ON` to avoid PostgreSQL error 42803

**SQL pattern (CTE + DISTINCT ON) — important:**
```sql
WITH monthly_stats AS (
  SELECT DATE_TRUNC('month', created_at)::date AS month,
    COALESCE(SUM(ABS(amount)) FILTER (WHERE entry_type = 'cash_in'), 0) AS cash_in,
    COALESCE(SUM(ABS(amount)) FILTER (WHERE entry_type != 'cash_in'), 0) AS cash_out
  FROM warehouse_cash_transactions
  WHERE warehouse_id = @wid
    AND created_at >= DATE_TRUNC('month', NOW()) - INTERVAL '5 months'
  GROUP BY DATE_TRUNC('month', created_at)
),
last_balance_per_month AS (
  SELECT DISTINCT ON (DATE_TRUNC('month', created_at))
    DATE_TRUNC('month', created_at)::date AS month,
    cash_in_hand_after AS end_balance
  FROM warehouse_cash_transactions
  WHERE warehouse_id = @wid
    AND created_at >= DATE_TRUNC('month', NOW()) - INTERVAL '5 months'
  ORDER BY DATE_TRUNC('month', created_at), created_at DESC
)
SELECT ms.month, ms.cash_in, ms.cash_out, COALESCE(lb.end_balance, 0) AS end_balance
FROM monthly_stats ms LEFT JOIN last_balance_per_month lb ON lb.month = ms.month
ORDER BY ms.month
```
> ⚠️ Correlated subquery inside GROUP BY `→` error 42803. CTE + DISTINCT ON se fix hota hai.

**Provider:** `lib/features/warehouse/warehouse_reports/cash_flow/presentation/providers/cash_flow_report_provider.dart`

**Screen:** `lib/features/warehouse/warehouse_reports/cash_flow/presentation/screens/cash_flow_report_screen.dart`
- **4 Summary Cards** — Cash in hand, Total in, Total out, Net flow
- **Triple LineChart** — 3 simultaneous `LineChartBarData`: Cash In (green), Cash Out (red), Balance (primary/purple)
- **Grouped BarChart** — 2 rods per group (In=green, Out=red), `barsSpace: 3`
- **Net Flow BarChart** — `fromY`/`toY` for negative bars, positive=green, negative=red
- **Donut PieChart** — `centerSpaceRadius: 52`, Stack overlay for center text (total amount)
- **Progress bars** — Transaction type breakdown
- ❌ No Recent Transactions section (removed per request)

---

## Key Reusable Widgets (Dashboard)
**File:** `lib/features/warehouse/warehouse_dashboard/presentation/widgets/warehouse_dashboard_widgets/warehouse_dashboard_widgets.dart`

```dart
DashStatCard(label, value, badge, icon, color, barPercent)  // top stat cards (reports)
SectionCard(headerIcon, title, headerTrailing, children, footerLeft, footerRight)  // card wrapper (reports)
// S17: baaki purane widgets hata diye. Dashboard v2 ke widgets:
//   widgets/dashboard_v2/dashboard_v2_widgets.dart → DashCard, DashKpiCard,
//   NeedsAttentionCard, PurchaseCashChartCard, SupplierDuesCard, LowStockCard, MovementsCard
```

---

## Key Providers

| Provider | File | Type | Description |
|---|---|---|---|
| `productProvider` | `warehouse_stock_inventory/presentation/provider/product_provider.dart` | `StateNotifierProvider<ProductNotifier, ProductState>` | All products + stock |
| `deletedProductsProvider` | `deleted_products/presentation/provider/deleted_products_provider.dart` | `StateNotifierProvider.autoDispose` | ⭐ S37 — delete hue products: load / search / page / barcode conflicts / restore |
| `authProvider` | `warehouse/auth/presentation/provider/auth_provider.dart` | StateNotifier | Current user + login/logout |
| `inventoryReportProvider` | `warehouse_reports/inventory/.../inventory_report_provider.dart` | `Provider<InventoryReportData>` | **Platform-aware:** desktop=productProvider, web=Supabase views |
| `reportsWarehouseIdProvider` | `warehouse_reports/inventory/.../inventory_report_provider.dart` | `StateProvider<String?>` | Web par reports kis warehouse ka data dikhayein (selected) |
| `supplierReportProvider` | `warehouse_reports/supplier/.../supplier_report_provider.dart` | `StateNotifierProvider.autoDispose<...>` | 6 queries; desktop=local, web=Supabase raw+compute |
| `purchaseReportProvider` | `warehouse_reports/purchase/.../purchase_report_provider.dart` | `StateNotifierProvider.autoDispose<...>` | 7 queries; desktop=local, web=Supabase RPC |
| `cashFlowReportProvider` | `warehouse_reports/cash_flow/.../cash_flow_report_provider.dart` | `StateNotifierProvider.autoDispose<...>` | 5 queries; desktop=local, web=Supabase raw+compute |
| `expenseReportProvider` | `warehouse_reports/expense/.../expense_report_provider.dart` | `StateNotifierProvider.autoDispose<...>` | ⭐ S7 — summary(+prev period)+category breakdown; desktop=local, web=Supabase raw+compute |
| `purchaseOrderProvider` | `purchase_invoice/presentation/provider/purchase_order_provider.dart` | `StateNotifierProvider` | ⭐ S19 — PO list: search/status/type/supplier/date filters + pagination + `statusCounts` |
| `supplierProvider` | `supplier/presentation/provider/supplier_provider/supplier_provider.dart` | `StateNotifierProvider` | ⭐ S19 — supplier list: status/balance filter + sort (default baqaya) + pagination |
| `warehouseExpenseProvider` | `warehouse_expense/presentation/provider/warehouse_expense_provider.dart` | `StateNotifierProvider` | ⭐ S19 — expenses: date range (default 30 din) + search (server) + head filter/pagination (client) |
| `warehouseFinanceProvider` | `warehouse_finance/presentation/provider/warehouse_finance_provider/warehouse_finance_provider.dart` | `StateNotifierProvider` | ⭐ S20 — finance: date range (default 30 din, server) + search / type tab / pagination (client) |
| `companyProvider` | `company/presentation/provider/company_provider.dart` | `StateNotifierProvider<CompanyNotifier, CompanyState>` | ⭐ S7 — companies CRUD (Category pattern) |
| `employeeProvider` | `employee/presentation/provider/employee_provider.dart` | `StateNotifierProvider<EmployeeNotifier, EmployeeState>` | ⭐ S7 — employees master CRUD |
| `salaryProvider` | `employee/presentation/provider/salary_provider.dart` | `StateNotifierProvider<SalaryNotifier, SalaryState>` | ⭐ S7 — monthly salary tracking + pay/delete (month state) |
| `remoteSalaryProvider` | same file | `StateNotifierProvider.autoDispose.family<…, String>` | ⭐ S18 — accountant: selected warehouse ki salary, Supabase se read-only |
| `transferReportProvider` | `assign_stock/presentation/providers/assign_stock_report_provider.dart` | `StateNotifierProvider<TransferReportNotifier, TransferReportState>` | Stock transfers data |
| `assignStockProvider` | `assign_stock/presentation/providers/assign_stock_provider.dart` | StateNotifier | Cart state for assigning stock |
| `warehouseDashboardProvider` | `warehouse_dashboard/presentation/provider/warehouse_dashboard_provider.dart` | `StateNotifierProvider` | ⭐ S17 — Dashboard v2: summary, trend, dues, low stock, movements + filter |
| `dashboardNavRequestProvider` | same file | `StateProvider<String?>` | ⭐ S17 — dashboard tile → sidebar screen (label) |
| `sidebarSyncStatusProvider` | `core/widget/sidebar/sidebar_sync_status_provider.dart` | `FutureProvider.autoDispose` | ⭐ S17 — sidebar footer unsynced count |

---

## ProductModel (Key Fields)
```dart
class ProductModel {
  String id, warehouseId, sku, name;
  List<String> barcodes;          // text[] from DB
  String? categoryId, categoryName, description;
  String unitOfMeasure;           // default 'pcs'
  double purchasePrice, sellingPrice;
  double? wholesalePrice;
  double taxRate;
  int minStockLevel, reorderPoint;
  int? maxStockLevel;
  bool isActive, isTrackStock;
  double quantity, reservedQty;
  double get availableQty => quantity - reservedQty;

  // Business logic
  bool get isLowStock => isTrackStock && quantity <= minStockLevel;
  bool get needsReorder => isTrackStock && reorderPoint > 0 && quantity <= reorderPoint;
  String? get primaryBarcode => barcodes.isNotEmpty ? barcodes.first : null;
}
```

---

## Coding Conventions (Follow Karo)

1. **State Management:** sirf Riverpod — `StateNotifierProvider` ya `Provider`
2. **No setState in ConsumerWidget** — providers use karo
3. **Stateful widgets sirf jab local UI state zaroor ho** (e.g., TextEditingController, animation controller, touch index for charts)
4. **Local DB queries:** `DatabaseService.connection.execute(Sql.named(...), parameters: {...})`
5. **Extension use karo:** `double.pkrFormat` for Pakistani rupee formatting, `.timeAgo` for dates
6. **Colors:** warehouse mein sirf `WarehouseAppColor.*` (`import 'package:jan_ghani_final/core/color/warehouse_color.dart'`), koi hardcoded color nahi. (Purane sessions ke notes mein `AppColor.*` likha hai — warehouse ke liye ab `WarehouseAppColor.*` samjho.)
7. **Overflow fix pattern:** `OverflowBox + SizedBox` inside `AnimatedContainer` with `Clip.hardEdge`
8. **Search fields:** always `TextEditingController` + clear (X) button jab text ho
9. **New feature add karna:** `lib/features/warehouse/<feature_name>/` mein banao, `data/`, `presentation/providers/`, `presentation/screens/`, `presentation/widgets/` structure follow karo
10. **Sidebar:** `sidebar_widget.dart` mein `NavItem(icon, label, screen, group:)` add karo aur role list mein group order mein rakho; Reports jaisa special case `build()` mein

---

## UI Design Patterns

- **Screens:** TopBar (border bottom) + `SingleChildScrollView` with `padding: EdgeInsets.all(20)`
- **TopBar:** Left icon + title/subtitle + Spacer + right badge
- **Cards:** `borderRadius: 14`, `border: Border.all(color: AppColor.grey200)`, `color: AppColor.surface`
- **Section headers:** 26x26 icon container + title text + Spacer + trailing badge
- **Rows with dividers:** `Border(bottom: BorderSide(color: AppColor.grey100))` on all except last
- **Status badges:** small container with dot + text, color-coded
- **Progress bars:** `LinearProgressIndicator` with `minHeight: 4-6`, `ClipRRect(borderRadius: 3)`
- **Charts:** fl_chart — `PieChart`, `BarChart`, `LineChart`

---

## Rules (Important)
- **Sirf warehouse par kaam karna** — accountant aur branch features bilkul touch nahi karne
- **Supabase tables/data change nahi karna** — sirf read/reference. **Exception (reports web support):** read-only **views** + **RPC functions** banaye gaye hain (`warehouse_inventory_*_v`, `purchase_report_*`) — yeh sirf SELECT karte hain, kisi table/column/data ko touch nahi karte
- **New reports:** `warehouse_reports_shell.dart` mein `_reports` list mein add karo, `isComingSoon: false` karo aur `screen:` pass karo
- **`withOpacity()` deprecated hai** — project mein sab jagah use ho raha hai, existing code mein mat change karo, naye code mein bhi same rakho for consistency
- **`DashStatCard` already `Expanded` return karta hai** — kabhi bhi `Expanded(child: DashStatCard(...))` mat karo, seedha `DashStatCard(...)` use karo `Row` mein
- **`SectionCard.headerIcon` expects `Widget`** — `IconData` nahi dena, wrap karo: `Container(width:26, height:26, decoration: BoxDecoration(color: colorLight, borderRadius: BorderRadius.circular(6)), alignment: Alignment.center, child: Icon(icon, size:14, color: color))`

---

## warehouse_stock_movements Fix (Purchase Invoice)

**File:** `lib/features/warehouse/purchase_invoice/data/datasource/purchase_order_remote_datasource.dart`
**Function:** `_handleReceivedInventory()` → `for` loop mein har item ke liye

**Problem:** PO receive hone par `warehouse_inventory` aur `warehouse_products` update hote the lekin `warehouse_stock_movements` mein koi log entry nahi hoti thi.

**Fix:** `UPDATE warehouse_products` ke baad `INSERT INTO warehouse_stock_movements` add kiya:
```dart
await conn.execute(
  Sql.named('''
    INSERT INTO warehouse_stock_movements (
      id, warehouse_id, product_id,
      movement_type, quantity, unit_cost,
      reference_type, reference_id, notes
    ) VALUES (
      @id, @warehouseId, @productId,
      'purchase_in', @quantity, @unitCost,
      'purchase', @referenceId, @notes
    )
  '''),
  parameters: {
    'id':          const Uuid().v4(),
    'warehouseId': warehouseId,
    'productId':   item.productId,
    'quantity':    item.quantityOrdered,
    'unitCost':    double.parse(item.unitCost.toStringAsFixed(2)),
    'referenceId': poId,
    'notes':       'PO receive — \${item.productName}',
  },
);
```
**Safe kyun hai:**
- Additive only — koi existing code nahi toota
- Same `conn` transaction — fail ho toh sab rollback
- Multiple items bhi sahi kaam karta hai (`for` loop mein hai)
- Valid CHECK constraint values: `movement_type = 'purchase_in'`, `reference_type = 'purchase'`

---

## Purchase Return (Purchase Invoice) — Session 4

> **Maqsad:** Purchase Invoice screen mein Type dropdown se **"Purchase Return"** select karke supplier ko goods wapas bhejna. Pehle yeh dropdown sirf cosmetic tha (rang/label badalta tha) — koi business logic nahi tha; save karne par normal purchase ki tarah stock ADD ho jata tha. Ab poora return logic implement hai.

### Behaviour (Purchase ka ULTA)
| | Purchase | Purchase Return |
|---|---|---|
| Stock | `+` (purchase_in) | `-` (`return_out`) — `GREATEST(0, qty - x)` |
| Supplier balance | `+` (`purchase` ledger) | `-` (`return` ledger, **negative** amount) |
| Record | `po_type = 'purchase'` | `po_type = 'return'`, `status = 'received'` |
| Number series | `PO-...` | `PR-...` (alag — collision se bachne ke liye) |
| Cash | (paid amount flow) | **Koi cash nahi** — sirf supplier balance adjust |
| Editable? | Haan | **Nahi — read-only** (list mein edit icon hide) |

### Schema changes (v3.7 → v3.8)
```sql
-- 1. purchase_orders: po_type column
ALTER TABLE purchase_orders ADD COLUMN po_type text NOT NULL DEFAULT 'purchase';
ALTER TABLE purchase_orders ADD CONSTRAINT purchase_orders_po_type_check
  CHECK (po_type = ANY (ARRAY['purchase','return']));
-- 2. warehouse_stock_movements: 'return_out' added to movement_type CHECK
-- 3. supplier_ledger: 'return' confirmed in entry_type CHECK (pehle se tha)
```
> ⚠️ **Sync note:** Sync service poori row (`toColumnMap()`) Supabase par upsert karti hai — isliye yeh teen schema changes **local + Supabase dono** par run kiye gaye (warna `po_type` column / `return_out` value par sync/insert fail hoti).

### Files
| File | Change |
|---|---|
| `purchase_invoice/domain/purchase_order_model.dart` | `poType` field + `isReturn` getter; `canEdit`/`canCancel` mein `!isReturn`; `fromMap` mein `po_type` |
| `purchase_invoice/data/datasource/purchase_order_remote_datasource.dart` | Naya **`createReturn()`** (inventory minus + `return_out` movement + `supplier_ledger` negative `return`, sab ek transaction); `getAll`/`getById`/`_mapToModel` mein `po_type` |
| `.../provider/purchase_invoice_provider/purchase_invoice_provider.dart` | `saveInvoice()` mein return branch → `_saveReturn()`; `_generateReturnNo()` (`PR-` series); `loadFromExistingOrder()` mein `poType = purchase` safety reset |
| `.../widgets/purchase_invoice_widgets/po_cart_summary_widget.dart` | Return ke liye `canSave`/validation relax (sale price + delivery date zaroori nahi) |
| `.../widgets/purchase_order_widgets.dart` | List mein laal **"Return" badge** (PO number ke saath) |
| `.../provider/purchase_order_provider.dart` | `updateStatus` rebuild mein `poType` preserve |

### Zaroori design points
- **New PO / Edit PO untouched** — `create()`/`updatePO()` ka core logic bilkul nahi badla. Naya PO `po_type` DB `DEFAULT 'purchase'` se khud bharta hai. `saveInvoice()` ka purchase path **else-branch** mein. Return read-only isliye edit mode hamesha `po_type='purchase'` load karta hai.
- **`PR-` number alag kyun:** `_saveReturn()` save ke waqt fresh `PR-...` number banata hai — `state.poNumber` (jo purchase ka stale number ho sakta hai) reuse karne se `(warehouse_id, po_number)` unique constraint `23505 duplicate` aata tha.
- **Note:** Return screen par disabled "PO Number" field abhi `PO-...` dikhata hai, lekin save hone par record `PR-...` se banta hai (cosmetic mismatch only).

---

## Stock Transfer — Reserve-on-Create Model (Session 5) ⭐

> **Maqsad:** Stock assign (warehouse → store) karte waqt product ka stock **minus (negative)** ja raha tha. Is poore flow ko reservation-based bana diya taake stock kabhi galat tareeqe se minus na ho.

### Pehle masla kya tha (root cause)
- Transfer **create** par stock na minus hota tha na reserve hota tha — deduction sirf store ke **accept** karne par hoti thi (`StockTransferSyncService`).
- Oversell ka akela check UI button par tha, jo ek **purane snapshot** (`availableStock = p.quantity` add-to-cart ke waqt) par chalta tha.
- Nateeja **double-assign:** ek hi product ko do alag pending transfers mein daal diya jata (dono ko stale stock 40 dikhta), dono accept hone par `40 − 40 − 40 = −40`.
- Accept par deduction mein `GREATEST(0,…)` guard bhi nahi tha → DB khulle-aam negative chala jata. (Koi DB trigger stock ko touch nahi karta — pura logic Dart code mein hai.)

### Naya model: Reserve on create
DB mein `warehouse_inventory` ke do columns istemal hote hain:
- `quantity` = **physical stock** (godam mein asal maal). Sirf **accept** par kam hota hai.
- `reserved_quantity` = pending transfers ke liye **lock** kiya hua stock.
- **Available (assign karne layak) = `quantity − reserved_quantity`** → `ProductModel.availableQty`.

| Event | `quantity` | `reserved_quantity` | available (qty − res) |
|---|---|---|---|
| Stock 40 | 40 | 0 | 40 |
| **Create** transfer (40) | 40 *(same)* | 0 → **40** | **0** (doosra transfer block) |
| **Accept** (store) | 40 → **0** | 40 → **0** | 0 |
| **Reject** (store) | 40 *(same)* | 40 → **0** | **40 wapas** |

- **Create par:** validate + reserve **ek hi DB transaction** mein, har item ki inventory row `FOR UPDATE` se lock. Available kam ho to **throw** (kuch save nahi hota). `quantity` ko haath nahi lagta, sirf `reserved_quantity += quantity_sent`.
- **Accept par:** `quantity = GREATEST(0, quantity − sent)` **aur** `reserved_quantity = GREATEST(0, reserved_quantity − sent)`. Status update atomic (`WHERE status='pending' RETURNING id`) → double-sync/race se sirf ek baar deduct.
- **Reject par:** sirf `reserved_quantity = GREATEST(0, reserved_quantity − sent)` release (quantity untouched), idempotent.
- Reserved inventory **background sync** (`is_synced=false`) se Supabase par khud chala jata hai — alag se remote update nahi karte.

### Files (Session 5)
| File | Change |
|---|---|
| `assign_stock/data/datasources/assign_stock_local_datasource.dart` | `hasEnoughStock` → `(quantity − reserved) >= qty`; naya **`insertTransferWithReservation()`** (validate `FOR UPDATE` + insert transfer/items + reserve, sab `db.runTx` mein) |
| `assign_stock/data/repositories/assign_stock_repository.dart` | Order badla: **pehle local** atomic (validate+insert+reserve), **phir** Supabase mirror |
| `assign_stock/data/models/assign_stock_item_model.dart` | `fromProduct`: `availableStock = p.availableQty` (pehle `p.quantity`) |
| `core/service/stock_assign_services/stock_transfer_sync_service.dart` | Accept: `GREATEST(0,…)` + reserved release + atomic status race-guard; naya **`_syncRejectedTransfer()`**; missed-sync ab `accepted` + `rejected` dono handle karta hai |
| `assign_stock/presentation/widgets/assign_stock_product_list_panel.dart` | Left product list ab `p.availableQty` dikhata hai (cart "Max" + Inventory screen ke saath consistent) |

### Display consistency
Teeno jagah ab **`availableQty` (reserve-aware)** dikhati hain: Assign left list, Assign cart "Max", Stock Inventory screen.

### ⚠️ Abhi bhi dhyan dene wali baatein
- **Manual product edit/add** (`stock_inventory_dialog` → `product_remote_datasource` `SET quantity = @quantity`) par **koi 0-floor nahi** — user negative type kare to minus set ho sakta hai. (Transfer/return flows ab safe hain.)
- **DB par `CHECK (quantity >= 0)` constraint NAHI lagaya** — kyunki mojooda minus data (jaise −40) us constraint ko violate karega. Yeh constraint **purane minus data ki cleanup ke baad** lagana chahiye.
- Agar product minus mein ho to UI us minus value ko hi dikhata hai (0 par floor nahi karta).

---

## Session 1 — Kya Kiya

1. `assign_stock` search field mein **clear (X) button** add kiya
2. **`warehouse_reports` feature** banaya from scratch:
   - `WarehouseReportsShell` — collapsible drawer (44/192px), back to dashboard
   - `InventoryReportScreen` + `inventoryReportProvider` — derived from productProvider
3. **Sidebar** update — Reports par main sidebar hide, shell full-screen
4. **Overflow fix** — `OverflowBox + SizedBox + Clip.hardEdge` pattern for animated drawer

## Session 2 — Kya Kiya

1. **Supplier Report** — complete (`SupplierReportScreen` + `supplierReportProvider` + `SupplierReportLocalDatasource`)
   - PieChart, BarChart, LineChart, supplier table, recent ledger
2. **Purchase Report** — complete (`PurchaseReportScreen` + `purchaseReportProvider` + `PurchaseReportLocalDatasource`)
   - PieChart, BarChart, LineChart, progress bars, pending/recent tables
3. **Cash Flow Report** — complete (`CashFlowReportScreen` + `cashFlowReportProvider` + `CashFlowReportLocalDatasource`)
   - Triple LineChart, Grouped BarChart, Net Flow BarChart (negative bars), Donut PieChart
   - SQL error 42803 fix: CTE + DISTINCT ON pattern
   - Recent Transactions section removed per request
4. **`warehouse_reports_shell.dart`** — Purchases, Suppliers, Cash Flow `isComingSoon: false`, screens connected
5. **`warehouse_stock_movements` fix** — `_handleReceivedInventory()` mein INSERT log add kiya (production-safe)

## Session 3 — Kya Kiya (Reports → Web/Supabase support)

> Maqsad: charon reports website par bhi chalein (Supabase se), desktop (Win/Mac) par local DB se — UI same, sirf data source platform ke hisaab se switch.

1. **Platform-aware architecture** — har report ke liye `*_report_models.dart` (shared) + `*_report_source.dart` (interface) + `*_report_local_datasource.dart` (`implements`) + `*_report_remote_datasource.dart` (Supabase). Provider `kIsWeb` par branch (`autoDispose`).
2. **`reportsWarehouseIdProvider`** (`inventory_report_provider.dart`) — web par accountant ka **selected warehouse** use hota hai (config-id nahi). Accountant dashboard ka **Reports card** ise set karke shell kholta hai.
3. **Inventory** — 2 Supabase **views** (`warehouse_inventory_summary_v`, `warehouse_inventory_category_v`) summary+category ke liye; Stock-Health drill-down **on-demand** fetch.
4. **Purchase** — 7 Supabase **RPC functions** (`purchase_report_*`, date-filtered, local SQL ka exact mirror).
5. **Suppliers + Cash Flow** — **raw fetch + Dart compute** (data chhota; no RPC/view).
6. **`WarehouseReportsShell`** — naye `backLabel`/`backIcon` params; accountant se kholne par sidebar back button **"Back"** (→ accountant dashboard pop).
7. **1000-row cap fixes** — saare raw fetch `.range()` se paginated (suppliers/POs/transactions/products); date boundary `gte(from)` + `lt(to+1)`.
8. **Accountant warehouse dashboard** — web par metrics **card grid** (mobile par rows same); Cash-in-Hand card width capped; "Reports" card added.

## Session 4 — Kya Kiya (Purchase Return)

> Maqsad: Purchase Invoice ke "Purchase Return" type ko sirf cosmetic se asli kaam karne wala banaya — supplier ko goods wapas, stock minus, supplier balance kam. New PO / Edit PO ko bilkul touch nahi kiya.

1. **Schema v3.8** — `purchase_orders.po_type` column (purchase/return) + `warehouse_stock_movements` mein `return_out` movement type (local + Supabase dono par run).
2. **`createReturn()` datasource method** — ek transaction mein: inventory minus (`return_out` movement) + `supplier_ledger` `return` (negative amount → trigger se balance kam). `po_type` `getAll`/`getById`/`_mapToModel` mein add.
3. **`saveInvoice()` return branch** — `poType == purchaseReturn` par `_saveReturn()` chalta hai; purchase path else-branch mein untouched. Return ke liye `PR-` number series (`_generateReturnNo()`) — duplicate constraint se bachne ke liye.
4. **Return read-only** — `canEdit`/`canCancel` mein `!isReturn`; list mein laal **"Return" badge**; `loadFromExistingOrder` `poType=purchase` reset.
5. **Validation relax** — return ke liye sale price + delivery date zaroori nahi (`po_cart_summary_widget` mein `canSave` branch).

> Tafseel: upar **"Purchase Return (Purchase Invoice) — Session 4"** section dekho.

## Session 5 — Kya Kiya (Stock Transfer Negative-Stock Fix)

> Maqsad: Stock assign par product minus chala jata tha (double-assign). Reservation-based model laga kar jad se theek kiya.

1. **Reserve-on-create** — transfer banate hi `reserved_quantity` lock hoti hai (`quantity` untouched), validate + reserve ek hi `runTx` transaction mein `FOR UPDATE` lock ke saath → double-assign rok diya.
2. **Accept** par `GREATEST(0,…)` deduction + reserved release + atomic status race-guard (double-sync safe).
3. **Reject** par reservation release (`_syncRejectedTransfer`), missed-sync ab accepted+rejected dono handle karta hai.
4. **Display consistency** — Assign left list ab `availableQty` (cart "Max" + Inventory screen ke saath match).

> Tafseel: upar **"Stock Transfer — Reserve-on-Create Model (Session 5)"** section dekho.

---

## Stock Movement Ledger + Negative Stock (Session 6) ⭐

> **Maqsad:** `warehouse_stock_movements` ek **adhoora ledger** tha (opening/adjustment kabhi log hi nahi hote the), aur transfer accept par stock **chup-chaap `GREATEST(0,…)` se 0 par floor** ho jata tha — kami chhup jati thi. Teen additive fixes se ledger complete + kami visible.

### Allowed movement types (schema — local + Supabase dono confirmed)
- `movement_type` CHECK: `purchase_in, transfer_out, return_in, return_out, adjustment, opening`
- `reference_type` CHECK: `purchase, transfer, adjustment`
- `warehouse_inventory.quantity` par **koi `>= 0` constraint nahi** (negative DB-level allowed — jaan-bujh kar, constraint lagana hi nahi).

### Fix A — Opening movement (product create)
`product_remote_datasource.dart` → `add()`: inventory set ke baad `initialQty != 0` ho to `opening` movement insert (`reference_type='adjustment'`).

### Fix B — Adjustment movement (manual edit)
Same file → `update()`: `qtyDiff = newQty − oldQty` != 0 → `adjustment` movement (signed diff, negative allow, 0-floor nahi).

### Fix C — Floor hatao (transfer accept) — negative visible
`stock_transfer_sync_service.dart` → `_syncAcceptedTransfer()` Step 2: `quantity = quantity - sent` (**GREATEST(0,…) HATA diya** — real minus visible), `reserved_quantity = GREATEST(0, reserved - sent)` (reserved ab bhi capped). Reserve-on-create naye transfers ko phir bhi block karta hai.

---

## Stock Status — Available-based, har jagah consistent (Session 6) ⭐

- **ProductModel getters available-based:** `isOutOfStock => availableQty <= 0` (naya), `isLowStock => availableQty <= minStockLevel`, `needsReorder => availableQty <= reorderPoint` — poore app mein use hote hain (dashboard + reports counts bhi).
- **Inventory screen:** Stock column = **physical `quantity`** + grey sub-label `X free · Y reserved` (jab reserved > 0); `itemExtent 58`; badge/summary-card/`out_stock` filter ab `p.isOutOfStock`.
- **Inventory report (desktop)** bhi `isOutOfStock`.
- **Baqi flagged (nahi kiye):** PO product picker abhi physical `quantity > 0`; web inventory report Supabase views ka out-of-stock count server-side SQL (Dart getter apply nahi hota).

---

## PO Edit Sync + Supplier Ledger Reconcile (Session 6) ⭐

### Sync ka core rule (yaad rakho)
`warehouse_supabase_sync_service.dart` **sirf upsert karti hai (by `id`), DELETE bilkul nahi.** Koi bhi **delete+insert-with-new-id** pattern Supabase par **orphan/duplicate** chhodta hai. Hal: same-id UPDATE, ya sync-side explicit delete.

### Fix #2-a — PO items duplicate (sync replace per PO)
`updatePO()` items DELETE-all + naye-id INSERT karta hai → sync upsert-only → Supabase orphans. Fix: `purchase_order_items` generic loop se nikaal kar naya **`_syncPurchaseOrderItemsReplace(conn)`** (Step 1b): distinct un-synced po_ids → har PO ke remote items delete → local poora set upsert → is_synced=true. Per-PO atomic, offline-safe. Log: `🧾 purchase_order_items (replace per PO): N`.

### Fix #2-b — Supplier ledger/balance reconcile on edit
`updatePO()` ka ledger block sirf `becomingReceived` par tha — already-received PO edit par skip. Fix: naya `else if (alreadyReceived...)` block → `UPDATE supplier_ledger SET amount = @remaining WHERE po_id=@poId AND entry_type='purchase'` (same-id UPDATE, orphan nahi) → `fn_update_supplier_balance` trigger balance full-SUM recompute. **Self-heal:** purane out-of-sync PO ko edit→Save karne se ledger theek.

---

## Session 6 — Kya Kiya (Stock ledger + Status consistency + PO edit sync/ledger)

1. **Stock movement ledger + negative stock** — opening/adjustment movements + transfer-accept floor hataya (negative visible; reserved 0-capped).
2. **Stock status available-based** — `isOutOfStock` + getters availableQty par; screen/report/filters consistent.
3. **PO items duplicate** — sync `_syncPurchaseOrderItemsReplace` (delete-then-upsert per PO).
4. **Supplier ledger reconcile** — `updatePO` alreadyReceived block (same-id UPDATE, self-heal).

### ⚠️ Session 6 ke baad BAAQI
- Purana corrupt data cleanup (Supabase duplicate PO items, galat negative stock/`reserved_quantity`, out-of-sync ledger).
- **#5:** duplicate `transfer_out` movements (sync 2-3 baar likhta) + pre-fix pending transfers `reserved_quantity` mein count nahi.
- PO product picker physical qty; web inventory report views ka out-of-stock count.
- Naya product turant search mein nahi dikhta (refresh/sync timing).

### Files chhui (Session 6)
`product_remote_datasource.dart` (opening+adjustment) · `stock_transfer_sync_service.dart` (floor) · `product_model.dart` (getters) · `warehouse_stock_inventory_screen.dart` + `product_provider.dart` (UI/filter) · inventory report provider+screen · `warehouse_supabase_sync_service.dart` (PO items replace) · `purchase_order_remote_datasource.dart` (ledger reconcile)

---

## Session 7 — Kya Kiya (Assign fixes · In-Stock filter · Expense polish · Expense Report · Reports simplify · Company · Salary/Employee) ⭐

### 1. Assign Stock — fixes & 0-qty info-update transfers
- **Duplicate `transfer_number` (23505) friendly message** — `assign_stock_provider.dart` catch mein `isDuplicateTransferNo` detect (23505 / constraint-name / duplicate+transfer_number) → "Yeh transfer ID database mein pehle se mojood hai... restart karein". (Root cause: number sirf success par rotate hota hai; rare, restart workaround.)
- **Offline transfer = SUCCESS treat** — `assign_stock_repository.assignStock()` ab `bool` return karta hai; remote insert **best-effort** with **6s `.timeout()`** + `_isNetworkError()` (offline mein Supabase HTTP client throw nahi karta, HANG karta hai — isliye timeout zaroori). Offline par: local saved (background sync baad mein push) → cart clear + number rotate + **blue snackbar right-bottom 380px** ("Internet nahi — transfer save ho gayi, sync ho jayegi"). `lastSaveOffline` flag `AssignStockState` mein.
- **Transfer report** — store dropdown mein `store_name · store_code`; **default filter = last 7 din** (`_initialFilter()`), refresh par filter qaim, Reset → wapas last-week (all-time nahi).
- **0-qty transfer (product info-update to store)** — store accept `branch_stock_inventory` par prices/barcode/sku/min-max/category UPSERT karta hai (name/unit sirf INSERT par) → 0-qty transfer se store ka product master update hota hai bina stock hilaye. Rules: transfer qty **>= 0** (negative block — `assign_stock_cart_row.dart` `val >= 0`), product available stock **>= 0** ho to add (negative block — `addToCart` `checkStock(...,0)`). Assign par agar koi qty-0 item ho → pehle **`_ZeroQtyWarningDialog`** (product naam + "sirf info update") → Confirm → purana confirm dialog. Reserve/accept math par 0 ka koi asar nahi.

### 2. Stock Inventory
- **"In Stock" filter** — `in_stock` (physical `quantity > 0`) — provider `_computeFiltered` + green button screen par. ⚠️ Yeh PHYSICAL qty hai (available nahi) — reserved-out product In Stock + Out of Stock dono mein aa sakta hai (user ne yehi manga).
- **Duplicate barcode friendly error + product NAAM** — `product_provider._friendlyError()` (async): jo barcodes add/update ho rahe the unhi ko DB mein check karke owner ka naam laata hai (`productNameByBarcode(..., excludeId)` datasource mein) → "Barcode 'X' pehle se 'Coca Cola' par mojood hai". Regex sirf fallback (Postgres `toString()` parse unreliable tha). Error snackbar: right-side 420px card, font 16 w600.

### 3. Warehouse Expense polish
- Quick-select chips: `Electricity` → **`Bills`**; naye chips: **Wawra, Feed, Bike Fuel**. Ab: Rent · Bills · Salary · Transport · Maintenance · Grocery · Wawra · Feed · Bike Fuel · Miscellaneous.
- **Description ab REQUIRED, min 10 chars** (`add_expense_dialog.dart` validator).

### 4. Expense Report (naya — `warehouse_reports/expense/`)
- Cash-flow pattern: `expense_report_models/source/local_datasource/remote_datasource` + provider (kIsWeb switch + `reportsWarehouseIdProvider`) + screen. Shell mein **'Expenses'** registered.
- **Hero card (responsive Row):** left = TOTAL <MONTH> EXPENSE + bada PKR + "Rozana average ≈ X / active day"; right = "N entries · M active days" + **vs-pichla-period chip** (↑red/↓green, equal-length prev period) + "Sabse zyada: <top category> — %". Narrow par stack.
- **Category breakdown** (head/amount/entries/share-bar, wide=table narrow=stacked) + **"HAR RUPYA KAHAN GAYA" proportion stacked bar** + legend. Filter pills: Overall/This Month(default)/Custom range.
- Summary mein `prevTotal`/`hasPrev`/`changePct` — local extra query, remote extra fetch.

### 5. Cash Flow Report — SIMPLIFIED (1519 → ~780 lines)
- **Removed:** Triple Line (Cash Flow Trend), Net Flow per Month, Recent Transactions (+ drill-down sheet/rows), Transaction Type Breakdown — classes DELETE ki gayeen.
- **Ab layout:** (1) **6 summary cards** — Cash In Hand · In · Out · Net Flow · **Total Expense** · **Paid to Supplier** (naye do `typeBreakdown` ke expense/supplier_payment se derive; isliye `typeBreakdown` data ab bhi fetch hota hai) — responsive `_cardGrid` (≥880→3/row, ≥520→2, else 1). (2) **Monthly In vs Out + Expense Breakdown by Category (donut)** — wide(≥700) side-by-side, narrow stacked.
- ⚠️ **`_cardGrid` Row par `crossAxisAlignment.stretch` MAT lagana** — scroll view (unbounded height) mein infinite-height crash. `start` use karo.

### 6. Supplier Report — SIMPLIFIED
- **Removed:** Monthly Purchase Trend (line), Top by Purchase Volume (bar). `fl_chart` import bhi gaya.
- **Pie → `_TopOutstandingChart`:** Top 5 by Outstanding horizontal bars (naam + Rs + width∝outstanding, `_kChartColors`).
- Summary cards responsive `_cardGrid` (≥760→4/row, ≥480→2, else 1). Layout: cards → TopOutstanding → Supplier Balance Table.
- Note: provider abhi bhi `topByPurchase`/`monthlyTrend` fetch karta hai (unused — cleanup pending).

### 7. Company Feature (naya — Category ka FULL mirror)
- **DB (local + Supabase):** `warehouse_companies` (id, warehouse_id FK CASCADE, name, is_active, timestamps, sync fields) + `warehouse_products.company_id` (FK, ON DELETE SET NULL) + indexes. ⚠️ Supabase par `gen_random_uuid()` (BINA `public.` prefix); local par `public.uuid_generate_v4()`.
- **11 files** `company/` — Category jaisa hi (name-only, no description/color).
- **Product integration:** `ProductModel.companyId/companyName`; datasource SELECT `LEFT JOIN warehouse_companies co` + INSERT/UPDATE/`_toMap`/audit-map; **product dialog** mein `_CompanyDropdown` (search + inline "New Company"); provider `filterCompany` + `onFilterCompanyChanged`; inventory screen **Company filter dropdown** (green) + table **"Company" column** (green chip).
- Sidebar "Company" nav (teeno roles), sync `_allTables` mein `warehouse_companies` (products se PEHLE — FK order).

### 8. Salary / Employee Feature (naya) ⭐⭐
> Salary ab dedicated section se track hoti hai — per-employee, per-month, advance ke saath. **Salary EXPENSE BHI hai** (total expense mein + hoti hai).

- **DB (local + Supabase):** `warehouse_employees` + `warehouse_salary_payments` (upar tables mein dekho) + `cash_transactions_entry_type_check` mein **'salary'** + **`fn_update_cash_in_hand()` trigger REPLACE** (salary → -amount, warna cash minus na hota!). Supabase version: DO-block se KOI BHI entry_type check drop karke naya add (naam-mismatch safe).
- **Har payment = 3 records (cash EK baar minus):**
  1. `warehouse_cash_transactions` (entry_type='salary', `WarehouseFinanceRepository.addSalaryEntry()`) → trigger se cash minus + finance row
  2. `warehouse_expenses` row (head='Salary', **usi** cash_txn se linked, apna cash_txn NAHI) → **total expense mein count** (Expense screen/report)
  3. `warehouse_salary_payments` row → per-employee tracking
- **Logic:** monthly cycle (`salary_month` = 1st of month); **advance auto-adjust** (advance bhi month-total mein count → remaining = salary − sab paid); **advance cap** = salary × `max_advance_percent`%; **partial allowed**; month status = pending/partial/paid (computed `EmployeeMonthStatus`).
- **AUTO type (koi manual toggle nahi):** selected month **FUTURE** → **Advance**; current/past → **Salary**. (Current=Salary isliye ke month-end full salary advance-cap par block na ho.) Dialog mein colored read-only badge. Future month ka advance = month navigator se aage jao → Pay.
- **Delete payment:** cash_txn `amount=0` UPDATE (trigger recompute → cash wapas; cash_txn HARD-DELETE kabhi nahi — trigger DELETE par `NEW` null hone se recompute nahi karta) + expense row + payment soft-delete.
- **UI:** Salary Tracking (sidebar "Salary"): month navigator (‹ July 2026 ›) + summary cards (Paid x/y, Pending, Total Paid, Remaining) + employee rows (status badge, Pay button, is-month payments **dates ke saath**) + **Refresh button** + Employees button (**wapsi par auto-reload** `.then((_) => load())`). **Row TAP → `EmployeeHistoryDialog`** (poora record: totals + month-wise groups + har payment date/time). Employees screen: master CRUD.
- **Finance:** `addSalaryEntry()`, model label 'salary'→'Salary', finance screen "Salary" filter tab.
- Sync `_allTables`: `warehouse_employees` (companies ke baad), `warehouse_salary_payments` (expenses ke baad).

### ⚠️ Session 7 ke LAYOUT/TIME lessons (bohat zaroori)
1. **`.icon` Material buttons unbounded-width mein CRASH** ("BoxConstraints forces infinite width") — jab bhi button AppBar `actions`, `mainAxisSize.min` Row, ya center-aligned Column ke top-bar mein ho → **`SizedBox(width: N)` mein wrap karo**, YA parent Container `width: double.infinity`, YA body Column par `crossAxisAlignment: stretch`. (Salary tracking + Employees dono mein yehi tha.)
2. **Custom top-bar wali screens:** Scaffold body Column par `crossAxisAlignment: CrossAxisAlignment.stretch` do (default `center` children ko intrinsic width deta hai → Row+Expanded/Spacer = infinite).
3. **Scroll view ke andar Row par `crossAxisAlignment.stretch` MAT** (infinite HEIGHT crash — cash flow cards mein hua).
4. **`timestamptz` display** — DB UTC store karta hai, driver UTC deta hai → display par **`.toLocal()`** lazmi (salary dates mein fix kiya). `purchase_orders.order_date` bhi DB default now() UTC hai — app pass nahi karta (documented, abhi fix NAHI kiya).
5. **Supabase uuid:** `gen_random_uuid()` bina prefix; local: `public.uuid_generate_v4()`.

---

## Accountant Cash Transfer — Reserve-on-Send Model (Session 8) ⭐

> **Maqsad:** Accountant jab warehouse ko cash bhejta tha, purane model mein cash **accept par** minus hota tha (DB trigger se) — send par kuch nahi hota tha, isliye accountant ek hi cash ko baar baar "commit" kar sakta tha. Ab stock-transfer wale reserve model (Session 5) ki tarah **send par hi reserve + minus** ho jata hai.

### ⚠️ Ye poora flow SUPABASE-ONLY hai (LOCAL DB untouched)
- Teeno janghani tables **sirf Supabase par** hain — local warehouse postgres schema (`v3.9.sql`) mein maujood NAHI, aur warehouse sync service ke `_allTables` mein bhi NAHI.
  - `janghani_net_amount` — singleton cash balance (`cash_in_hand`, **`cash_reserved`** ⭐ S8, `updated_at`, `created_at`)
  - `janghani_net_amount_transaction_history` — cash ledger (type CHECK: `from_store/to_warehouse/cash_in/cash_out/`**`refund`** ⭐ S8)
  - `janghani_warehouse_cash_transfers` — accountant→warehouse requests (status: pending/accepted/rejected)
- Accountant app (send) + Warehouse app (accept/reject) dono **seedha `Supabase.instance.client`** se read/write karte hain. Isliye saara cash math ek **Supabase DB trigger** mein rakha (single source of truth, atomic, race-safe).

### Reserve model (bilkul stock transfer jaisa)
| Event | Kahan | `cash_in_hand` | `cash_reserved` | Ledger |
|---|---|---|---|---|
| **Send** | Accountant `sendCash()` (insert pending) | **− amount** | **+ amount** | `to_warehouse` |
| **Accept** | Warehouse `accept()` (pending→accepted) | *(same)* | **− amount → 0** | — (cash nahi hila) |
| **Reject** | Warehouse `reject()` (pending→rejected) | **+ amount (wapas)** | **− amount → 0** | `refund` |

### DB migration (Supabase test + production dono par run — file: `janghani_cash_reserve_migration.sql`)
1. **PART 1** — 3 janghani tables `CREATE TABLE IF NOT EXISTS` (sirf jis DB mein missing thi, e.g. test org). `cash_reserved` create mein shamil.
2. **PART 2** — `janghani_net_amount.cash_reserved numeric(12,2) NOT NULL DEFAULT 0` (jahan table pehle se thi).
3. **PART 3** — history `type` CHECK mein `'refund'` add.
4. **PART 4** — purana `trg_janghani_transfer_accepted` (+ `fn_janghani_transfer_accepted`) **DROP**, naya **`fn_janghani_cash_transfer()`** + **`trg_janghani_cash_transfer` (AFTER INSERT OR UPDATE)**:
   - `INSERT` (pending) → `cash_in_hand -= amount`, `cash_reserved += amount`, `to_warehouse` history
   - `UPDATE` pending→accepted → `cash_reserved = greatest(0, cash_reserved - amount)`
   - `UPDATE` pending→rejected → `cash_in_hand += amount`, `cash_reserved = greatest(0, …)`, `refund` history
   - Singleton row `FOR UPDATE` lock; `SECURITY DEFINER`; `search_path = public`
5. **PART 5 (optional, EK BAAR)** — purane pending transfers ko reserve karne ke liye (agar migration se pehle koi pending ho). Idempotent NAHI — sirf ek baar.

> ⚠️ **Double-deduction se bacha:** deduction ab SEND par hai, isliye purana accept-minus trigger hatana **zaroori** tha warna cash 2 baar minus hota.

### Files (Session 8)
| File | Change |
|---|---|
| `accountant/dashboard/data/model/dashboard_model.dart` | `JanghaniAmountModel` mein `cashReserved` (default 0) |
| `accountant/dashboard/data/datasource/dashboard_remote_datasource.dart` | select `'cash_in_hand, cash_reserved'` |
| `accountant/dashboard/presentation/screen/dashboard_screen.dart` | `_CashCard` par **🔒 "Reserved Rs. X" chip** (sirf jab `cashReserved > 0`) |
| `accountant/accountant_warehouse_dashboard/presentation/widget/send_cash_dialog.dart` | Send ke baad `janghaniAmountProvider` + `janghaniCashInHandProvider` invalidate (cash minus + reserved foran update). Logic waise ka waisa — sirf insert. |
| `warehouse/warehouse_cash_requests/presentation/provider/warehouse_cash_requests_provider.dart` | `reject()` mein `.select()` + rowcount guard (accept jaisa) → trigger exactly-once, double-refund nahi |

### Zaroori design points
- **Deduction SEND par** (pehle accept par tha) → agla send khud reduced `cash_in_hand` dekhta hai → over-commit nahi hota.
- **Exactly-once:** accept/reject dono `.eq('status','pending').select()` se guarded (rowcount check) → trigger ek hi baar fire.
- **`greatest(0, …)`** reserved par → negative reserve nahi.
- **Ledger net-zero:** send `to_warehouse` (−), reject `refund` (+); accept par cash_in_hand nahi hilta isliye koi history nahi.
- **Reserved UI:** abhi sirf accountant **dashboard cash card** par (purple card, reserved chip). Aur jagah chahiye to add karna baaqi.

### Context: All Warehouses + Cash Transfer features (read-only samajh)
- **`accountant_all_warehouses`** — Supabase `warehouses` list (read-only). Tile tap → `AccountantWarehouseDashboardScreen(warehouseId)`. Yahi ka `accAllWarehousesProvider` send-cash dialog ke warehouse dropdown ko bhi feed karta hai.
- **`accountant_cash_transfer`** — `sendCash()` (pending insert) + `cash_transfers_screen` (read-only status list, date-range filter, `myCashTransfersProvider` / `warehouseCashTransfersProvider(id)`). Send dialog `accountant_warehouse_dashboard/.../send_cash_dialog.dart` mein hai.

---

## Global Cash Request Card + Offline Handling (Session 9) ⭐

> **Maqsad:** Accountant se aayi pending cash request pehle sirf dedicated **Cash Requests screen** (finance se `Navigator.push`) par cards ke roop mein dikhti thi — user doosri screen par ho to miss ho jati thi. Ab warehouse ki **HAR screen** ke top-right corner par ek **non-blocking card** dikhta hai (Accept/Reject), aur offline accept/reject ka hang bhi fix.

### Card (non-modal, top-right) — SideBar overlay
- **File:** `warehouse_cash_requests/presentation/widget/cash_request_dialog.dart` — class **`CashRequestCard`** (file naam wahi purana). Compact card: amount, "From", date, Reject/Accept.
- **Kahan render hota hai:** `core/widget/sidebar/sidebar_widget.dart` (warehouse shell `SideBar`) → naya **`_wrapWithCashCard(Widget child)`** — `ref.watch(pendingCashRequestsProvider)` + `Stack` + `Positioned(top:16, right:16, width:380)`. Dono return paths (Reports shell + normal layout) is se wrap hain.
- **Non-blocking:** `showDialog` (modal) navigation block karta — isliye **modal se overlay Stack card** par shift kiya. User peeche baaki screens/nav par navigate kar sakta hai.
- **Auto-hide + one-at-a-time:** accept/reject par realtime se pending list update → card khud gayab; agla pending ho to `list.first` (key `ValueKey(req.id)` se fresh state). Success par card `_busy` true hi rehta (double-tap rok) — realtime remove kar deta hai.
- **Suppress:** dedicated Cash Requests screen khuli ho to card nahi (wahan pehle se cards). Naya `cashRequestsScreenActiveProvider` (`StateProvider<bool>`) — screen `initState` par true, `dispose` par false.

### ⚠️ REALTIME zaroori (warna sirf dedicated screen par dikhta hai)
`pendingCashRequestsProvider` Supabase `.stream()` par hai. SideBar launch par subscribe karta hai (khali) → naya insert **live push** tabhi aata jab table `supabase_realtime` publication mein ho. Warna dedicated screen (fresh subscribe → initial snapshot) par to dikhta hai lekin global overlay par nahi. **Har naye DB par ye lazmi:**
```sql
ALTER PUBLICATION supabase_realtime ADD TABLE public.janghani_warehouse_cash_transfers;
```
(Source/prod DB par pehle se ON tha; migration se banaye naye table par manually add karna parta hai.)

### Offline accept/reject (hang fix)
- Pehle `accept()`/`reject()` par koi timeout nahi tha → offline mein Supabase update **HANG** (throw nahi karta) → button atak jata.
- Fix: `provider` mein shared **`_updateStatusGuarded()`** — Supabase update par **6s `.timeout()` + `_isNetworkError()`** (assign_stock pattern). Offline/timeout par friendly "Internet nahi — online hokar dobara koshish karein", request pending rehti, koi hang nahi. `pending`-guard + exactly-once barqarar.
- Sacha offline-accept mumkin nahi (janghani cash Supabase trigger par + realtime stream ko net chahiye) → block-with-message hi sahi.

### Files (Session 9)
| File | Change |
|---|---|
| `warehouse_cash_requests/presentation/widget/cash_request_dialog.dart` | Naya `CashRequestCard` (non-modal compact card; pehla modal `CashRequestDialog` replace) |
| `core/widget/sidebar/sidebar_widget.dart` | `_wrapWithCashCard()` (Stack overlay, top-right) — dono layouts wrap; purana `ref.listen`+`showDialog` hataya |
| `warehouse_cash_requests/presentation/provider/warehouse_cash_requests_provider.dart` | `_updateStatusGuarded()` (timeout+network), `_isNetworkError()`, naya `cashRequestsScreenActiveProvider` |
| `warehouse_cash_requests/presentation/screen/warehouse_cash_requests_screen.dart` | ConsumerStatefulWidget → suppress flag set/clear |

### ⚠️ Session 9 ke lessons (yaad rakho)
1. **`dispose()` mein `ref` use NAHI** — "Cannot use ref after widget disposed" throw hota. Notifier `initState` mein **capture** karo (`StateController<bool>? _activeCtrl`), `dispose` mein captured controller par `Future.microtask(() => ctrl.state = false)` (global StateProvider ka controller dispose ke baad bhi valid).
2. **Non-blocking overlay = `showDialog` nahi** — modal barrier navigation rokta. Declarative `Stack`+`Positioned`+`ref.watch` use karo (auto-update, auto-hide, non-blocking).
3. **`.stream()` global listener ko live inserts chahiye = REALTIME ON** (upar publication line). Warna sirf fresh-subscribe screens par snapshot dikhta.
4. **Card Scaffold ke bahar (Stack sibling)** → buttons ke liye khud `Material` root deना; `ScaffoldMessenger.of` MaterialApp ka root messenger use karta (snackbar chalti).

---

## Session 10 — Searchable dropdowns · Finance date filter · PO supplier-change balance fix · SubTotal→QTY ⭐

### 1. Searchable dropdowns (autofocus search)
- **Inventory screen** ([warehouse_stock_inventory_screen.dart](lib/features/warehouse/warehouse_stock_inventory/presentation/screen/warehouse_stock_inventory_screen.dart)) — **All Categories** + **All Companies** filter dropdowns ab searchable. `_CategoryFilterDropdown`/`_CompanyFilterDropdown` thin wrappers → shared **`_SearchableFilterDropdown`** (package-free `showMenu` + `_MenuSearchBody` autofocus TextField + live-filter list). Closed field ka look purane jaisa (border color: category=purple, company=green).
- **Stock Inventory dialog** ([stock_inventory_dialog.dart](lib/features/warehouse/warehouse_stock_inventory/presentation/widget/stock_inventory_dialog.dart)) — Category + Company `DropdownSearch` (package) ke `searchFieldProps: TextFieldProps` mein `autofocus: true`.
- **Purchase Invoice supplier** ([po_cart_panel.dart](lib/features/warehouse/purchase_invoice/presentation/widgets/purchase_invoice_widgets/po_cart_panel.dart)) — `DropdownSearch` mein `autofocus: true` + **filter fix**: pehle `filterFn` sirf `s.name` par match karta tha (list mein `company` prominent dikhti hai → "No Data Found"). Ab **name + company + phone** teeno par match.
> **DropdownSearch v7 (dropdown_search ^7.0.0):** search field autofocus ke liye `TextFieldProps(autofocus: true)`.

### 2. Warehouse Finance — Date range filter (default last 30 din)
- [warehouse_finance_repository.dart](lib/features/warehouse/warehouse_finance/data/warehouse_finance_repository.dart) `getTransactions()` mein `fromDate`/`toDate` params — **server-side** dynamic WHERE (`created_at >= from AND < to`), limit 1000.
- [Provider](lib/features/warehouse/warehouse_finance/presentation/provider/warehouse_finance_provider/warehouse_finance_provider.dart): state mein `fromDate`/`toDate`, default **last 30 din** (`today-29 → today`), `loadData()` range pass karta hai (pura "to" din inclusive = agli midnight se pehle), naya `onDateRangeChanged()`.
- [Screen](lib/features/warehouse/warehouse_finance/presentation/screens/warehouse_finance_screen/warehouse_finance_screen.dart): Transactions heading mein `_DateRangeField` (`showDateRangePicker`, `dd/mm/yyyy – dd/mm/yyyy`). Local day boundaries respect (Pakistan TZ). Summary cards (Today/Month) waise hi.

### 3. Purchase Invoice — PO update par supplier CHANGE = balance reconcile ⭐ (bug fix)
> **Masla:** already-received PO edit karke supplier badalne par naye supplier ka balance +amount nahi hota tha, purane ka -amount nahi hota tha.
- **Root cause:** `updatePO()` ka `alreadyReceived` ledger block sirf `UPDATE supplier_ledger SET amount WHERE po_id` karta tha — `supplier_id` nahi badalta tha. Trigger `fn_update_supplier_balance` (`COALESCE(NEW.supplier_id, OLD.supplier_id)`) sirf row ke (purane) supplier ko recompute karta → naya supplier untouched.
- **Fix** ([purchase_order_remote_datasource.dart](lib/features/warehouse/purchase_invoice/data/datasource/purchase_order_remote_datasource.dart) `updatePO` alreadyReceived block):
  1. Ledger `UPDATE` ab `supplier_id = @newSupplierId` bhi set karta hai (+ amount, same row id → **sync-safe**, `RETURNING id`) → trigger naye supplier ko +amount.
  2. Supplier badla → **purane supplier ka balance explicitly recompute** (`UPDATE suppliers SET outstanding_balance = SUM(...) WHERE id = @oldSupplierId`) — trigger UPDATE par sirf `NEW.supplier_id` chhuta hai.
  3. Edge: koi 'purchase' ledger row na ho → naye supplier ke liye INSERT (upsert fallback).
- Amount = `remainingAmount` (baqaya) — fully-paid PO par kuch move nahi (sahi). `becomingReceived`/draft paths unaffected.

### 4. Purchase Invoice — SubTotal → QTY auto (flip)
> Pehle subTotal dene par **price** derive hoti thi (`price = subtotal/qty`). Ab **qty** derive hoti hai (`qty = subtotal/price`, price fix).
- [purchase_invoice_provider.dart](lib/features/warehouse/purchase_invoice/presentation/provider/purchase_invoice_provider/purchase_invoice_provider.dart) — `customSubTotal` anchor mechanism wahi, sirf kya derive hota hai woh flip:
  - `updateSubTotal` → `qty = subTotal / price` + `customSubTotal` set. Price ≤ 0 par no-op.
  - `updatePurchasePrice` (subtotal anchor ON) → `qty = customSubTotal / newPrice` (subtotal preserve). Warna formula (`clearCustomSubTotal`).
  - `updateQuantity` → hamesha `clearCustomSubTotal` (qty anchor).
- [po_cart_row_widget.dart](lib/features/warehouse/purchase_invoice/presentation/widgets/purchase_invoice_widgets/po_cart_row_widget.dart) `_commitSub`: price ≤ 0 par subtotal revert + orange snackbar **"Pehle Purchase Price daalein"**.
- Qty **exact decimal** (Option A, fractional allowed) — `subtotal, price, qty` teeno consistent. Reload/save consistent (qty saved, unitCost=price, totalCost=subtotal).

---

## Session 11 — Store Customer Tab · Supplier Total Paid Card · PCS Calc Differentiation · Accountant Finance RPC ⭐

### 1. Store Detail — Customers tab (reuses accountant screen)
- **File:** [store_detail_shell.dart](lib/features/warehouse/link_stores/store_detail/presentation/screens/store_detail_shell.dart)
- `_kSections` mein "Customers" section add: `AccountantCustomerReportScreen(branchId: store.storeId)`.
- **Kyun safe:** `LinkedStoreModel.storeId` = accountant datasource ka `branchId` (`.eq('store_id', branchId)` — datasource comment: "store_id ke barabar").
- Accountant screen self-contained (Supabase + intl + url_launcher + pdf) — koi accountant-only auth/route dependency nahi. Sirf **import** kiya, kuch touch nahi.
- Rule "accountant touch nahi karna" respect — sirf reuse.

### 2. Supplier Report — Clear Balance card → Total Paid card
- **4 files touched:**
  - **Model:** `SupplierSummaryData` mein naya `totalPaid` field (required double).
  - **Local datasource:** `getSummary()` mein extra query `SUM(ABS(amount)) FROM supplier_ledger WHERE entry_type='payment'` — date-filter via existing `_dateWhere('created_at', ...)`.
  - **Remote datasource:** naya paginated helper `_fetchPayments(from, to)` — same date-boundary pattern as POs (gte from-midnight + lt to+1). `.abs()` sum kyunki `payToSupplier` payments negative amount se store hoti hain.
  - **Screen:** `_SummaryCardsRow` mein Clear Balance card → **Total Paid** (green, `Icons.payments_outlined`, badge "Payments"). `clearCount`/`hasBalanceCount` fields model mein preserved (dead — future cleanup).
- **Filter aware:** Overall / This Month / Custom — sab respect karta (existing filter pattern).

### 3. Purchase Invoice — PCS calc differentiation (Session 10 flip partially reverted for countable)
- Session 10 mein `updateSubTotal` par flip kiya tha (`qty = subTotal / price` — price anchor). Woh **KG/continuous** ke liye sahi tha.
- **Countable (pcs/box/pack/dozen/bottle/carton)** ke liye WAPAS purani logic: **`price = subTotal / qty` — qty anchor**. Iska matlab user PCS ke saath: qty type kare, phir subtotal type kare → **price auto-calculate**.
- **File:** [purchase_invoice_provider.dart](lib/features/warehouse/purchase_invoice/presentation/provider/purchase_invoice_provider/purchase_invoice_provider.dart) — 3 methods mein countable branch update:
  - `updateSubTotal` countable: `purchasePrice = newSubTotal / quantity` (qty > 0 required) + `customSubTotal` set (display crisp).
  - `updateQuantity` countable: `clearCustomSubTotal: true` (qty anchor → subtotal formula reactivate).
  - `updatePurchasePrice` countable: `clearCustomSubTotal: true` (price manual → subtotal formula).
- Header comment updated documenting new PCS behavior. Continuous branch UNTOUCHED.

### 4. Accountant Warehouse Finance RPC fix (Supabase-side, DB only) — ⚠️ affects accountant screen only, warehouse UI untouched
- `accountant_warehouse_finance_summary(p_warehouse_id)` RPC ka `total_expense` source change:
  - **Pehle:** `SUM(amount) FROM warehouse_cash_transactions WHERE entry_type='expense'` → salary rows (entry_type='salary') miss ho jati thi.
  - **Ab:** `SUM(amount) FROM warehouse_expenses WHERE deleted_at IS NULL` — includes salary kyunki `paySalary` (Session 7) `warehouse_expenses` mein head='Salary' row bhi banata hai.
- **Bonus:** `total_expense`, `total_cash_in/out`, `total_transactions` sab par **this-month filter** added — `>= DATE_TRUNC('month', NOW())` for date columns (`expense_date` warehouse_expenses, `created_at` cash_transactions). `cash_in_hand` untouched (balance point-in-time).
- **Dart untouched** — RPC return shape same, `AccFinanceSummary` model as-is.
- **Testing project applied.** Production pending user apply.

---

## Session 12 — Branch Inventory Balance workflow + Salary advance-cap fix ⭐⭐

> **Do saath ke masle hal:** (1) **Deleted products** ab counting/inventory listings mein nahi aate — do Supabase objects mein `deleted_at IS NULL` filter add. (2) **Balance workflow** ka Session-11 ka "delivered" design refine — Create Request mein Physical ki jagah **Delta editable**, saath **count date+time** dikhao, aur poori chain (branch write → warehouse show → reviewer queue → reports) ko **UTC-store + toLocal-display** par align.
>
> Feature ka pura foundation code ab implemented hai (jo Section B mein "pending" tha): `lib/features/warehouse/inventory_balance/` (create-batch panel, report panel, provider, models, remote datasource) + `lib/features/accountant/accountant_inventory_review/` (queue + history + reject dialog) + `lib/features/branch/inventory_management/` (branch counting). Applied stock deduction path abhi separate work item hai (branch acceptance par live stock adjust).

### 1. Deleted-products filter — Supabase RPC + view (2 objects)

**File / DB object impacted:**
- **RPC** `get_daily_counting_products(p_store_id, p_days, p_limit)` (used by [`branch/inventory_management/data/datasource/inventory_counting_datasource.dart`](lib/features/branch/inventory_management/data/datasource/inventory_counting_datasource.dart)) — do jagah `AND b.deleted_at IS NULL` add: (a) initial batch INSERT..SELECT par (deleted product batch mein hi na aaye), (b) return QUERY par (batch banne ke baad koi product delete ho jaye to bhi skip).
- **View** `linked_store_inventory_v` (used by [`warehouse/link_stores/inventory/data/datasources/linked_store_inventory_remote_datasource.dart`](lib/features/warehouse/link_stores/inventory/data/datasources/linked_store_inventory_remote_datasource.dart)) — `WHERE deleted_at IS NULL` add. Isse warehouse ke **linked store inventory** screen mein list, chip counts (all/low/out) sab correct — deleted products bahar.

Dart code untouched — sirf DB-side migrations lage. Naye deployments ke saath ye migrations chalane zaroori.

### 2. Daily counting batch size 100 → 120

- [`branch/inventory_management/data/datasource/inventory_counting_datasource.dart`](lib/features/branch/inventory_management/data/datasource/inventory_counting_datasource.dart) — `_pageSize = 120`. Client is value ko RPC ka `p_limit` param mein pass karta hai, isliye server-side batch bhi 120 ka banega (RPC default `100` chhera nahi — client override kar raha hai).
- [`inventory_counting_provider.dart`](lib/features/branch/inventory_management/presentation/provider/inventory_counting_provider.dart) + [`inventory_counting_screen.dart`](lib/features/branch/inventory_management/presentation/screen/inventory_counting_screen.dart) — comments/labels 100 → 120 ("Load Next 120", "120 products counted!").
- **Note:** Aaj ka batch agar 100 ka pehle bana chuka ho to `inventory_counting_batch` ki purani rows kal tak preserve — kal se 120 wale batch banenge.

### 3. Inventory Balance — **Delta editable, Physical read-only** (semantic swap)

**Kyun swap hua:** Balance workflow ka semantic hi `stock_after = current_system_now + delta` hai. Physical = branch ki count evidence (immutable), warehouse ka faisla "kitna adjust karna hai" ka hai (delta). Pehle physical stepper tha jo effectively branch ka count over-write karta — non-honest UX + weak audit trail.

**Files:**
- [`create_batch_panel.dart`](lib/features/warehouse/inventory_balance/presentation/widgets/create_batch_panel.dart) — `_ItemCard` mein 3-col stats:
  - **SYSTEM** (read-only, count-time snapshot)
  - **PHYSICAL** (read-only, branch ka count)
  - **DELTA** — naya `_DeltaStepper` (signed +/-, color-coded green+/red-, **negative allowed** — free range, no lower clamp). Purana `_NumberStepper` remove.
- [`inventory_balance_provider.dart`](lib/features/warehouse/inventory_balance/presentation/provider/inventory_balance_provider.dart) — `CreateBatchState.overrides: Map<String, double>` ka semantic **swap**:
  - Pehle: `overrides[countingId] = physical qty`
  - **Ab:** `overrides[countingId] = DELTA` (warehouse ka override adjustment)
  - `submit()` mein: `physical = row.physicalStock` (immutable), `delta = overrides[id] ?? (physical - system)`.
- Summary tiles, view-filter chips, sticky footer sab **delta-override** semantic par recompute karte hain (per-row `delta = state.overrides[r.countingId] ?? (r.physicalStock - r.systemStock)`).

### 4. Count date + time visible per product (Create Request card)

- [`inventory_balance_remote_datasource.dart`](lib/features/warehouse/inventory_balance/data/datasource/inventory_balance_remote_datasource.dart) — `fetchPendingCounts` select mein `updated_at` add + `.order('updated_at', ...)`. `PendingCountRow.countedAt` ab `updated_at ?? counted_date` se populate (pehle sirf `counted_date` — date-only, midnight aata tha).
- [`create_batch_panel.dart`](lib/features/warehouse/inventory_balance/presentation/widgets/create_batch_panel.dart) `_ItemCard` mein niche 🕐 footer: **`Counted: 12 Sep 2026, 2:30 PM`** (`_fmtDateTime` helper, always `.toLocal()`).

### 5. UTC-store + toLocal-display pattern (poori time chain fix)

**Root problem:** Branch counting side `DateTime.now().toIso8601String()` (naive local) likh raha tha → Supabase `timestamptz` UTC assume karta tha → naye rows ~5 hrs off (PKT vs UTC). Display side bhi `.hour`/`.minute` directly use ho rahe the without `.toLocal()`.

**Fix pattern (write UTC, display local) — poori inventory balance chain par apply:**

| Where | File | Change |
|---|---|---|
| Branch write | [`inventory_countting_model.dart`](lib/features/branch/inventory_management/data/model/inventory_countting_model.dart) `toMap()` | `updatedAt.toUtc().toIso8601String()` (Z suffix) |
| Reviewer write | [`inventory_review_remote_datasource.dart`](lib/features/accountant/accountant_inventory_review/data/datasource/inventory_review_remote_datasource.dart) | pehle se `DateTime.now().toUtc().toIso8601String()` — sahi ✅ |
| Warehouse batch header display | [`balance_report_panel.dart`](lib/features/warehouse/inventory_balance/presentation/widgets/balance_report_panel.dart) `_fmtDate()` | `d.toLocal()` pehle, phir `hour`/`minute`/AM/PM |
| Reviewer queue batch line | [`review_queue_panel.dart`](lib/features/accountant/accountant_inventory_review/presentation/widget/review_queue_panel.dart) | naya top-level `_fmtLocal(d)` helper (`d.toLocal()` + local date+time compact), header line ab `name · date-time · timeAgo` teeno saath |
| Create Request count footer | [`create_batch_panel.dart`](lib/features/warehouse/inventory_balance/presentation/widgets/create_batch_panel.dart) `_ItemCard._fmtDateTime()` | `d.toLocal()` |
| Branch inventory counting report | [`inventory_counting_report_screen.dart`](lib/features/accountant/branch_reports/inventory_counting/presentation/screen/inventory_counting_report_screen.dart) | web table + mobile card "Counted On" `DateFormat('dd MMM yyyy · hh:mm a').format(record.updatedAt.toLocal())` (pehle sirf `countedDate` date-only, isliye time hamesha 00:00 aata tha) |
| `timeAgo` extension | [`app_extention.dart`](lib/core/extension/app_extention.dart) | ab `DateTime.now().toUtc().difference(toUtc())` + negative-safe (future timestamp par "Just now") |

**Rule going forward (yaad rakho):**
1. Supabase `timestamptz` par likhna hai to hamesha `DateTime.now().toUtc().toIso8601String()` (Z suffix).
2. Display se pehle hamesha `.toLocal()` — `d.hour`, `d.day`, format helpers sab ko local-normalized DateTime do.
3. `timeAgo` (difference-based) tz-safe, lekin caller ko UTC-normalized DateTime ho to consistent rehta.

### Files (Session 12)

**DB (Supabase):**
- RPC `get_daily_counting_products` — deleted filter (2 jagah)
- View `linked_store_inventory_v` — `WHERE deleted_at IS NULL`

**Branch:**
- [`inventory_counting_datasource.dart`](lib/features/branch/inventory_management/data/datasource/inventory_counting_datasource.dart) — pageSize 100→120
- [`inventory_counting_provider.dart`](lib/features/branch/inventory_management/presentation/provider/inventory_counting_provider.dart) — comment update
- [`inventory_counting_screen.dart`](lib/features/branch/inventory_management/presentation/screen/inventory_counting_screen.dart) — labels 100→120
- [`inventory_countting_model.dart`](lib/features/branch/inventory_management/data/model/inventory_countting_model.dart) — `updated_at` UTC ISO

**Warehouse inventory_balance:**
- [`inventory_balance_remote_datasource.dart`](lib/features/warehouse/inventory_balance/data/datasource/inventory_balance_remote_datasource.dart) — `updated_at` select + `countedAt`
- [`inventory_balance_provider.dart`](lib/features/warehouse/inventory_balance/presentation/provider/inventory_balance_provider.dart) — overrides = delta, submit() semantic
- [`create_batch_panel.dart`](lib/features/warehouse/inventory_balance/presentation/widgets/create_batch_panel.dart) — DELTA stepper + PHYSICAL read-only + count time footer + `_DeltaStepper` widget; `_NumberStepper` removed
- [`balance_report_panel.dart`](lib/features/warehouse/inventory_balance/presentation/widgets/balance_report_panel.dart) — `_fmtDate` toLocal

**Accountant:**
- [`review_queue_panel.dart`](lib/features/accountant/accountant_inventory_review/presentation/widget/review_queue_panel.dart) — `_fmtLocal` + queue header line
- [`inventory_counting_report_screen.dart`](lib/features/accountant/branch_reports/inventory_counting/presentation/screen/inventory_counting_report_screen.dart) — updatedAt + time format (2 places)

**Core:**
- [`app_extention.dart`](lib/core/extension/app_extention.dart) — `timeAgo` UTC-normalized

### 6. Salary advance-cap bypass — FIX (regression from Session 7 design)

> **Bug:** Employee ka `max_advance_percent` set ho (e.g. 20% → max 6,000 out of 30,000), phir bhi **current month** mein full 30,000 pay ho jata tha — cap silently bypass.
>
> **Root cause** ([`pay_salary_dialog.dart:46-50`](lib/features/warehouse/employee/presentation/widgets/pay_salary_dialog.dart:46) — auto-type logic pehle):
> ```dart
> _type = s.month.isAfter(currentMonth) ? advance : salary;
> // → sirf FUTURE month = advance
> // → current + past = salary (cap check bypass)
> ```
> Session 7 mein "current = Salary" jaan-bujh kar kiya tha (documented rationale: *"month-end full salary advance-cap par block na ho"*), lekin nateeja: mahine ke first day se hi full salary paid ja sakti thi, advance % ka koi matlab nahi tha.

**Fix (Session 12) — with 20-tareekh cutoff:** current month **20 tareekh se pehle** = Advance (cap enforced), **20 ya baad** = Salary (full pay allowed).

```dart
const int kFullSalaryDayCutoff = 20;  // top-level constant, easy tune
...
final isCurrent       = s.month.year==currentMonth.year && s.month.month==currentMonth.month;
final currentUnlocked = isCurrent && now.day >= kFullSalaryDayCutoff;
_type = (s.month.isBefore(currentMonth) || currentUnlocked)
    ? SalaryPaymentType.salary
    : SalaryPaymentType.advance;
```

**3 cases table:**
| Month | Aaj ki date | Type | Cap |
|---|---|---|---|
| Past | — | Salary | Koi cap nahi |
| **Current** | **>= 20** | **Salary** | **Koi cap nahi (full pay)** |
| **Current** | **< 20** | **Advance** | **% cap lagega** |
| Future | — | Advance | % cap lagega |

**AUTO-type badge subtitle** dynamic — cutoff value inline show karta hai (`20 tareekh se ya mahina khatam hone ke baad payable`).

**Tune karna hai to sirf constant badlo:** [`pay_salary_dialog.dart`](lib/features/warehouse/employee/presentation/widgets/pay_salary_dialog.dart) top pe `kFullSalaryDayCutoff` (default 20). Badge text bhi automatically iski value use karta hai.

**File:** [`pay_salary_dialog.dart`](lib/features/warehouse/employee/presentation/widgets/pay_salary_dialog.dart) — 3 blocks: top-level constant + `initState` type logic + badge subtitle.

### ⚠️ Session 12 lessons (yaad rakho)

1. **Supabase timestamptz strictly UTC**: dart `DateTime.now().toIso8601String()` **naive** hai (no `Z`, no offset) → Postgres us naive value ko UTC treat karta → local time silently shifted by TZ offset. Hamesha `.toUtc().toIso8601String()`.
2. **Dart parse behavior:** `DateTime.parse('2026-09-12T14:30:00')` → LOCAL. `DateTime.parse('2026-09-12T14:30:00Z')` → UTC. Supabase timestamptz mostly `+00:00` ke saath aata hai → parse UTC-marked deta → `.hour` UTC hour deta → display UTC dikha deta. Fix: `.toLocal()` display se pehle.
3. **Existing batches purane semantic ke saath immutable rehte hain** — feature swap sirf naye batches par lagta (jo bane the physical-override wale unke data pehle se `physicalStock` mein hai; ab display consistent hoga kyunki dono values `physical_stock` DB column se hi aati hain, sirf editing flow badla).
4. **`counted_date` vs `updated_at`:** `counted_date` sirf DATE (yyyy-mm-dd) hai — filter/grouping ke liye theek, actual timestamp ke liye NAHI. Actual time hamesha `updated_at` se lo.

---

## Session 13 — Link Stores → Branch Reports · Transfer Record Price Fix ⭐

### 1. Link Stores card tap → `BranchReportListScreen`
> **Change:** Warehouse app mein "Link Stores" screen par kisi store card ko tap karne se ab wo store ki **17 branch reports** wali shell khulti hai (accountant ki `BranchReportListScreen`) — pehle apni ~2-section `StoreDetailShell` (Inventory + Customers) khulti thi.

- **File:** [`linked_stores_screen.dart`](lib/features/warehouse/link_stores/presentation/screens/linked_stores_screen.dart)
  - `onTap` builder: `StoreDetailShell(store: ...)` → `BranchReportListScreen(branchId: store.storeId)`
  - Import swap: `store_detail/presentation/screens/store_detail_shell.dart` → `accountant/branch_reports/branch_report_list_screen.dart`
- **Contract:** `storeId` (linked_stores.store_id) → `branchId` — accountant screens ka standard (jaise `accountant_customer_datasource` mein `.eq('store_id', branchId)`).
- **Cleanup:** [`store_detail_shell.dart`](lib/features/warehouse/link_stores/store_detail/presentation/screens/) **DELETE** — kahin aur reference nahi tha. Parent folder (`store_detail/`) khali reh gaya but as-is chhoda hai (`git` empty dirs track nahi karta).
- **Note:** `AccountantCustomerReportScreen` ka jo tab pehle `StoreDetailShell` mein tha, wo ab `BranchReportListScreen` ki 17 reports mein "Customer Report" ke naam se accessible hai — cheez gum nahi hui, sirf superset shell dikha rahe hain.
- Rule "accountant touch nahi karna" respect — sirf **import + navigator push** kiya. Accountant code untouched.

### 2. Accountant Stock Transfer Record — items price 0 fix
> **Bug:** Har transfer expand karo → items ke saath `qty × Rs 0.00` dikha raha tha, qty sahi thi lekin price hamesha 0.
>
> **Root cause:** Model `unit_cost` column read kar raha tha `stock_transfer_items` se, lekin production data mein **4915/4915 rows (100%)** par `unit_cost = 0/NULL` hai. Warehouse-side assign_stock flow historically sirf `purchase_price` + `sale_price` + `total_cost` populate karta hai; `unit_cost` column exist to karta hai lekin insert path mein set nahi hota (verified with Supabase aggregate query).

**Fix — Option A applied (simple, no data migration):**

| File | Change |
|---|---|
| [`accountant_transfer_remote_datasource.dart`](lib/features/accountant/accountant_stock_transfer_record/data/datasource/accountant_transfer_remote_datasource.dart) | `stock_transfer_items` select: `unit_cost` → `purchase_price` |
| [`accountant_transfer_model.dart`](lib/features/accountant/accountant_stock_transfer_record/data/model/accountant_transfer_model.dart) | `AccTransferItemModel.unitCost` field rename → `purchasePrice`, parse `map['purchase_price']` |
| [`accountant_stock_transfer_record_screen.dart`](lib/features/accountant/accountant_stock_transfer_record/presentation/screen/accountant_stock_transfer_record_screen.dart) line 622 | Display: `item.unitCost` → `item.purchasePrice` |

**Baaqi options** (documented for future ref):
- **Option B (data migration):** assign_stock ka insert path mein `unit_cost = purchase_price` bhi set, phir one-time `UPDATE stock_transfer_items SET unit_cost = purchase_price` — zyada work, 2 apps + cleanup.
- **Option C (sale price display):** `unitCost` → `salePrice` — agar business intent customer-facing rate dikhana ho.

**Choice reasoning:** Option A minimal + surgical — sirf accountant read layer badla, warehouse write flow untouched, koi migration nahi. 70 rows par `purchase_price` bhi 0 hai (pre-existing data quality issue, separate investigation).

### ⚠️ Session 13 lessons

1. **Data column bug pakadne ka pattern:** UI zero dikha rahi hai → Supabase par direct aggregate query (`COUNT(*) FILTER (WHERE col = 0 OR col IS NULL)`) chalao. Column-wise zero-ratio se pata chal jata konsa column populate nahi hota vs read galat.
2. **Naming consistency vs safety:** Field `unitCost` rename kiya `purchasePrice` — thoda intrusive lag sakta lekin future readers ke liye clear (naam column reality reflect karta). Provider/repository mein koi aur reference nahi tha → safe rename.
3. **"Superset UI" pattern:** Existing 2-section shell (`StoreDetailShell`) delete kar diya kyunki 17-report shell (`BranchReportListScreen`) ne functionally cover kar liya (Inventory Report + Customer Report + 15 more). Zero functionality loss, actually gain.

---

## Session 14 — Inventory Balance URL-length gateway 400 fix ⭐

> **Bug:** Warehouse app par production computer par, Store 1 (empty counting) → sahi "koi pending count nahi" message dikha. **Store 2 (641 distinct products in last 7 days)** → error: `Load nahi hui: PostgrestException (message: Bad Request, code 400, details: Bad Request, hint: null)`.
>
> Internet ka masla NAHI — `PostgrestException` guarantee karta ki HTTP request server tak pohanchi aur server ne response bheji (agar network fail hoti to `SocketException`, `TimeoutException`, `HandshakeException` aati).

### Root cause
[`inventory_balance_remote_datasource.dart`](lib/features/warehouse/inventory_balance/data/datasource/inventory_balance_remote_datasource.dart) — `fetchPendingCounts()` mein doosri Supabase call:
```dart
.from('warehouse_products')
    .select('id, name, sku, selling_price')
    .inFilter('id', pids);   // ← saare product IDs URL mein
```
`.inFilter()` sab UUIDs ko URL query string mein daalta hai:
```
?id=in.(uuid1,uuid2,...,uuid641)&select=...
```
Har UUID 36 chars + comma = ~37 chars. **641 × 37 ≈ 23,700 chars**. Plus base URL, headers.

**Supabase gateway (Kong)** ka URL length limit ~8KB. 23KB URL par gateway 400 return karta (generic "Bad Request" — PostgREST ka structured error nahi, isliye code = "400" HTTP status jaisa, aur hint null).

### Diagnosis approach (yaad rakho)
1. Empty state kaam kare, data state fail kare → **kisi second-step query** ka issue
2. `PostgrestException` prefix + generic "Bad Request" body → **gateway rejection** (PostgREST/Postgres se pehle Kong ne rok liya)
3. Supabase par SQL-level query manually run karke check karo — agar wo work karti hai lekin app fail → HTTP/URL layer ka masla, SQL ka nahi

### Fix — Option A (chunk pattern)

[`inventory_balance_remote_datasource.dart:70-96`](lib/features/warehouse/inventory_balance/data/datasource/inventory_balance_remote_datasource.dart:70)

```dart
const chunkSize = 200;  // ~200 UUIDs × 37 = ~7.4KB URL (safe headroom vs 8KB limit)
final products = <Map<String, dynamic>>[];
try {
  for (var i = 0; i < pids.length; i += chunkSize) {
    final end   = (i + chunkSize < pids.length) ? i + chunkSize : pids.length;
    final chunk = pids.sublist(i, end);
    final res = await _client
        .from('warehouse_products')
        .select('id, name, sku, selling_price')
        .inFilter('id', chunk);
    products.addAll((res as List).cast<Map<String, dynamic>>());
  }
} on PostgrestException catch (e) {
  if (e.code == 'PGRST205') return const [];
  rethrow;
}
```

### Options considered
| Option | Trade-off | Verdict |
|---|---|---|
| **A. Chunk in Dart** | 4-5 requests instead of 1, +150ms latency; no DB change; instant ship | ✅ Chosen |
| **B. Server-side VIEW/RPC** | 1 request, faster; Supabase migration + local schema sync; deployment ceremony | Overkill for 2-table lookup |

**Reasoning:** Urgent shipment needed (warehouse broken), Session 3 mein already `.range()` paginated pattern precedent hai, minimal Dart-only change, easy rollback, latency negligible for report screens.

### Scaling notes
- 10K products bhi handle: 50 chunks × ~50ms = ~2.5 sec total (still acceptable for weekly review)
- `chunkSize = 300` bhi safe hai (~11KB URL — most gateways up to 10-12KB allow), lekin 200 par comfortable headroom
- Same pattern doosri jagah bhi apply kar sakte hain agar kabhi `.inFilter()` par 200+ IDs bhejni hon (`fetchBatchesByIds` par abhi bhi risk hai — 500+ batches ho jayen to)

### ⚠️ Session 14 lessons
1. **`.inFilter()` par item count par nazar rakho** — 100 tak safe, 200 borderline, 500+ crash. Chunk banake bhejo agar count dynamic ho.
2. **PostgrestException != internet issue** — network failures Flutter mein alag exception classes throw karti hain. `PostgrestException` = HTTP round trip successful, server-side rejection.
3. **Test with realistic data volumes** — testing DB mein 250 rows use kar rahe the, but production mein 641+ products per store aa gaye. Bug tab tak nahi mila jab tak scale par nahi chalaya.

**File touched:** [`inventory_balance_remote_datasource.dart`](lib/features/warehouse/inventory_balance/data/datasource/inventory_balance_remote_datasource.dart) (1 file, ~15 lines)

---

## Session 15 — Supplier bug fixes · Supplier Payment REVERSE · Schema v3.11 ⭐⭐

> **Maqsad:** Supplier feature ke 4 asli bugs theek kiye, phir ledger mein galat **manual payment ko reverse** karne ka feature banaya (edit ki jagah ULTI entry — purani rows kabhi update nahi hoti). Edit Supplier mein balance edit band kiya. Schema **v3.10 → v3.11** (charon DB par migration verified).

### 1. Supplier bug fixes (4)
| # | Bug | Fix | File |
|---|---|---|---|
| 1 | `errorMessage` kabhi clear nahi hota tha (`errorMessage ?? this.errorMessage` → `null` pass karna bekaar) → ek error ke baad Edit dialog hamesha error dikhata, band nahi hota | `SupplierState` + `SupplierDetailState` `copyWith` mein **`clearError: bool`** flag; har action shuru par `clearError: true` | `supplier_provider.dart`, `supplier_detail_provider.dart` |
| 2 | **Purchase Return POs** list ke "Total Purchase" + Orders count mein gin rahe the (return bhi `status='received'` se save hota hai) | `po_agg` mein `AND po_type = 'purchase'` | `supplier_repository.dart` `_selectQuery` |
| 3 | Payment ke baad detail screen **stale** `widget.supplier` use karti thi → top bar purana + agle Pay dialog ka overpay check purane balance par | Detail screen supplier **`supplierProvider` se** `select` karti hai (`widget.supplier` sirf fallback); naya **`SupplierNotifier.refreshSupplier(id)`** (sirf ek supplier `getById`, `isLoading` set nahi) — Pay/Reverse dialog success par call | `specific_supplier_detail_screen.dart`, `supplier_provider.dart`, `pay_outstanding_dialog.dart` |
| 4 | Payment **atomic nahi** tha (ledger insert + cash entry alag) + detail provider mein **duplicate** payment SQL + provider error **nigal** leta tha (fail par bhi green snackbar) | `payToSupplier` ab **`runTx`**: supplier `FOR UPDATE` lock + **fresh-balance overpay guard** + ledger + cash (SAME tx). Detail provider ka duplicate code hata ke repo call; error **rethrow** | `supplier_repository.dart`, `supplier_detail_provider.dart`, `warehouse_finance_repository.dart` |

- **Finance repo `Session? session` param:** `getOrCreate`, `_insertTransaction`, `addSupplierPayment` ab optional caller-transaction lete hain (baaki callers unchanged). ⚠️ `runTx` ke andar `conn.execute` (tx nahi) mat chalao — single connection par deadlock.

### 2. Supplier Payment REVERSE (naya feature) ⭐
**Kyun edit nahi, reverse:** purani cash row ki amount badalne se `cash_in_hand_before/after` chain toot jati (Known Issue A wala bug) + history mit jati + sync risk. Isliye **reversal-entry pattern** — purani rows untouched, nayi ULTI entry.

**User flow:** Supplier → Ledger History → manual payment row par **↺ Reverse** → `ReversePaymentDialog`:
- Galat payment info (amount, date, note)
- **Sahi amount (optional)** — diya to usi transaction mein nayi sahi payment bhi (user ko "edit" jaisa lagta hai); khali = sirf reverse
- **Wajah*** (required, min 5 chars) → ledger notes `Reversal: <wajah>`
- **Preview:** supplier balance + cash in hand `pehle → baad`

**Example:** galti se 50,000 (5,000 ki jagah) → Reverse + sahi amount 5,000 → balance/cash aise jaise sirf 5,000 diya ho. Ledger: `Payment −50,000 [REVERSED]` · `Payment Reversal +50,000` · `Payment −5,000`.

**`SupplierRepository.reversePayment({ledgerId, reason, correctAmount, userId, userName})` — ek `runTx`:**
1. Original ledger row `FOR UPDATE` + validate: `entry_type='payment'`, **`po_id IS NULL`** (PO wali payment ka `paid_amount` PO par hai → Purchase Invoice edit se theek hoti hai), pehle se reversed nahi
2. Supplier lock → ledger **`payment_reversal`** (+amount, `reversal_of = original id`) → trigger balance wapas barhata
3. Cash **`supplier_payment_reversal`** (+amount) via naya `WarehouseFinanceRepository.addSupplierPaymentReversal(session: tx)` → trigger cash wapas
4. `correctAmount > 0` → shared private **`_insertPaymentTx`** (payment + supplier_payment, overpay guard) — `payToSupplier` bhi yahi helper use karta hai
- Private helpers: `_lockSupplier(tx, id)` → `({name, balance})` record; `_insertPaymentTx(tx, ...)`

**UI:**
- `LedgerEntryRow`: naya `onReverse` callback + **Action** column (`kLedgerHeaders`); Reverse button sirf `entry.canReverse` par; reversed payment → opacity 0.55 + **REVERSED** badge + amount line-through; `payment_reversal` row info color + undo icon
- `SupplierLedgerEntry`: `reversalOf`, `isReversed` (provider `reversal_of` set se compute), `canReverse`, labels `opening`/`payment_reversal`
- Detail "Total Paid" query `IN ('payment','return','payment_reversal')` (SUM net)

**Finance + Reports (reversal = cash OUT se MINUS, cash in NAHI):**
- `CashTransactionModel.isInflowType(type)` (cash_in + reversal) → `_insertTransaction` balanceAfter + `isCashIn` display (+ hara); label "Payment Reversal"
- Finance `getSummary` today/month out: reversal `-amount`; `getTransactions` supplier-name JOIN reversal bhi; "Supplier Pay" filter tab reversals bhi dikhata
- Cash Flow report local (`_signedOut` SQL) + remote (`_signedOut()` Dart mirror): summary/monthly out net; **typeBreakdown mein reversal → `supplier_payment` NET** (isse Cash Flow "Paid to Supplier" + Overview dono khud sahi)
- Supplier report local + remote "Total Paid": `payment − payment_reversal`
- **`created_at = clock_timestamp()`** — har cash insert (`_insertTransaction`) + reversal/payment ledger inserts. Wajah: ek transaction mein `now()` sab rows ko SAME time deta → reversal aur sahi payment ka order ulta dikh sakta tha

### 3. Edit Supplier — balance edit BAND
- `edit_supplier_dialog.dart`: Outstanding Balance field **`enabled: false`** (sirf show) + helper "Balance yahan edit nahi hota — ledger se payment / reverse karein"
- Save par `updateSupplier(updated)` — **newBalance pass NAHI** → koi `adjustment` ledger entry nahi. Balance ab sirf ledger se badalta (Pay / Reverse / PO)
- `SupplierNotifier.updateSupplier` ka `newBalance`/`adjustBalance` path code mein hai lekin ab kahin se call nahi hota

### 4. Schema v3.11 — migration (charon DB par run + verified ✅)
**File:** `…/zero_start_schema/supplier_payment_reversal_migration.sql` (idempotent)
1. `supplier_ledger.reversal_of uuid` + **`uq_sup_ledger_reversal_of`** UNIQUE partial index (`WHERE reversal_of IS NOT NULL`) → double-reverse DB level par block. FK jaan-bujh kar NAHI (sync row-order)
2. `supplier_ledger_entry_type_check` + `'payment_reversal'`
3. `cash_transactions_entry_type_check` + `'supplier_payment_reversal'` (`amount > 0` CHECK untouched → isliye alag type chahiye tha)
4. `fn_update_cash_in_hand()`: `supplier_payment_reversal → +amount`
- CHECK names DB-to-DB alag ho sakte → DO-block `entry_type` wala koi bhi CHECK drop karke naya add. Production par **`BEGIN … COMMIT`** mein chalaya

| DB | Status |
|---|---|
| Local testing | ✅ cash 17,444.61 = recomputed |
| Supabase testing | ✅ |
| Production local | ✅ cash 101,689.44 = recomputed (`postgres` user se — `supplier_ledger` owner postgres) |
| Supabase production | ✅ (Supabase par cash trigger nahi — `cash_in_hand` local se sync) |

- **v3.11 zero-start schema** export (schema-only) — v3.10 se farq: migration + 3 `inventory_balance_*` tables (jo v3.10 file mein MISS thin). Production schema v3.11 se line-by-line match ✅ (sirf owner/ACL metadata farq)

### ⚠️ Session 15 lessons (yaad rakho)
1. **Naya column query mein = migration PEHLE.** Local DB par migration ke baghair ledger query (`sl.reversal_of`) fail → `Future.wait` ki wajah se ledger + POs + summary **teeno khali** ("Koi ledger entry nahi"). Screen `errorMessage` nahi dikhati → masla chhup gaya.
2. **Order:** Supabase migration → local migration → naya build. Supabase par column/type na ho to sync upsert fail.
3. **pgAdmin backup = "Only schema"** — warna zero-start file mein saara data (users ke password hashes bhi) aa jata (v3.11 pehli export 931 KB thi).
4. **Duplicate trigger `trg_update_outstanding`** (`supplier_ledger`) — `trg_supplier_balance` jaisa hi kaam; data par koi asar nahi (sirf extra UPDATE). Hatana optional.
5. **Accountant side untouched:** accountant screens `payment_reversal` raw text dikha sakti hain; `accountant_warehouse_finance_summary` RPC reversal ko cash out gin sakta hai. `v_daily_summary` view update nahi kiya (app mein use nahi).

### Files (Session 15)
**Supplier:** `supplier_repository.dart` · `supplier_provider.dart` · `supplier_detail_provider.dart` · `supplier_detail_models.dart` · `supplier_detail_widgets.dart` · `specific_supplier_detail_screen.dart` · `pay_outstanding_dialog.dart` · `edit_supplier_dialog.dart` · **naya** `reverse_payment_dialog/reverse_payment_dialog.dart`
**Finance:** `warehouse_finance_repository.dart` · `warehouse_finance_model.dart` · `warehouse_finance_provider.dart` · `warehouse_finance_screen.dart`
**Reports:** `cash_flow_report_local_datasource.dart` · `cash_flow_report_remote_datasource.dart` · `cash_flow_report_models.dart` · `supplier_report_local_datasource.dart` · `supplier_report_remote_datasource.dart` · `supplier_report_models.dart`
**DB:** `supplier_payment_reversal_migration.sql` · `warehouse_zero_start_schema_v3.11.sql`

### Baaqi (supplier feature — nahi kiye)
- `softDelete` / `toggleStatus` `is_synced = false` set nahi karte (verify: trigger karta hai ya nahi)
- Supplier list vs detail "Total Purchase" alag formulas (list = received purchase POs; detail = saare POs)
- Dead code: `supplier_dummy_data.dart`, `supplier_detail_dummy_data.dart`, `supplierProvider.payOutstanding`, unused `fromMap`s
- PO detail dialog raw `toString()` amounts (`pkrFormat` nahi)
- Detail screen par `errorMessage` display (fail hone par khali list ki jagah error dikhe)

---

## Session 16 — Inventory Balance: analysis · store-apply bug doc · warehouse fixes · date filter ⭐

> **Maqsad:** Inventory Balance feature (warehouse side) poora padha, store "apply" step ka bug pakda (store developer ka kaam — doc share kiya), aur warehouse side ke 2 bugs + Create Request mein date filter / latest-first sort.

### 1. Feature flow (samajh — 3 roles)
```
Store counting (Supabase inventory_counting)
  → WAREHOUSE Create Request: batch + items LOCAL DB (review_pending) → sync → Supabase
  → REVIEWER (accountant, Supabase): Accept → branch_pending | Reject → reviewer_rejected
  → STORE (Supabase RPC + store local DB): Accept → applied (stock update) | Reject → branch_rejected
```
- Warehouse har item ke saath `system_stock_at_count`, `physical_stock` (store ki ginti, read-only), `delta` (warehouse ka faisla, stepper se override) save karta hai.
- Reviewer sirf status + reviewer fields badalta hai — stock numbers nahi chhoota.
- Sync one-way (local → Supabase) → warehouse local DB mein status hamesha `review_pending`; History tab **Supabase se** padhta hai.

### 2. ⚠️ Store-apply bug (STORE side — doosre developer ka, hum NAHI chhooté)
- Store Accept par **dono jagah** `stock = physical_stock` (absolute) — `delta` istemal hi nahi hota:
  - Supabase RPC `apply_inventory_balance_item` — `supabase/migrations/2026_09_15_inventory_balance_apply_absolute.sql`
  - Store local `applyLocalStockCount()` — `lib/features/branch/inventory_balance/data/datasource/branch_inventory_balance_datasource.dart`
- Pehle (`2026_09_13_inventory_balance_branch_apply.sql`) `v_current + delta` tha; **Shahabmustafa** ne commit `1e2b58f` (16 Sep 2026) mein absolute kiya (wajah: live stock pehle se ghalat/minus tha).
- **Asar:** (A) warehouse ka delta override stock par lagta hi nahi; (B) ginti ke baad ki sales nazar-andaz → stock **zyada** dikhta (Somwar gine 7, Budh 2 bike, Jumma Accept → 7, sahi 5).
- **Tajweez (Option 1):** dono jagah wapas `live stock + delta` (`stock = stock + $delta` local). Option 3 (ginti + baad ki movement) future.
- Warehouse + reviewer data **sahi** bhejte hain — masla sirf store ke Accept par.
- **Doc (doosre developer ke saath share kiya):** "Inventory Balance — Store Apply Bug (Delta vs Physical)" — https://claude.ai/code/artifact/7ce71763-6903-4801-862f-a1b5bb9ff827

### 3. Warehouse fixes
| # | Bug | Fix | File |
|---|---|---|---|
| 2 | `submit()` ke baad state reset → `pendingCountsProvider('')` (khaali store) invalidate + screen khud **pehle store** par chali jati | `storeId` save se pehle capture; success par **wahi store** selected (filter/sort/date qaim); usi store ki list invalidate | `inventory_balance_provider.dart` |
| 4a | History `fetchItems` `limit(500)` → zyada items chupchaap katte (KPI kam); `fetchBatchesByIds` bina chunk → 200+ IDs par gateway 400 | `fetchItems` `.range()` 1000-pages (+ `id` tie-breaker), `limit` → optional `maxRows` (default: sab); batch IDs 200-200 chunks | `inventory_balance_remote_datasource.dart`, `inventory_balance_repository.dart` |

### 4. Create Request — date filter + latest-first (naya)
- **Default sort = `CreateSortMode.recent`** (latest ginti upar; pehle impactDesc).
- Left sidebar mein **DATE** section (`_CountDateRangeField`, `showDateRangePicker`, aaj tak) — default **last 7 din** (`today − 7` → today, pehle ke `daysBack: 7` jaisa).
- `CreateBatchState.fromDate/toDate` (+ `effectiveFrom/effectiveTo`); `setDateRange()` selection saaf karta (chhupe items galti se send na hon); `selectStore()` + submit success date range + sort qaim rakhte.
- `pendingCountsProvider(storeId)` ab `createBatchProvider.select((s) => (s.fromDate, s.toDate))` watch karta → date badle to reload (callers unchanged).
- `fetchPendingCounts` `fromDate/toDate` (counted_date, dono din shamil) + `.range()` pages (pehle `.limit(1000)` — lambi range mein kat jata).

### 5. Sirf samjhaye (fix NAHI kiye)
- **#3 Sync risk:** local item row dobara `is_synced=false` hui to sync poori row (status `review_pending`) Supabase par likh degi → reviewer/store ka status mit jayega. Abhi local rows create ke baad update nahi hotin. Bachao: in tables ke liye insert-only sync.
- **#4b Password:** `warehouse_supabase_sync_service.dart` mein `_dbUser`/`_dbPassword` hardcoded (local DB ka). Bachao: `AppConfig.dbUser/dbPassword` use karo.

### Files (Session 16)
`inventory_balance_provider.dart` · `create_batch_panel.dart` · `inventory_balance_remote_datasource.dart` · `inventory_balance_repository.dart` (sab `lib/features/warehouse/inventory_balance/`)

---

## Session 17 — Dashboard v2 (Stitch) · Dashboard cleanup · Sidebar redesign · Employee mobile responsive ⭐⭐

> **Maqsad:** Warehouse dashboard ko Stitch design par naya banaya (asal data, dummy hataya), dashboard ka bekar code hataya, warehouse sidebar ko grouped/collapsible design diya, aur Employee (Salary) feature ko mobile par overflow-free kiya — desktop design same.
> **Stitch project:** "Jan Ghani — Warehouse Dashboard v2" — https://stitch.withgoogle.com/projects/9155843749988575711 (screens: dashboard bina "Recent purchase orders" + "Improved Sidebar in Context")

### 1. Dashboard v2 (`warehouse_dashboard/`) — Stitch design ka code
**Layout (upar se neeche):** TopBar (title · `AppConfig.warehouseCode` chip · unsynced pill · user pill · refresh) → Filter pills (Today / This Week / This Month / Last 3 Months / Custom range) → **5 KPI cards** → **Needs attention** (5 tiles) → Row(Purchases vs Cash out chart 60% + Top supplier dues 40%) → Row(Low stock — reorder 50% + Recent stock movements 50%).

| Hissa | Data | Rule |
|---|---|---|
| Cash in hand | `warehouse_finance.cash_in_hand` + period in/out | out mein `supplier_payment_reversal` **minus** |
| Purchases (period) | `purchase_orders` | sirf `po_type='purchase'` + `status='received'` (return/draft nahi) |
| Supplier outstanding | `suppliers.outstanding_balance > 0` | live |
| Expenses (period) | `warehouse_expenses` (`expense_date`) | salary = `expense_head='Salary'` |
| Inventory value | Σ `GREATEST(qty,0) × purchase_price` | active, non-deleted products |
| Low / Out of stock | `available = qty − reserved` | low: track stock + `reorder_point > 0` + available ≤ reorder; out: available ≤ 0 |
| Pending POs / transfers | POs draft/ordered/partial · `stock_transfers` pending | live |
| Cash requests | `pendingCashRequestsProvider` (Supabase stream) | live |
| Unsynced | `SUM(v_unsynced.unsynced_count)` | ⚠️ pehle `COUNT(*)` tha (groups ginta tha — galat) |
| Chart | POs + cash out per bucket | Today = ghanta · ≤31 din = din · zyada = hafta (Monday); khaali buckets 0 |
| Top supplier dues | top 5 by outstanding | badge = `payment_terms` (credit days) — aging data nahi |
| Low stock table | top 5 by level (available/reorder) | <30% laal, warna amber |
| Recent movements | `warehouse_stock_movements` (period, latest 6) | ref = PO number / transfer number; sign type se (`transfer_out`/`return_out` −, `adjustment` signed) |

- **Period:** `DashboardPeriod.of(filter, from, to)` Dart mein `[start, end)` banata hai → timestamptz params. Chart buckets `date_trunc(@unit::text, created_at AT TIME ZONE 'Asia/Karachi')`.
- **Provider:** `loadDashboard()` (pehli load spinner) · `refresh()` / `applyFilter()` / `applyCustomRange()` (`isRefreshing` — screen chhupti nahi) · `copyWith(clearError:)` · filter error par sirf upar laal banner + Retry.
- **Navigation:** naya `dashboardNavRequestProvider` (`StateProvider<String?>`) — tile/link label set karta hai (`'Stock'`, `'Purchase Order'`, `'Assign Stock'`, `'Supplier'`), `SideBar` `ref.listen` karke us item par jata aur `null` karta. Cash requests → `WarehouseCashRequestsScreen` push.
- **Responsive:** KPI ≥1150 = 5/row, warna 3/2/1 Wrap; rows ≥1000 side-by-side, warna stacked. Cards fixed height (row3 450, row4 580) — scroll view mein `stretch` nahi.
- **Design se farq:** amounts `pkrFormat` (western commas, app convention); "Full log →" link nahi (movements screen nahi); "Terminal 01" ki jagah warehouse code.

### 2. Dashboard cleanup (sirf `warehouse_dashboard/`)
- **Delete:** `data/warehouse_dashboard_dummy_data.dart`, `widgets/dashboard_chart_widgets/`, `widgets/purchase_filter_bar/`.
- `warehouse_dashboard_widgets.dart` → sirf **`DashStatCard` + `SectionCard`** (4 reports inhein use karti hain). Hataye: `PoStatusBadge`, `TransferStatusBadge`, `StockProgressRow`, `SupplierDueRow`, `MovementRow` (purchase invoice ka apna `PoStatusBadge` hai).
- Models se hataye: `DashboardStats`, `PurchaseTrendPoint`, `SupplierOutstandingBar`, `RecentPurchaseOrder`, `PendingTransfer`, `LowStockItem`, `StockMovementEntry`; `SupplierDue` se `companyName`/`initials`.
- **Ab 6 files:** datasource · models · provider · screen · `widgets/dashboard_v2/dashboard_v2_widgets.dart` · `warehouse_dashboard_widgets.dart` (reports ke liye).

### 3. Warehouse sidebar redesign (`core/widget/sidebar/`)
- **Default COLLAPSED 72px rail** (sirf icons + tooltip) ⇄ **Expanded 248px** (chevron button ya **Ctrl/Cmd + K**). Width animation = `AnimatedContainer` + `OverflowBox` + `SizedBox` + `Clip.hardEdge`.
- **Groups:** OVERVIEW (Dashboard, Reports) · INVENTORY (Stock, Assign Stock, Inventory Balance, Category, Company) · PURCHASING (Purchase Order, Supplier) · FINANCE (Finance, Expense, Salary) · ADMIN (Link Stores, User). `NavItem` mein naya `group` field; role lists isi order mein (data_entry/owner ko unke items hi).
- **Search menu** (Ctrl/Cmd+K focus, type = filter, Enter = pehla match).
- **Active item:** purple tint + left 3px indicator. **Badges NAHI** (user ne hatwaye).
- **Footer:** sync status (`sidebarSyncStatusProvider` → `SUM(v_unsynced)`, har 60 sec refresh; "Synced · Xm ago" = ginti kab **check** hui, asal sync time nahi — sync service untouched) + user card (initials avatar, naam, role · code, logout). Rail mein sync dot + avatar menu (Logout).
- **Home:** `_index = -1` → pehla non-Reports item (manager = Dashboard, baaki = Stock); Reports se wapsi bhi home. Reports full-width shell + cash request card + dashboard nav — pehle jaisa.
- **Files:** `sidebar_widget.dart` (rewrite) · `nav_tile_widget.dart` (expanded/collapsed tile) · **naya** `sidebar_sync_status_provider.dart`.

### 4. Employee (Salary) — mobile responsive (sirf UI)
- Breakpoint **`_kNarrowWidth = 700`** (`LayoutBuilder`) — kam = mobile layout, zyada = **pehle wala desktop layout bilkul same**. Logic/providers/dialogs untouched (dialogs mein overflow tha hi nahi).
- **Salary Tracking (mobile):** top bar 2 lines (title + refresh + Employees icon-only / month nav center) · cards 2×2 (amount `FittedBox scaleDown`) · employee row 2 lines (naam + badge + history / Paid-Baaki + Pay 100px) · payment line ek Expanded text (ellipsis) + date.
- **Employees (mobile):** "New Employee" → icon-only `+` · chips `Wrap` + search full width · card mein salary naam ke neeche (active: salary + "Max advance" ek text; inactive: salary FittedBox + badge) · edit/delete `VisualDensity.compact` · naam `Flexible` ellipsis.
- **Verify:** temporary widget test (fake notifiers, Arial font as Roboto) — 288 / 340 / 412 / 1280 px par 0 overflow; screenshots dekhe; test file delete.

### ⚠️ Session 17 lessons
1. **Stitch `edit_screens`** live session mein DOM edit karta hai lekin **project mein save nahi** hota (export purana rehta) → change ke liye **naya screen generate** karo aur screenshot se verify karo.
2. **`v_unsynced`** per-warehouse **grouped** view hai — `COUNT(*)` nahi, `SUM(unsynced_count)`.
3. Flutter widget test ka default **Ahem** font har akshar = font size chaura → overflow over-report. Realistic check: `FontLoader('Roboto')` mein system font load karo.
4. Row mein `Flexible` text + `Spacer` dono flexible → space aadha-aadha bantta (date right edge se hat-ti). Desktop same rakhna ho to naya layout sirf `compact` branch mein.
5. `build_runner build --build-filter` doosri generated mock files **delete** kar sakta hai → `git restore` se wapas (Session 15 mock regen mein hua).

### Files (Session 17)
**Dashboard:** `warehouse_dashboard_remote_datasource.dart` · `warehouse_dashboard_models.dart` · `warehouse_dashboard_provider.dart` · `warehouse_dashboard_screen.dart` · **naya** `widgets/dashboard_v2/dashboard_v2_widgets.dart` · `warehouse_dashboard_widgets.dart` (trim) · 3 files delete
**Sidebar:** `sidebar_widget.dart` · `nav_tile_widget.dart` · **naya** `sidebar_sync_status_provider.dart`
**Employee:** `salary_tracking_screen.dart` · `employees_screen.dart`

---

## Session 18 — Accountant warehouse dashboard: Salary card (read-only, Supabase) ⭐

> **Maqsad:** Accountant ke warehouse dashboard par list ke **aakhir mein "Salary" card** — tap par us warehouse ka Salary Tracking screen. ⚠️ User ki explicit request par accountant ki **sirf ek file** (card) chhui; baaki accountant code untouched.

### Masla + hal
- Warehouse `SalaryTrackingScreen` data **local Postgres** (`EmployeeRepository` → `DatabaseService`) se padhta — accountant app (web/mobile) mein local DB hota hi nahi → seedha kholne par error.
- **Hal:** wahi screen **read-only remote mode** mein — data Supabase se (warehouse sync `warehouse_employees` + `warehouse_salary_payments` Supabase par bhejti hai, `_allTables` S7).

### Changes
| File | Change |
|---|---|
| `accountant/accountant_warehouse_dashboard/.../accountant_warehouse_dashboard_screen.dart` | `_buildMetrics` mein aakhri `_MetricData` "Salary" (`isLink: true`, mobile + web dono) → `SalaryTrackingScreen(remoteWarehouseId: warehouseId, warehouseName:)` push (`ColoredBox` + `SafeArea`) |
| `employee/presentation/screens/salary_tracking_screen.dart` | optional `remoteWarehouseId` + `warehouseName`; `_readOnly` → **Pay + Employees buttons nahi**, top-left **back button**, subtitle "`<warehouse>` · sirf dekhne ke liye", empty-state text alag. Provider `ProviderListenable` se select (local `salaryProvider` / remote family) |
| `employee/presentation/provider/salary_provider.dart` | `SalaryNotifier({remoteWarehouseId})` → `load()` repo ko pass; naya **`remoteSalaryProvider`** (`StateNotifierProvider.autoDispose.family<…, String warehouseId>`) |
| `employee/data/employee_repository.dart` | Supabase read-only: `getAllEmployeesRemote`, `getPaymentsForMonthRemote` (`salary_month` eq yyyy-mm-dd), `getPaymentsForEmployeeRemote`; `getMonthStatuses(month, {remoteWarehouseId})` branch |
| `employee/presentation/widgets/employee_history_dialog.dart` | `show(context, employee, {remoteWarehouseId})` → history Supabase se |

- **Warehouse app par asar: zero** — sidebar ka `SalaryTrackingScreen()` (bina params) pehle jaisa local DB + Pay/Employees.
- **Supabase verify (read-only):** dono tables + saare columns mojood, **RLS OFF** (suppliers jaisa — accountant pehle se padhta), data mojood (11 employees, 52 payments).
- Pay accountant se **mumkin nahi/design se band** — payment warehouse ke local cash (`warehouse_cash_transactions` + trigger) se hoti hai.

---

## Session 19 — Purchase Orders · Suppliers · Expenses list screens redesign (Stitch) ⭐⭐

> **Maqsad:** Teen list screens ko Stitch design ke mutabiq naya UI diya — **DB/save/edit logic bilkul nahi badli** (sirf UI + client-side filters/pagination). Stitch project `9155843749988575711`: screens "Jan Ghani — Purchase Orders v2", "Jan Ghani — Suppliers v2", "Jan Ghani — Expenses".
> **Common pattern (teeno):** TopBar (40px purple-tint icon + title/subtitle + actions, bottom border) · KPI cards (uppercase label + icon square + bara value + rangeen sub-line) · toolbar card · table card (`#F8FAFC` uppercase header, fixed row height, hover purple tint, `minWidth` + horizontal scroll) · footer (Showing x–y of N · filtered summary pill · Show 25/50/100 + pager `1 … p-1 p p+1 … last`). Background `AppColor.grey100`. Spinner sirf pehli load par (`isLoading && list.isEmpty`) — refresh par screen nahi chhupti. Stitch ka 90px sidebar code mein NAHI — app ka apna sidebar hi.

### 1. Purchase Orders (`purchase_invoice/`)
| File | Change |
|---|---|
| `presentation/screens/purchase_order_screen.dart` | Rewrite — TopBar: **Purchase Return** (outlined red) + **New Purchase Order**; 5 KPI cards; toolbar; table; footer |
| `presentation/widgets/purchase_order_widgets.dart` | Rewrite — `PoStatCard(subtitle)`, `PoStatusTab` (count pill), `PoStatusBadge` (pill; **`'return'` case** laal), `PoTableRow`, `_MoreMenu`, `PoEmptyState`; column flex consts `kPoCol*` |
| `presentation/provider/purchase_order_provider.dart` | State: `filterType` (all/purchase/return), `filterSupplierId`, `fromDate/toDate` (null = sab dates), `page/pageSize`, cached `statusCounts`; `pagedOrders`, `pageCount`, `hasActiveFilters`; methods `onTypeChanged/onSupplierChanged/onDateRangeChanged/onPageChanged/onPageSizeChanged` (sab `page: 0`) |

- **KPI values** pehle wali `getStats()` DB query se (unchanged); **sub-lines** loaded `allOrders` se Dart mein (is mahine count, Draft/Ordered/Partial, % complete, vs last month `order_date`, outstanding suppliers — DB filter ka mirror `status NOT IN (cancelled, received)`).
- **Toolbar:** search + status tabs (counts = status ke ilawa baaqi filters ke baad) + Type + date range (order date, local din, ✕ clear) + Supplier (sirf jin ke PO hain). `≥1420px` ek line, warna 2 lines (tabs scrollable).
- **Table:** PO Number (+date·time, return = laal `PR-` + RETURN badge) · Supplier · Items (`N items` + qty) · Status · Total (right; return `−Rs`) · Actions (view, edit, ⋮: Detail / Edit / PO number copy). **Payment column hataya** (user request). Return row ki **Status = "Return"** badge (DB mein status `received` hi — isliye Received tab count mein shamil).
- Edit sirf `canEdit && !cancelled`. Footer summary = sirf purchase (return/cancelled nahi): Total · Paid · Baaki.
- **Purchase Return button:** `purchaseInvoiceProvider.setPoType(PoType.purchaseReturn)` phir naya invoice. **New PO** ab hamesha `PoType.purchase` set karta hai (cart preserve pehle jaisa).
- Ctrl+K badge NAHI (sidebar search ka shortcut hai).

### 2. Suppliers (`supplier/`)
| File | Change |
|---|---|
| `presentation/screens/all_supplier_screen/all_supplier_screen.dart` | Rewrite — 4 KPI · toolbar · table · ⋮ menu · footer (delete confirm dialog + add/edit dialogs wahi purane) |
| `presentation/provider/supplier_provider/supplier_provider.dart` | State: `filterBalance` (all/due/clear), `sortBy` (**default `due_desc`**; `purchase_desc`, `name`, `newest`), `page/pageSize`; `filteredSuppliers` ab sort bhi karta; `statusCounts`; methods `onBalanceFilterChanged/onSortChanged/onPageChanged/onPageSizeChanged` |
| `presentation/widgets/pay_outstanding_dialog/pay_outstanding_dialog.dart` | `build()` mein `ref.listen(supplierDetailProvider, (_, __) {})` — **autoDispose provider ko dialog khula rehne tak zinda** rakhta hai (list screen se kholne par koi listener nahi hota → payment ke beech "used after dispose") |

- **KPI:** Total (+naye is mahine `createdAt`), Active (+inactive), Total Purchase (+Σ `totalOrders`), Total Due (laal tint card, +suppliers with due). Values purane getters se.
- **Table:** Supplier (initials avatar + company + `person • address` ek line) · Phone & Code · Orders · Total Purchase · Balance (due laal + "BAQAYA DUE" / 0 = green "Clear ✓" / negative = neela "ADVANCE") · Status · **sirf ⋮**. **Terms column hataya** (user request). Inactive row 60% opacity. Row tap = detail screen (wapsi par `loadSuppliers()`).
- **⋮ menu:** **Pay karein** (sirf `hasDue`, wahi `PayOutstandingDialog`) · Detail / Ledger dekhein · Edit karein · Delete (laal, purana confirm dialog).

### 3. Expenses (`warehouse_expense/`)
| File | Change |
|---|---|
| `presentation/screens/warehouse_expense_screen.dart` | Rewrite — 4 KPI · "Har rupya kahan gaya" strip · toolbar · din-wise grouped table · ⋮ · footer · `_ExpenseDetailDialog` (read-only) |
| `presentation/provider/warehouse_expense_provider.dart` | State: `filterHead` (client-side), `page/pageSize`; `visibleExpenses` (head filter + din desc, phir `createdAt` desc); methods `onHeadChanged`, `resetDateRange()` (last 30 din), `onPageChanged/onPageSizeChanged` |
| `data/warehouse_expense_repository.dart` | `getAll` search ab **head OR description** (`COALESCE(description,'')`); `getStats` mein read-only `last_month_total` |
| `domain/warehouse_expense_model.dart` | `ExpenseStats.lastMonthTotal` (default 0) |

- **KPI:** Selected Period (`filteredTotal` + entries + range) · Today (`stats.todayTotal` + aaj ki entries, sirf jab range mein aaj ho) · This Month (vs last month — kam = green, zyada = laal) · Top Head (loaded list se, % of period).
- **Strip:** top 5 heads + Others proportion bar (`Container` segments — `ColoredBox` bina child height 0 deta) + clickable legend chips (head filter toggle).
- **Toolbar:** search (server-side, har keystroke `loadData`) · head chips count ke saath (horizontal scroll, selected head hamesha dikhe) · date range (default last 30 din; custom par ✕ = reset).
- **Table:** day separator "AAJ / KAL · DD MMM YYYY (N expenses) — Day Total" (total poori filtered list ka) · Date + time (`createdAt`) · Head (icon + rang, `_headColor/_headIcon`; Salary par "SALARY" tag) · Description · Added By · Amount.
- **⋮ menu:** Detail dekhein · Edit karein. **Salary rows (`expenseHead == 'Salary'`) par Edit band** + hint "Salary screen se badlein" (expense edit salary_payment ko update nahi karta → mismatch).
- **Delete jaan-bujh kar NAHI** — `deleteExpense()` sirf expense soft-delete karta, linked cash_txn reverse NAHI → cash/expense mismatch. Pehle bhi button comment-out tha. Delete chahiye to pehle cash-reversal logic (Known Issue A wala reversal pattern).

### ⚠️ Session 19 lessons
1. **Golden test mein popup/elevation ka shadow solid KAALA border** dikhta hai (`debugDisableShadows`) — code ka masla nahi. Border color badal kar verify kiya.
2. **`ColoredBox()` bina child** Row ke andar loose height par **0 height** — rangeen bar ke liye `Container(color:)` ya `SizedBox.expand`.
3. **autoDispose provider + `ref.read` in dialog** — agar koi listener nahi (doosri screen se khula), async beech mein dispose → `ref.listen(...)` se dialog lifetime tak zinda rakho.
4. Visual verify: temp widget test (fake notifier subclass jo `load*()` override kare, Arial as Roboto, MaterialIcons font load) → golden PNG dekho → test file delete.
5. Stitch `generate_screen_from_text` aksar timeout deta hai — generation chalti rehti hai, `list_screens`/`get_screen` se poll karo (dobara generate NAHI).

### Files (Session 19)
**Purchase:** `purchase_order_screen.dart` · `purchase_order_widgets.dart` · `purchase_order_provider.dart`
**Supplier:** `all_supplier_screen.dart` · `supplier_provider.dart` · `pay_outstanding_dialog.dart`
**Expense:** `warehouse_expense_screen.dart` · `warehouse_expense_provider.dart` · `warehouse_expense_repository.dart` · `warehouse_expense_model.dart`

---

## Session 20 — Finance redesign · PO/Return comment field · Stock Inventory redesign · Delta Calculator · Stitch designs ⭐⭐

> Same Session 19 pattern (TopBar · KPI cards · toolbar · table · footer + pager, `AppColor` tokens only, spinner sirf pehli load par). Stitch project `9155843749988575711` — naye screens: "Jan Ghani — Finance", "Jan Ghani — New Purchase Invoice" + "v2" (sirf design, code NAHI hua), "Jan Ghani — Stock Inventory" + "v2" (Level column ke baghair — v2 do copies ban gayin, dono same).

### 1. Finance screen redesign (`warehouse_finance/`)
| File | Change |
|---|---|
| `presentation/screens/warehouse_finance_screen/warehouse_finance_screen.dart` | Rewrite — Header (refresh · **Cash Requests** outlined + laal count badge · green **+ Cash In**) · Cash-in-hand hero (purple tint, minus = laal, "Last entry") + 3 cards (Aaj In / Aaj Out + entries, Suppliers Outstanding) · **Selected period strip** · toolbar · din-wise grouped table · footer |
| `presentation/provider/warehouse_finance_provider/warehouse_finance_provider.dart` | `searchQuery` (client-side: notes / supplier / entry by / type), `page/pageSize`, `searchedTransactions` (tab counts), `filteredTransactions` = search + type tab; `onSearchChanged`, `onPageChanged/onPageSizeChanged`, `resetDateRange()` |

- **Period math (`_Totals`):** cash_in = In; baaqi out; **`supplier_payment_reversal` cash OUT se minus** (In nahi) aur supplier breakdown se minus (S15 rule). Net = In − Out. Strip mein out-breakdown bar (Supplier/Expense/Salary/Purchase/Other %) — **<1080px par chhupti** (overflow).
- Table: Date+time · Type (rang/icon; reversal neela + "REVERSAL" tag) · Detail (supplier naam upar, note neeche) · Amount (+green / −laal / reversal neela) · Balance (after bold + "pehle Rs") · Entry by. Day separator: "AAJ/KAL · date (N entries) — In +Rs · Out −Rs".
- **Reserved chip NAHI** (warehouse cash mein reserve concept nahi). Suppliers count nahi (naya query chahiye tha).
- Load logic (`getOrCreate` / `getTransactions` limit 1000 / `getSummary`) + Cash In dialog **unchanged**.

### 2. PO + Purchase Return — Comment / Notes field (`purchase_invoice/`)
- DB column `purchase_orders.notes text` **pehle se** tha; `create()` / `updatePO()` / `createReturn()` pehle se `notes` lete the — app bhejti nahi thi. **Migration / datasource change NAHI.**
| File | Change |
|---|---|
| `data/purchase_invoice_model.dart` | `PurchaseInvoiceState.notes` (String, default `''`) + `copyWith` |
| `presentation/provider/purchase_invoice_provider/purchase_invoice_provider.dart` | `setNotes()` (`_notesEdited = true`), `_notesForSave` (trim, khaali → null); create + createReturn → `_notesForSave`; **updatePO → `_notesEdited ? _notesForSave : oldPo?.notes`**; `loadFromExistingOrder` → `notes: order.notes ?? ''`; `clearCart` → notes `''` + flag reset |
| `presentation/widgets/purchase_invoice_widgets/po_cart_summary_widget.dart` | `_NotesField` (ConsumerStatefulWidget, 1–3 lines, max 500, clear X) totals ke neeche; `ref.listen(select notes)` se controller sync |
- ⚠️ `updatePO` SQL `notes = @notes` — notes na bheje to comment mit jata; isliye untouched edit par DB wala purana comment wapas.
- Display: PO detail dialog + supplier PO dialog ka "Notes" section pehle se tha.

### 3. Stock Inventory redesign (`warehouse_stock_inventory/`)
| File | Change |
|---|---|
| `presentation/screen/warehouse_stock_inventory_screen.dart` | Rewrite (ConsumerStatefulWidget) — TopBar · 5 cards · toolbar · table · footer. Dialog helpers (`_showDialog`, `_showDeleteDialog`) + `_MenuSearchBody` **verbatim** rakhe |

- **`productProvider` UNCHANGED** (dashboard / reports / assign / PO bhi use karte). **Sort + pagination sirf screen ka local state** (`_sortBy` default Naam A–Z, `_page`, `_pageSize`); filter/search badle → page 0 (`ref.listen`).
- **Cards:** Total (active · inactive) · **Inventory Value** (active, `max(qty,0) × purchase`) · In Stock (`qty > 0` + %) · Low (`lowStockCount`) · Out (`isOutOfStock`, **ab poore catalog se** — pehle filtered list se ginta tha). In/Low/Out card click = `onFilterStatusChanged` toggle; selected card rangeen border.
- **Toolbar:** search (name/SKU/barcode) · tabs All / In Stock / Low / Out (counts = search+category+company ke baad, provider `_computeFiltered` ka mirror status chhod kar) · "Category: All" / "Company: All" (purana searchable menu, filtered par ✕) · Sort.
- **Table:** Product (initials box + naam + "SKU · barcode") · Category chip · Company chip · Purchase · Sale (+margin %) · Stock (out laal / low amber / minus "−12", reserved "x free · y reserved") · Status pill (`FittedBox` — Poppins par 1.4px overflow tha) · ⋮ (Edit / Stock history / Print QR / Delete). **Level column NAHI** (user ne hatwaya). Inactive row 60% opacity.
- **Margin %** = `(sale − purchase) ÷ purchase × 100` (markup on cost); green +, laal −; koi price 0 ho to nahi dikhta.
- **Initials box ka rang = sirf decoration** — pehle harf ke `codeUnit % 6` se; stock/status/category se koi talluq nahi.
- **Hover fix:** pehle StatelessWidget mein `ValueNotifier` hover — rebuild par **atak jata, kai rows neeli** reh jati thin. Ab `_HoverRow` StatefulWidget (MouseRegion + setState + deactivate reset), rang **`AppColor.grey100`**, ek waqt mein ek row.
- Low filter mein out-of-stock bhi aate hain (purani `isLowStock` logic — nahi badli).

### 4. Sirf design / sirf jawab (code NAHI)
- **New Purchase Invoice** Stitch design (v2): products panel (stock pills, "In cart"), invoice details 2 rows (Type toggle, Supplier + baqaya, PO no, dates, Status), cart table (sab inputs editable), summary bar (comment, totals, Grand Total, Clear / Save). Code abhi nahi.
- **Branch counting batch 120 → 300** sirf batana tha: asal jagah `branch/inventory_management/data/datasource/inventory_counting_datasource.dart:9` `_pageSize` (RPC `p_limit`); labels screen 54/104/109. Aaj ka batch nahi badalta (agle din se). Branch code = doosre developer ka.

### 5. Inventory Balance — Delta Calculator (`inventory_balance/`)
| File | Change |
|---|---|
| `presentation/screens/inventory_balance_screen.dart` | Top bar mein (tabs ke left) **calculator icon** (`Icons.calculate_outlined`) → `_DeltaCalculatorDialog` (+ `_NumField`) |

- Fields: **System Stock**, **Counted Stock** (decimal + minus allowed, `FilteringTextInputFormatter` `^-?\d*\.?\d*`).
- **Delta = Counted − System** (Create Request ka hi semantic) — green `+` = stock barhega, laal `−` = kam hoga, 0 = farq nahi.
- **"Apply ke baad stock" = System + Delta** (is dialog mein hamesha = Counted). Asal apply live stock par hona chahiye (ginti ke baad sales/transfer ho sakte) — aur store abhi absolute set karta hai (Known Issue B).
- **Sirf manual calculator** — koi provider / DB / panel nahi chhoota, kuch save nahi hota. Clear / Close buttons.
- Render test nahi hua (screen ke panels Supabase mangte) — `flutter analyze` clean.

### ⚠️ Session 20 lessons
1. **StatelessWidget mein `ValueNotifier` field = har build naya notifier** → hover state atakti hai. Hover ke liye hamesha StatefulWidget (`bool _hover` + `deactivate` reset).
2. **Golden test asal theme (`LightTheme.theme`, font `Poppins`) ke saath bhi chalao** — Arial-as-Roboto par jo fit tha, Poppins par 1.4px overflow aaya. Poppins naam se FontLoader load karo (warna Ahem).
3. Hover test: `tester.createGesture(kind: PointerDeviceKind.mouse)` → `addPointer` → `moveTo` rows par → golden.
4. Stitch: ek request timeout ke baad dobara bheji to **dono** screens ban gayin — retry se pehle `list_screens` / `get_project` 5–8 min tak check karo.
5. **Brand colors:** commit `0f78358` (Shahabmustafa) ne `AppColor.primary` brand red (`#ED0015`) kiya; local `app_color.dart` mein uncommitted revert (purple) para hai — naye screens sirf `AppColor.*` use karte, jo bhi primary ho wahi lagega.

### Files (Session 20)
**Finance:** `warehouse_finance_screen.dart` · `warehouse_finance_provider.dart`
**Purchase invoice:** `purchase_invoice_model.dart` · `purchase_invoice_provider.dart` · `po_cart_summary_widget.dart`
**Stock:** `warehouse_stock_inventory_screen.dart`
**Inventory balance:** `inventory_balance_screen.dart` (Delta Calculator)

---

## Session 21 — WarehouseAppColor (alag color class) · Assign cart default qty ⭐

### 1. Warehouse ke liye alag color class
- **Naya file:** `lib/core/color/warehouse_color.dart` → class **`WarehouseAppColor`** (private constructor). Values purane purple palette wali: `primary #6C63FF`, `primaryLight #9D97FF`, `primaryDark #3D35CC`, `secondary #03DAC6` (teal), `borderFocused #6C63FF` + baaki sab (status, greys, text, cashIn/Out, textMuted, cardBg, shadow, 2 gradients) `AppColor` jaise hi.
- **Kyun:** `app_color.dart` mein `primary` brand red (`#ED0015`, Shahabmustafa commit `0f78358`) hai jo branch/accountant use karte hain — warehouse ka apna palette alag rakhna tha bina doosre features ko chhue.
- **Replace:** `lib/features/warehouse/` ki **69 files** + warehouse sidebar (`sidebar_widget.dart`, `nav_tile_widget.dart`) — `AppColor` → `WarehouseAppColor` + import `app_color.dart` → `warehouse_color.dart`. Sirf rename; koi value/logic nahi badli.
- **Untouched:** `app_color.dart`, `branch_sidebar_widget.dart`, branch/accountant code. 2 warehouse files (`stock_inventory_dialog.dart`, `product_audit_dialog.dart`) `app_color.dart` sirf import karti hain (use nahi — unused import, pehle se) — nahi chhui.
- **Visual asar:** warehouse screens + sidebar ka primary ab **purple** (pehle brand red), `secondary`/`borderFocused` bhi badle. Warehouse ka rang badalna ho to sirf `warehouse_color.dart` ki values badlo.
- `flutter analyze` — koi error nahi; issue count pehle jitna (403 warehouse).

### 2. Assign Stock — cart default qty = poora available stock
- **File:** `assign_stock/data/models/assign_stock_item_model.dart` → `fromProduct()`: `quantity: 1` → **`quantity: p.availableQty`** (`quantity − reserved_quantity`).
- **Physical nahi, available kyun:** cart "Max" + Assign button validation `availableStock` par hai; physical dete to reserved wale product par qty > Max → button disable.
- Cart row qty field `initState` mein `item.quantity` se bharta hai → koi aur file change nahi.
- Examples: stock 10, reserved 0 → 10 · stock 10, reserved 3 → 7 · available 0 → 0 (Assign par 0-qty "sirf info update" dialog, S7).
- ⚠️ User qty kam karna bhool jaye to poora stock chala jata — confirm dialog pehle se hai.

### Files (Session 21)
**Naya:** `core/color/warehouse_color.dart` · **Sidebar:** `sidebar_widget.dart` · `nav_tile_widget.dart` · **Warehouse:** 69 files (color rename) · `assign_stock_item_model.dart` (default qty)

### Sirf check kiya (code NAHI badla)
- Branch counting (`branch/inventory_management`) mein deleted products: RPC `get_daily_counting_products` mein `deleted_at IS NULL` **pehle se** dono jagah (S12) — aaj ke 300 batch mein 0 deleted. Koi change nahi.

---

## Session 22 — Purchase Invoice: KG par SubTotal → PRICE (PCS jaisa) ⭐

> **Change:** KG/continuous units (kg, g, liter, ml, meter) par SubTotal likhne se ab **purchase price** derive hoti hai — **`price = subTotal ÷ qty`** (qty fix). Pehle (S10) `qty = subTotal ÷ price` hota tha. Ab PCS aur KG dono ka `updateSubTotal` same hai.
> **Misaal:** 10 kg + SubTotal 3000 → Purchase Price **300**.

| File | Change |
|---|---|
| `purchase_invoice_provider.dart` `updateSubTotal` | Continuous branch hataya — dono units: `price = subTotal / qty` (qty > 0 guard) + `customSubTotal` set. Header comment update |
| `po_cart_row_widget.dart` `_commitSub` | KG ka "Pehle Purchase Price daalein" check/snackbar hataya (ab price ki zaroorat nahi) |

- **Baaqi KG behaviour UNCHANGED (user warehouse se confirm karke baad mein formula update karega):**
  - `updatePurchasePrice` (KG, subtotal lock ON) → `qty = subTotal ÷ newPrice` (subtotal same rehta: 3000 / 320 = 9.375 kg)
  - `updateQuantity` → lock khulta, subtotal = price × qty
- PCS ka koi behaviour nahi badla. Save/DB untouched.
- `flutter analyze` — 0 errors (warnings pehle se).

---

## Session 23 — Warehouse Backup screen (local DB → pg_dump file) ⭐

> **Maqsad:** Warehouse app se hi local Postgres ka poora backup (schema + data) — user folder chune, "Backup Lein" dabaye, file save + record (date, time, user). Sidebar **ADMIN → Backup** (`warehouse_manager` + owner/default; data_entry nahi).

### Kaise kaam karta hai
- `pg_dump -h -p -U -d <AppConfig> -Fc --no-password -f "<folder>\<CODE>_backup_yyyy-MM-dd_HH-mm-ss_STEP2_data.backup"` — password **`PGPASSWORD` env** se (`AppConfig.dbPassword`), command/code mein nahi. Restore: `pg_restore` (manual — app restore NAHI karti).
- **pg_dump dhoondna:** `config.json` `pg_dump_path` (optional, naya `AppConfig.pgDumpPath`) → Windows (fix 2026-11-08, production par "pg_dump nahi mila" aaya tha): chalti PostgreSQL service ka `bin` (PowerShell `Win32_Service`, `pg_ctl`) → registry `HKLM\SOFTWARE\PostgreSQL\Installations` "Base Directory" → har drive par `Program Files[ (x86)]\PostgreSQL\<ver>` / `\PostgreSQL\<ver>` → pgAdmin `runtime\pg_dump.exe` → macOS Homebrew / `/Library/PostgreSQL` / Postgres.app → PATH (`where`/`which`).
- **Version check:** pg_dump major < `SHOW server_version_num` major → saaf error.
- **2 files har backup:** `…_STEP1_user.sql` (roles — restore guide dekho) + `…_STEP2_data.backup`.
- **Safety check:** pg_dump ke baad `pg_restore --list` (pg_dump ke saath wala `pg_restore`) se file padhi jati hai — padhi na jaye ya `TABLE DATA` 0 ho → **failed** + dono files delete. STEP1 file na bane (ya pg_restore na mile) → backup **success + note** (`error_message` mein, screen par amber) — data file theek.
- **Success** = exit 0 + file size > 0 + `pg_restore --list` theek. Fail par adhoori file delete + record `failed` + friendly wajah (password / permission / folder / version). 30 min timeout → kill.
- **Folder:** user `file_selector` `getDirectoryPath` se chunta hai; aakhri folder `SharedPreferences` (`warehouse_backup_last_folder`) mein yaad. Purane backups delete NAHI hote.
- **Record table `warehouse_backups` — SIRF LOCAL** (Supabase sync NAHI, `_allTables` mein nahi): id, warehouse_id, file_name, file_path, file_size_bytes, status (success/failed), error_message, duration_ms, created_by (uuid ya null), created_by_name, created_at. Repo pehli call par `CREATE TABLE IF NOT EXISTS` khud chalata hai (safety net) + migration file bhi.

### Screen
TopBar (refresh) · **Naya Backup** card (folder box + Folder Chunein/Badlein + bara "Backup Lein" button, chalte waqt spinner "app band na karein", info note: USB/Drive copy + share na karein) · **Last Backup** card (aakhri success: date, time, user, size, file, "X din pehle" — `kBackupWarnDays = 3` se purana = laal + warning, Folder Kholein) · **Backup Record** table (Date · Time · User · File · Size · Status + fail wajah tooltip · folder icon), success/fail count badges. ≥900px cards side-by-side.

### Files (Session 23)
**Naya:** `warehouse/warehouse_backup/` → `domain/warehouse_backup_model.dart` · `data/warehouse_backup_repository.dart` · `presentation/provider/warehouse_backup_provider.dart` · `presentation/screens/warehouse_backup_screen.dart`
**Badla:** `core/config/app_config.dart` (`pgDumpPath`) · `core/widget/sidebar/sidebar_widget.dart` (`_backup` NavItem) · `pubspec.yaml` (`file_selector: ^1.1.0`)
**DB:** `…/zero_start_schema/warehouse_backups_migration.sql` (schema v3.11 → v3.12, idempotent)

### Test (Mac, local test DB)
Temp `flutter test` (asli repo + DB): success 337.9 KB / 272 ms; ghalat folder → `failed` "Chuna hua folder mojood nahi hai."; `pg_restore --list` → 27 TABLE DATA (postgres-owned `supplier_ledger` / `warehouse_products` bhi `warehouseuser` se aa gaye). Test rows + file + test delete. UI app chala ke nahi dekhi.

### ⚠️ Dhyan
- **Production (Windows) par pehle:** migration chalao (ya app khud bana legi agar `warehouseuser` ko CREATE ijazat ho) + ek dafa backup chala kar dekho ke `warehouseuser` saari tables padh sakta hai (warna "ijazat nahi" error → `GRANT SELECT`).
- Production server ka PostgreSQL version jitna/naya `pg_dump` hona chahiye (usi install ka `bin` aam tor par sahi).
- macOS **Release** build sandboxed hai (`Release.entitlements`) — wahan Process/folder write nahi chalega; Windows aur macOS Debug theek. Mac release chahiye to entitlements badalni hongi.
- Windows build par `file_selector` plugin registrant khud generate hota hai (`flutter build windows`).

---

## 🛟 Backup RESTORE Guide (computer kharab ho jaye) — SIRF pgAdmin — Session 23

> 📄 **User-friendly step-by-step guide (poori detail, errors + hal):** [`lib/features/warehouse/warehouse_backup/restore_backup.md`](lib/features/warehouse/warehouse_backup/restore_backup.md) — restore ka koi step badle to WAHAN bhi update karo.

### Har backup = 2 files (dono saath rakho — USB / Google Drive)
| File | Kya hai | pgAdmin mein kahan |
|---|---|---|
| `<CODE>_backup_<date_time>_STEP1_user.sql` | Restore ke liye zaroori **users/roles** banane wali chhoti SQL (plain text). `warehouseuser` = LOGIN + config.json wala password (**sirf SCRAM hash**, asal password nahi); baaki roles (jaise `postgres`) na hon to NOLOGIN. Idempotent — dobara chalao to kuch nahi tootta (user pehle se ho to sirf login + password theek) | Query Tool → F5 |
| `<CODE>_backup_<date_time>_STEP2_data.backup` | Poora database — PostgreSQL **custom format** (`pg_dump -Fc`, compressed binary, Notepad mein nahi khulti): schema + data + triggers + functions + views + indexes + extensions + permissions | Restore… |

- `.sql` chahiye to: `pg_restore -f data.sql <file>_STEP2_data.backup`
- **Roles alag file mein kyun:** role poore PostgreSQL **server** ki cheez hai, ek database ki nahi — `pg_dump` roles/passwords save nahi karta. `pg_dumpall --globals-only` superuser mangta hai (password hash `pg_authid` mein) aur app ka user superuser nahi → isliye app khud backup file se zaroori roles nikaalti hai (`pg_restore --schema-only --create` ke `OWNER TO` / `GRANT … TO` / `FOR ROLE`) aur password config.json se SCRAM hash karke STEP1 SQL banati hai.
- **Ek hi step mumkin kyun nahi:** pgAdmin Query Tool poori file ek transaction mein chalata hai → `CREATE DATABASE` wahan nahi chal sakta; aur `.backup` file ke andar role nahi aa sakta. Isliye 2 kaam: (1) STEP1 F5, (2) STEP2 Restore + ek checkbox.

### Restore — naya computer
**0. PostgreSQL install** — wahi ya **NAYA** version (purana nahi), saath pgAdmin. `postgres` ka password yaad rakho.

**1. User banao (STEP1):**
pgAdmin → Servers → PostgreSQL → Databases → **`postgres`** par right-click → **Query Tool** → Open File (folder icon) → `…_STEP1_user.sql` → **Execute (F5)**.
Messages: `User warehouseuser bana diya` · Result: `warehouseuser | true`, `postgres | true`.

**2. Data wapas (STEP2):**
**`postgres`** database par right-click → **Restore…** →
- General: Format **Custom or tar** · Filename **`…_STEP2_data.backup`** · Role name `postgres`
- **Query Options** tab: **"Include CREATE DATABASE statement" = ON**
- **Restore** → neeche Processes mein "Successfully completed".
- `warehouse_db` khud banega (owner `warehouseuser`). Databases list refresh karo.

⚠️ Yeh option sirf **naye** server par. `warehouse_db` pehle se ho to: option OFF, aur **`warehouse_db`** par right-click → Restore (warna duplicate / errors).
⚠️ STEP2 se **pehle** STEP1 zaroori — warna "role warehouseuser does not exist".
⚠️ "Include CREATE DATABASE" backup wale computer ka **locale** mangta hai (jaise Windows `English_United States.1252`) — Windows se Windows theek. Locale error aaye to: pgAdmin → Databases → Create → Database `warehouse_db`, Owner `warehouseuser` → phir option OFF karke `warehouse_db` par Restore.

**3. App:** Jan Ghani install → `config.json` **wahi** (`warehouse_id`, `warehouse_code`, `db_name` = `warehouse_db`, `db_user` = `warehouseuser`, `db_password`, `db_host` `localhost`, `db_port` `5432`). Login → data backup ke waqt jaisa. Backup ke **BAAD** ki entries nahi hongi (isliye roz backup). Unsynced rows (`is_synced=false`) restore ke baad Supabase par chali jayengi.

### Purana backup (STEP naam ke baghair, sirf `.backup`)
STEP1 file nahi hai → pehle khud `warehouseuser` banao: pgAdmin → Login/Group Roles → Create → Name `warehouseuser`, Definition: config.json wala password, Privileges: **Can login = Yes** → Save. Phir upar wala step 2.

### Test kiya (Mac, 2026-11-08) ✅
App code se backup → **bilkul naya khaali PostgreSQL 18 server** (temp `initdb`, sirf `postgres` role) → STEP1 poori file ek query mein (pgAdmin jaisa) → `User warehouseuser bana diya`; dobara → "pehle se tha" (idempotent) → STEP2 `pg_restore -C -d postgres` → **exit 0, koi error nahi** → `warehouseuser` config password se login ✅, ghalat password reject ✅, write (update/insert) ✅, DB owner `warehouseuser` ✅. Naya = purana: 816 products · 137 ledger · 103 cash txns · cash_in_hand −55,480.54 · 27 tables · 13 triggers. (pgAdmin Restore andar se yahi `pg_restore` chalata hai — pgAdmin UI khud nahi chalaya; Windows par test nahi hua.)

### Pehle ek dafa khud TEST karo (zaroori)
Doosre computer par (ya naya PostgreSQL) STEP1 + STEP2 chala ke dekho. Chalti `warehouse_db` par kabhi test restore NAHI.

---

## Session 24 — Purchase Invoice KG: SubTotal se QTY (reverse) + Edit PO mein unit ⭐

> **Sirf continuous units (kg, g, liter, ml, meter). PCS unchanged.** Naya + Edit PO dono par.

| SubTotal likhte waqt | Nateeja |
|---|---|
| Qty user ne di (`qtySetByUser = true`: qty badli, ya product dobara add) | `price = subTotal ÷ qty` (S22) |
| Qty nahi di + price > 0 + subTotal > 0 | **`qty = subTotal ÷ price`** (price fix) |
| Qty nahi di + price 0 | `price = subTotal ÷ qty` (qty 1) |

- `PoCartItem.qtySetByUser` (default false). Lock par price badalne se qty derive ho to flag wapas false.
- `po_cart_row_widget.dart` `_unchangedKg`: KG par field se bina text badle guzarna (Tab / blur) commit nahi karta — warna flag / lock ghalat lagta.
- **Edit PO:** `PurchaseOrderItem.unitOfMeasure` (default `pcs`; `getAll` + `getById` mein `LEFT JOIN warehouse_products`, read-only, save nahi hota) → `loadFromExistingOrder` unit pass karta hai (pehle KG line bhi PCS ban jati thi). Load hui lines `qtySetByUser = false`, yani sirf SubTotal badlne par qty badlegi aur `updatePO` received PO par stock qty diff lagata hai; qty type karke SubTotal do to price niklegi.
- **SubTotal lock + qty badle (KG):** SubTotal wahi, `price = subTotal ÷ nayi qty`, lock barqarar (misaal: 3000, qty 12 → 10 = price 300). Bina lock: `SubTotal = Price × Qty`. Tax/discount lock kholte hain.
- Rounding: DB qty/price `numeric(12,2)` — 1000 ÷ 300 = 3.33 kg stock; total 1000 hi.
- Test: temp `flutter test` 8/8 (reverse, qty→price, price 0, price→qty, double add, subtotal 0, PCS, asal local KG PO `getAll`/`getById`/edit). Existing purchase_invoice suite: wahi 32 purane failures (`AppConfig` load nahi), naya koi nahi. UI app chala ke nahi dekhi.

---

## Session 25 — Branch Returns (branch → warehouse stock return, warehouse side) ⭐⭐

> **Maqsad:** Branch (Shahabmustafa, commit `dbec633`) ab stock warehouse ko wapas bhejti hai. Warehouse side par screen jahan pending returns **Accept** (stock add) ya **Reject** (branch ko wapas) hote hain. Spec: `Return_Stock_Warehouse_Side_Spec.pdf`. **Branch code / Supabase tables untouched.**

### Branch side (sirf samajh — hum nahi chhooté)
- `lib/features/branch/return_stock_to_warehouse/` — Send par branch stock **foran minus** (local tx), Supabase `stock_returns` (header, `pending`) **phir** `stock_return_items` insert; fail par header delete.
- Migration `supabase/migrations/2026_11_15_stock_returns.sql` (Supabase-only): 2 tables + RPCs `accept_stock_return` (sirf status pending→accepted, stock nahi), `revert_stock_return_accept` (accepted→pending), `reject_stock_return` (pending→rejected + reason).
- Reject ka stock branch **khud** wapas leti hai (`stock_restored` atomic claim) — sirf jab branch user Return screen khole.
- ⚠️ Branch issues (unka kaam): `total_items` **integer** column (KG fractional qty par branch Send fail) · restore mein naive `updated_at` · return number collision mumkin.
- **Realtime:** `ALTER PUBLICATION supabase_realtime ADD TABLE public.stock_returns;` — migration mein NAHI tha; user ne (testing par) chala diya. Har naye DB par lazmi (S9 lesson).

### Warehouse side — `lib/features/warehouse/branch_returns/`
| File | Kaam |
|---|---|
| `domain/branch_return_model.dart` | `BranchReturn` / `BranchReturnItem` (Supabase JSON), `itemsQty`/`itemsCost`, **`itemsComplete`** (items aa gaye + jod header qty se match), `ReturnProductStatus` (ok/deleted/missing + message), `ReturnActionResult` |
| `data/branch_return_remote_datasource.dart` | Supabase: `fetchPage` (tab + search `return_number`/`from_store_name` + `.range` 20), `fetchCounts` (3 count queries), `fetchById`, `fetchRecentAccepted` (30 din, safety net), RPCs. **Har query `warehouse_id` filter.** Har call **6s timeout** → `ReturnNetworkException` ("Internet nahi…") |
| `data/branch_return_local_datasource.dart` | Local Postgres: `checkProducts` (deleted/missing), `isApplied`/`appliedReturnIds` (return_in movement by `reference_id`), **`applyReturn`** — ek `runTx`: `pg_advisory_xact_lock(hashtext('stock_return:<id>'))` → movement check (pehle se ho to `alreadyApplied`) → products dobara check (masla = `ReturnProductException`, rollback) → har item `INSERT … ON CONFLICT (warehouse_id, product_id) DO UPDATE quantity + qty, is_synced=false` + `warehouse_stock_movements` `return_in` (`reference_type='transfer'`, `reference_id`=return id, notes `Return from <branch> (<RET-…>)`, `unit_cost` = branch purchase price, `created_by` sirf agar local user mojood) |
| `presentation/provider/branch_returns_provider.dart` | `BranchReturnActions` (accept/reject/safety net) · `branchReturnsProvider` (tab/search/page/counts/busyIds; single-flight) · `returnProductStatusProvider` · `branchReturnsWatcherProvider` (realtime + safety net) · `branchReturnNoticeProvider` (toast) |
| `presentation/screens/branch_returns_screen.dart` | S19 pattern: TopBar (Refresh) · toolbar (search 400ms debounce + Pending/Accepted/Rejected tabs counts ke saath) · table (Return no + date · Branch · products + qty · Total cost · Status + kisne/kab) · footer (Showing x–y of N + pager). Row tap → detail |
| `presentation/widgets/branch_return_detail_dialog.dart` | Header + info tiles (branch, bheja, date, products/qty, cost, sale value) + branch note + response box (accepted/rejected: kisne, kab, wajah) + items table (product/SKU, unit, qty, purchase, line total). **Pending:** Accept (confirm) / Reject (reason lazmi ≥5 huroof) |
| `presentation/widgets/branch_return_parts.dart` | `fmtReturnDate`, `fmtReturnQty`, `ReturnStatusPill`, `showReturnSnack` (right-bottom card) |

### Accept flow (`BranchReturnActions.accept`)
1. `fetchById` (taaza) → mojood nahi / pending nahi / `!itemsComplete` → message, kuch nahi.
2. `checkProducts` → koi **deleted** ("Ye product delete hua hai") ya **missing** ("Ye product warehouse mein nahi hai") → accept band (dialog mein us line par laal message; sirf Reject).
3. RPC `accept_stock_return` → `false` = "pehle hi handle" (doosre PC ne kar diya) → stock nahi.
4. `applyReturn` local → fail par RPC `revert_stock_return_accept` (status wapas pending). Revert bhi fail → message: app dobara kholne par safety net add karega.
5. Success → list + `productProvider.loadProducts()` refresh.
- **Price NAHI badalti** (owner ka faisla) — sirf qty. `reserved_quantity` untouched. Qty edit nahi (poora return accept/reject).

### Reject
Reason dialog → RPC `reject_stock_return` → warehouse stock **nahi** badalta.

### Realtime + safety net (`BranchReturnsWatcher`, SideBar `initState` se start)
- Channel `stock_returns` **INSERT** + **UPDATE**, filter `warehouse_id = AppConfig.warehouseId`. INSERT (pending) → toast **"New return from <branch> (RET-…)"** + "Dekhein" (Branch Returns screen) · 2s baad list refresh (items header ke baad aate hain). UPDATE → list refresh. Refresh sirf jab screen ek dafa load ho chuki ho. DELETE nahi suna (filter DELETE par kaam nahi karta).
- **Safety net** (start ke 3s baad): is warehouse ke pichle 30 din ke **saare** accepted returns (sirf apne user ke nahi) jin ki `return_in` movement nahi → `applyReturn`. Advisory lock + movement check → kabhi double nahi.
- **Badge NAHI** (user ka faisla). **Roles:** teeno (manager: Assign Stock ke baad; owner/data_entry: Stock ke baad).

### Dashboard
`warehouse_dashboard_remote_datasource.dart` `getMovements`: `reference_type='transfer'` par `COALESCE(st.transfer_number, substring(notes from '\((RET-[^)]+)\)'))` → Recent movements mein return number.

### Test
- Temp `flutter test` (local test DB, phir delete): checkProducts ok/deleted/missing ✅ · apply → qty +2, `is_synced=false`, reserved same, `return_in`/`transfer`/notes/created_by sahi ✅ · dobara apply → `alreadyApplied`, qty same ✅ · deleted/missing → throw + rollback ✅ · dashboard regex ✅. Test data cleanup verify (0 rows, qty wapas).
- **NAHI hua:** naya inventory row path (test DB mein bina inventory ka product nahi tha) · Supabase RPC/realtime end-to-end (branch se asal return bhej kar) · UI app chala ke nahi dekhi. `flutter analyze` — 0 errors (sirf `withOpacity` info).

### Fix: "BoxConstraints forces an infinite width" (pehli run par)
- **Wajah:** `light_theme.dart` mein `elevatedButtonTheme` + `outlinedButtonTheme` ka **`minimumSize: Size(double.infinity, 52)`** — Row / AppBar / dialog actions mein button ko infinite width milti → crash (S7 wala hi masla). TextButton theme mein ye nahi.
- **Hal:** Branch Returns ke saare Elevated/Outlined buttons ke `styleFrom` mein `minimumSize: Size.zero` (ya `Size(0, 42)`) + padding. **Har naye Elevated/Outlined button par yehi lagao.**
- Toolbar: search ab `Expanded` + `maxWidth 340` (pehle fixed 340 → ~900px par 5.8px overflow).
- Verify: temp widget test **asal `LightTheme.theme`** ke saath — list 1440/900/640px, detail pending/accepted/rejected, Accept confirm + Reject reason dialogs, deleted product message + Accept disabled → 13/13 pass, 0 exception. Test file delete.

### Files (Session 25)
**Naya:** `warehouse/branch_returns/` (6 files) · **Badla:** `core/widget/sidebar/sidebar_widget.dart` (NavItem + roles + watcher + toast) · `warehouse_dashboard/data/warehouse_dashboard_remote_datasource.dart` (return ref)

---

## Session 26 — Sidebar keyboard shortcuts (Alt + harf) ⭐

> **Maqsad:** Warehouse sidebar wale shell mein (sirf warehouse) **Alt + harf** dabane se seedha us screen par — branch app (`branch_sidebar_widget.dart`, Alt+W wagaira) jaisa. Windows + Mac dono. Shift isliye NAHI ke Shift+harf = bada harf → search/form mein likhte hue screen badal jati.

| Harf | Screen | | Harf | Screen |
|---|---|---|---|---|
| D | Dashboard | | P | Purchase Order |
| R | Reports | | V | Supplier (Vendor) |
| S | Stock | | F | Finance |
| A | Assign Stock | | E | Expense |
| B | Branch Returns | | Y | Salary |
| I | Inventory Balance | | L | Link Stores |
| C | Category | | U | User |
| M | Company | | K | Backup |
| T | Deleted Products (S37) | | | |

- **`NavItem.shortcutKey`** (`LogicalKeyboardKey?`) + `shortcutLabel` ("Alt S"). Harf badalna ho to sirf `sidebar_widget.dart` ke NavItem mein.
- **`_onKey`** — `HardwareKeyboard.instance.addHandler` (initState) / `removeHandler` (dispose) → focus kahin bhi ho (text field ke andar bhi) kaam karta. Sirf `KeyDownEvent` + Alt; **Ctrl/Cmd/Shift ke saath nahi** (Windows AltGr = Ctrl+Alt ignore). `ModalRoute.of(context)?.isCurrent != true` → dialog ya pushed screen (New PO wagaira) khuli ho to kuch nahi. Sirf user ke **role** wale items (data_entry Alt+D = kuch nahi). Match par `_select(i)` + `true` return (Mac par Option+harf ka special char nahi likhta). Reports shell se bhi kaam karta.
- **Feedback:** neeche center dark pill "Stock khul raha hai" (1 sec, `OverlayEntry`, `IgnorePointer`).
- **Hint:** expanded panel mein har item ke right par `Alt S` chip; rail tooltip "Stock  (Alt+S)".
- Ctrl/Cmd+K (sidebar search) pehle jaisa — Alt+K = Backup, takraav nahi.
- **Test:** `flutter analyze` sidebar — 0 naye issue. Temp widget test (asal theme): 224px panel mein "Inventory Balance" + chip, rail tooltip → pass, test delete. **Asal app mein Alt dabake NAHI dekha** (handler ka run-time test nahi hua).
- **Files:** `core/widget/sidebar/sidebar_widget.dart` · `core/widget/sidebar/nav_tile_widget.dart`

---

## Session 27 — New Purchase Invoice: product search keyboard flow ⭐

> **Sirf ek file:** `purchase_invoice/presentation/widgets/purchase_invoice_widgets/po_product_list_panel.dart`. Provider (`addToCart`, `updateSearch`) / cart / save **untouched**.

| Kahan | Key | Kya hota hai |
|---|---|---|
| Search | **Enter** | Barcode ya SKU **bilkul barabar** (ek product) → seedha cart · warna sirf **ek** product mila → seedha cart · warna list ka pehla product highlight + focus list |
| Search | **↓** | List ka pehla product highlight |
| List | **↓ / ↑** | Highlight neeche / upar (auto-scroll, key dabaye rakho to repeat) |
| List | **Enter** | Highlighted product cart (naya = qty 1, pehle se = +1) |
| List | **↑** (sab se upar) / **Esc** | Wapas search (kuch add nahi, text wahi) |
| Keyboard se add ke baad | — | Search text **saaf** + provider `searchQuery` '' + **search focus** |
| Mouse | single click / double-click | click = highlight · double-click = cart (pehle jaisa, text saaf NAHI) |
| Screen khulte hi | — | Search par cursor (S28) — seedha likho / scan karo (New + Edit PO dono) |
| Screen par kahin bhi | **F1** / **Ctrl+F** (Mac: **Cmd+F**) | Search par cursor + poora text select (S28) — cart field mein hon tab bhi |

- **S28:** `HardwareKeyboard.instance.addHandler(_onGlobalKey)` (initState / dispose) — F1 (bina modifier) ya Ctrl/Cmd+F (bina Alt/Shift). `ModalRoute.of(context)?.isCurrent != true` → dialog (supplier, date picker, confirm) upar ho to kuch nahi. `_focusSearch()` = highlight hatao + focus + select all. Branch Return screen bhi F1 / Ctrl+F istemal karti hai — dono apps ek jaisi. Test: auto-focus, F1 / Ctrl+F / Cmd+F cart jaise field se, dialog khula → kuch nahi → 5/5 (temp, delete).
- **S29 — Purchase Orders list screen:** **Ctrl+N** (Mac: **Cmd+N**) → New Purchase Order (wahi `_navigateToInvoice(newType: PoType.purchase)` jo button chalata). `purchase_order_screen.dart` mein `HardwareKeyboard` handler (initState/dispose — screen sidebar par khuli ho tabhi zinda); sirf N + Ctrl/Cmd, Alt/Shift ke saath nahi; dialog ya invoice screen upar ho to nahi; `_opening` flag → do baar nahi khulti. Button par chip `Ctrl N` (Mac `⌘ N`). Purchase Return ka shortcut NAHI. Test (temp, delete): hint layout 1440/1000px, Ctrl+N + Cmd+N → sirf ek push (N do baar dabane par bhi), sirf N / Ctrl+Shift+N → kuch nahi, dialog khula → kuch nahi → 6/6.
- **S30 — Alt+N bhi** (user ki request, sidebar ke Alt shortcuts jaisa; Ctrl+N bhi qaim). Alt akela chahiye: Ctrl/Cmd ke saath nahi (Windows **AltGr = Ctrl+Alt** → ignore), Shift ke saath nahi. Sidebar ka Alt handler N par `false` deta (N kisi menu ka nahi) → takraav nahi. Chip: `Ctrl N · Alt N` (Mac `⌘ N · ⌥ N`). Test (temp, delete): Ctrl+N / Cmd+N / Alt+N / right-Alt+N → ek push; sirf N / Ctrl+Alt+N / Alt+Shift+N / Ctrl+Shift+N → kuch nahi; dialog → kuch nahi; hint 1440/1000px → 11/11. **Windows par asal test NAHI hua** (Mac par chala).

- Panel `ConsumerStatefulWidget`: `_searchCtrl`, `_searchFocus`, `_listFocus` (list ke gird `Focus.onKeyEvent`), `_highlight`, `_scroll`, `_highlightKey` (sirf highlighted item par GlobalKey).
- **`_filterProducts(raw)`** — build + Enter dono isi se. **Barcode scanner** text likh kar rebuild se PEHLE Enter bhejta hai → Enter par taaza text se dobara filter (warna purani poori list dekhta tha — test mein pakda).
- Exact match ka faida: barcode `111222` dono `111222` aur `1112223` mein "contains" hai — exact wala hi add hota.
- **Scroll:** highlighted item bana ho → `Scrollable.ensureVisible` (center); na bana ho (tez ↓) → `(maxScrollExtent + viewport) / count` se andaze ka `jumpTo`, phir agle frame ensureVisible (3 koshish).
- TextField `onEditingComplete: () {}` — Enter par khud unfocus nahi hota; focus hum decide karte.
- Highlight rang: **neela** (`info` 2px border + `infoLight`) — cart wale purple se alag. Border 2px par padding 1px kam (height same).
- Sidebar Alt shortcuts yahan band (Purchase Invoice pushed route — S26 guard), takraav nahi.
- **Test:** temp widget test (asal theme, fake products 42): Enter → list → ↓↓ Enter = 3rd product + text saaf + focus ✅ · 25× tez ↓ → auto-scroll ✅ · ↑ top / Esc → search ✅ · barcode exact (substring wala doosra bhi) → seedha cart, dobara scan qty 2 ✅ · SKU exact ✅ · ek product → seedha cart ✅ · double-click pehle jaisa ✅ → 5/5, test delete. `flutter analyze` — 0 naye issue. **Asal scanner / app mein nahi dekha.**

---

## Session 37 — Deleted Products screen + Recover ⭐

> **Maqsad (27 Dec 2026):** delete hue products alag screen par poori detail ke saath, aur wahan se wapas active stock mein. Access sirf Owner kisi ko de sakta hai. Sidebar INVENTORY → **Deleted Products** (Alt+T).

### Feature (`lib/features/warehouse/deleted_products/`)
| File | Kaam |
|---|---|
| `domain/deleted_product_model.dart` | `DeletedProduct` (ProductModel + deletedBy), `BarcodeConflict`, `RestoreException` |
| `data/deleted_products_datasource.dart` | `getDeleted` · `barcodeConflicts` · `restore` |
| `presentation/provider/deleted_products_provider.dart` | state + `kDeletedRestoreKey` |
| `presentation/screens/deleted_products_screen.dart` | S19 list pattern: search, 50/page, row tap = detail, Recover button |
| `presentation/widgets/deleted_product_dialogs.dart` | detail dialog (saari fields + History) · recover confirm |

### Recover kaise chalta hai (ek `runTx`)
- `deleted_at = NULL, is_synced = false` → sync Supabase ko khud bhej deta hai. **Migration nahi chahiye.**
- Stock qty, price, Active/Inactive wahi jo delete ke waqt the; koi stock movement nahi banti. Inventory row na ho to 0 qty wali ban jati.
- **Barcode takraav:** delete ke baad wahi barcode kisi aur product ya pack size par lag gaya ho to dialog pehle batata hai; Recover par woh barcode is product se hat jata hai (doosre ka nahi chhedte). Beech mein naya takraav aaye to recover rukta hai aur list taaza hoti hai. Koi barcode na bache to `NULL` (khaali array `{}` UNIQUE se takrata hai).
- SKU takraav mumkin nahi (UNIQUE deleted rows ko bhi ginta hai).
- **History:** `product_audit_log.change_type` CHECK sirf create/update/delete leta hai → recover `update` + `deleted: Haan → Nahi` likha jata; `ProductAuditLog.isRestore` se History mein "Product Recover Kiya".

### Access — `ownerGrantOnly` (`warehouse_permission_catalog.dart`)
- Kisi role ke default mein nahi (Manager bhi nahi). `guardOwnerOnly`: Owner ke ilawa koi editor na de sakta na le sakta — toggle, "Sab", sab access do, doosre user jaisa, role default, sab band rahte hain.
- `view` = list + detail · `restore` = Recover button (provider bhi check karta hai).
- Aage koi aur module sirf Owner ke haath mein rakhna ho to `ownerGrantOnly` set mein key daal do.

### Test
- Temp tests (delete kar diye): alag khaali PostgreSQL (sirf schema copy) par restore, stock/price wapas, history, barcode takraav (product + pack), rollback, dobara recover, inventory row na hona ✅ · fake data se UI poora flow 1366 / 1000 / 420px ✅ · Permissions screen Owner aur Manager dono ✅ · `flutter analyze` 0 errors.
- Purane warehouse tests: 237 pass / 19 fail — S37 se pehle ke code par bhi bilkul yahi (S37 se pehle ke masle).
- **NAHI hua:** asal app mein click karke nahi dekha, Supabase sync chala kar nahi dekha, Windows par nahi chalaya.

---

## Session 36 — Purchase Invoice detail popup: "Print Invoice" ab print karta hai ⭐

**Masla:** `po_detail_dialog_widget.dart` ka Print Invoice button sirf `TODO` tha (popup band kar deta tha, print nahi).

**Fix:**
- Naya file [`po_invoice_pdf.dart`](lib/features/warehouse/purchase_invoice/presentation/widgets/po_invoice_pdf.dart) — `PoInvoicePdf.printInvoice(order)` / `buildPdf(order)`. `Printing.layoutPdf` → system print dialog. Built-in Helvetica (internet nahi chahiye; Urdu/unicode characters print nahi honge — `—` ki jagah `-`).
- `_DialogFooter` ab Stateful: click → spinner, popup khula rehta hai, error par red SnackBar.
- **Status `ordered`** → A4 **landscape**, title "PURCHASE ORDER", har product ke aage 3 **khali** columns (amber): **New Qty · New Price · New Subtotal** (row height 24 — hath se likhne ke liye), upar note, totals ke saath khali **NEW TOTAL** box, signature "Checked by (maal aane par)".
- **Baqi status** (received, partial, draft, cancelled) → A4 portrait normal invoice ("PURCHASE INVOICE"; draft = "PURCHASE ORDER"; return = "PURCHASE RETURN"). Columns: # · Product (+SKU) · Qty · Purchase Price · Discount · Sale Price · Subtotal. Totals: Subtotal, Discount, Tax (agar >0), Total, Paid, Remaining. Notes + 3 signatures. Footer: printed time + page X of Y; table header har page par repeat.
- Test: temp test se ordered + received PDF bana kar dekhe, phir test delete. `flutter analyze` 0 errors.
- **macOS HANG fix (12 Dec 2026):** `Printing.layoutPdf` default `dynamicLayout: true` → macOS `PrintJob.swift` `knowsPageRange` main thread ko `semaphore.wait()` par rok kar Dart se PDF mangta hai; naye Flutter (UI + platform thread merged) mein Dart chal hi nahi pata → deadlock, app hang. Ab PDF **pehle** banta hai aur `dynamicLayout: false` (native ek dafa bytes leta hai, phir panel). Yahi fix supplier wale `po_invoice_screen.dart` `_printInvoice` mein bhi. **Rule: warehouse mein har `Printing.layoutPdf` par `dynamicLayout: false` + precomputed bytes.** (Branch `print_service.dart` mein bhi layoutPdf hai magar sirf mobile path — branch code nahi chhoote.) Windows par abhi test baqi.

---

## Session 35 — Purchase Invoice: supplier shortcut (Ctrl/Alt+S + ↑↓ Enter) · Delivery date default aaj ⭐

| Kahan | Key | Kya hota hai |
|---|---|---|
| Invoice screen par kahin bhi (cart field ke andar bhi) | **Ctrl+S** / **Alt+S** (Mac **⌘S** / **⌥S**) | Supplier dropdown khulta, search par cursor |
| Dropdown khula | type | name / company / phone (prefix) se filter — highlight wapas pehle par |
| Dropdown khula | **↓ / ↑** | Highlight (neela, left 3px border) neeche / upar, auto-scroll, dabaye rakho to repeat; kinaron par ruk jata |
| Dropdown khula | **Enter** | Highlighted supplier select + dropdown band |
| Dropdown khula | **Esc** | Band (package ka apna) |

- **File:** `purchase_invoice_widgets/po_cart_panel.dart` (`_PoInvoiceHeaderWidgetState`). `HardwareKeyboard.instance.addHandler(_onKey)` (initState / dispose). dropdown_search v7 mein arrow navigation NAHI — highlight khud: `_supHl` (ValueNotifier) + `itemBuilder` mein `ValueListenableBuilder`; dikhti list = `getPopupState.getLoadedItems`; `onDisplayed`/`onDismissed` se `_supOpen`; `onItemsLoaded` (filter) → highlight 0; `ListViewProps(controller, itemExtent: 60)` → scroll. Enter = `closeDropDownSearch()` + `changeSelectedItem()` (→ `onSelected` → `selectSupplier`). Mouse se khole dropdown mein bhi ↑↓ Enter chalte.
- **Key ka rule:** S + (Ctrl/Cmd **ya** Alt, dono nahi — Windows AltGr = Ctrl+Alt ignore), Shift ke saath nahi. Dialog / date picker upar ho to kuch nahi (`ModalRoute.isCurrent`). Sidebar Alt+S (Stock) yahan band hai (pushed route, S26) → takraav nahi. Product search ka F1 / Ctrl+F alag.
- Dropdown ka purana `key: ValueKey(suppliers.length)` ab **GlobalKey** — supplier ginti badalne par naya GlobalKey (wahi recreate rule).
- "Supplier" label ke saath chip **`Ctrl S · Alt S`** (Mac `⌘ S · ⌥ S`) + tooltip. ListTile ab `dense` + compact (60px row).
- **Delivery Date default = aaj** (`purchase_invoice_provider.dart`: constructor + `clearCart()`; pehle `null` tha aur "Delivery date set karo" warning aati thi). Order date pehle se aaj. **Edit PO** mein DB wali date hi load hoti hai (khaali ho to khaali).
- **Test:** temp widget test (asal theme, fake suppliers 25) — dates aaj + clearCart ke baad bhi aaj · Ctrl+S → "Ali" → ↓↓↓ (3 par ruka) → Enter = 3rd · Alt+S → ↑ top → 15× ↓ auto-scroll → Enter = 16th · sirf S / Ctrl+Shift+S / Ctrl+Alt+S → kuch nahi · dialog khula → nahi · mouse se khola + ↓ Enter → 5/5, test delete. `flutter analyze` 0 naye issue. **Asal app / Windows par nahi dekha.**

---

## Session 34 — New Purchase Invoice: cart row se barcode print + naya barcode ⭐

> Cart ki har line par (delete se pehle) **barcode icon** (`Icons.barcode_reader`) → `PoBarcodePrintDialog`. New + Edit PO + Purchase Return sab mein (ek hi cart row).

| File | Kaam |
|---|---|
| `purchase_invoice/.../purchase_invoice_widgets/po_barcode_print_dialog.dart` | **Naya** — dialog + `PoBarcodeLabelPrinter` (40×30 mm, `PrintBarcodeWidget` wala hi label: JAN GHANI · naam · code128 · number · Rs; Xprinter / default printer) |
| `po_cart_row_widget.dart` | Barcode icon (tooltip "Barcode print / naya barcode") |
| `po_cart_table_header.dart` | Aakhri khaali column 28 → 60 (2 icons) |
| `warehouse_stock_inventory/data/datasource/product_remote_datasource.dart` | Naya **`addBarcode()`** — `runTx`: `pg_advisory_xact_lock('product_barcode:'+code)` → duplicate check (is warehouse ka koi bhi product; `product_pack_sizes` agar table ho, `to_regclass`) → `barcode = array_append(...)`, `updated_at`, `is_synced=false` → `product_audit_log` 'update'. Sirf barcode jodta — naam/qeemat/stock nahi chhoota |
| `…/presentation/provider/product_provider.dart` | **`addBarcode(productId, code)`** → `String?` (null = kamyab); `allProducts` mein product taaza. `isLoading`/`errorMessage` NAHI chhoota (Stock screen ka spinner/snackbar na bhadke) |

**Dialog:**
- Barcodes **`productProvider` se live** (PoProduct mein barcodes nahi). Koi barcode na ho → **SKU** row (tag "SKU", PrintBarcodeWidget jaisa).
- Har row: checkbox · code128 preview · number (+ "NAYA" tag agar isi dialog mein save hua) · copies stepper (default **1**, max **500**, qty badle to row khud chun li jati). Shuru mein **sab chune**. "Sab chunein" tristate + "N barcode · x chune · y labels".
- **Print (y labels)** — sirf chune hue, har ek apni copies. Kamyab → dialog band + green snackbar; fail → dialog mein laal message.
- **Label ki qeemat = cart ki Sale Price** (> 0), warna product ki selling price (header mein "Label par Rs X").
- **Search (autofocus):** likho → list filter. Mojood barcode + Enter → chun liya, text saaf. **Naya** + Enter → focus **Save** par (dobara Enter = save) — ghalti se seedha save nahi. Save → `addBarcode` → naya barcode list mein chuna hua (copies 1) + hamesha ke liye product ka (Stock screen / PO search / scan / sync sab mein).
- Validation: khali jagah nahi, printable ASCII, max 40 (`kPoBarcodePattern`). Error messages: "pehle se is product par hai" · "pehle se '<naam>' par mojood hai" · "kisi pack size ka hai".
- **Save ijazat = `stock.edit`** (product info). Na ho → Save band + "ijazat nahi" line; print sab ke liye.

**Test:** temp `flutter test` (asal theme, fake datasource) — list/checkbox/copies ginti, search filter, duplicate + invalid error, Enter → Save focus → save, NAYA tag, dobara kholne par naya barcode qaim, SKU fallback, bina ijazat Save band, PDF pages = copies ka jod · **local TEST DB** par asal `addBarcode` (append + `is_synced=false` + audit row, same-product / doosre product duplicate reject, phir sab wapas + audit row delete) → 4/4 pass, tests delete. `flutter analyze` — koi naya issue nahi. **NAHI hua:** asal printer par print, asal app mein click.
- ⚠️ `PdfGoogleFonts` (Nunito) internet se aate hain — offline par Helvetica fallback (purane PrintBarcodeWidget jaisa hi).

---

## Session 33 — Custom PACK barcodes (chini 500 g / 1 KG / 2 KG) ⭐⭐

> **Maqsad:** Warehouse mein khud pack hone wale products (chini, chawal …) ke **har pack size ka EK barcode** — us size ke sab packets par wahi. Store POS scan kare to product + pack ki qty cart mein. **Stock product ki unit (kg) mein hi** — packing se stock nahi badalta. Assign Stock / PO / Inventory Balance **unchanged**.

### DB — `product_pack_sizes` (local + Supabase, sync hota hai)
- Migration: `…/zero_start_schema/product_pack_sizes_migration_supabase.sql` (Supabase SQL editor) + `…_local.sql` (pgAdmin, warehouse_db). **Pehle Supabase, phir local.** App mein `ensureTable()` safety net bhi (local). Local TEST DB par chal chuki (29 Nov 2026). ⚠️ **Supabase (testing + production) aur production local par abhi NAHI chali.**
- Columns: id, warehouse_id, product_id, barcode, pack_label, pack_qty `numeric(12,3)` (product unit mein: kg ka 500 g = 0.5), sale_price (NULL = product price × qty, round), is_active, sort_order, created_by(_name), created/updated/deleted_at, is_synced, synced_at. `UNIQUE (warehouse_id, barcode)`. FK jaan-bujh kar NAHI. Supabase RLS OFF (baaki warehouse tables jaisa).
- Sync: `_allTables` mein `warehouse_products` ke baad (`product_pack_sizes`). Har write `is_synced = false`.

### Barcode
- EAN-13: **`20` + 10 digit sequence + check digit** (GS1 in-store range — kisi company ke barcode se takraav nahi). Pehla `2000000000015`, phir `…022`, `…039`.
- Number = is warehouse ke `20…` pack barcodes ka MAX + 1, `pg_advisory_xact_lock` ke andar (do computer ek saath → same number nahi). Kisi product ke `barcode[]` ya pack se mile to agla number.
- **Barcode + pack_qty kabhi edit nahi** (chhape label market mein). Sirf label / qeemat badlo, ya band karke naya banao. Same product ka same qty wala sirf EK active pack.

### Files
| File | Kaam |
|---|---|
| `warehouse_stock_inventory/data/model/product_pack_size_model.dart` | `ProductPackSize` (+ `effectivePrice`) · `PackSizeHelper` (`autoLabel` kg 0.5 → "500 g", `buildBarcode`, `ean13Check`, `isValidEan13`) |
| `…/data/datasource/product_pack_datasource.dart` | `getForProduct`, `activeCountByProduct`, `add` (tx + lock + barcode), `update` (label/price), `setActive` (chalu par same-qty clash check). `instance` test mein fake se badal sakte (`ProductPackDatasource.test()`) |
| `…/presentation/widget/product_packs_dialog.dart` | **Stock ⋮ → "Pack sizes / barcode"**: qty → label khud → (qeemat optional, khaali = auto) → Add · har pack: barcode (copy), "= 1 kg · Rs 230 (auto)", **Label print** (kitne copies? max 500), ⋮ label/qeemat · band/chalu. `stock.packs` na ho → sirf dekhna + print |
| `…/presentation/widget/pack_label_printer.dart` | 40×30 mm label: JAN GHANI · Pack date · naam · **PACK SIZE** · EAN-13 · number · Rs. Printer chunao `PrintBarcodeWidget` jaisa (Xprinter / default) |
| `warehouse_stock_inventory_screen.dart` | ⋮ menu mein naya item (`onPacks`) |
| `warehouse_permission_catalog.dart` | Stock mein naya action **`stock.packs` ("Pack sizes")** — role defaults mein ON (Stock wale sab actions) |
| `warehouse_supabase_sync_service.dart` | `_allTables` + `product_pack_sizes` |

### 🤝 Store POS ke liye contract (doosre developer ka kaam — hum branch code NAHI chhooté)
1. **Data:** Supabase `product_pack_sizes` → store local table (misaal `branch_pack_barcodes`) — sirf apne warehouse ke `is_active = true AND deleted_at IS NULL`. Branch sync mein add (offline scan isi se).
2. **Scan ki tarteeb:** (a) pack table mein `barcode` mila → product `product_id` + qty = `pack_qty` → cart (wahi product pehle se ho to qty jama) · (b) nahi mila → product `barcode[]` (abhi jaisa, qty 1).
3. **Qeemat:** `sale_price` ho to har pack wahi; NULL → product sale price × `pack_qty` (round).
4. **Receipt:** "Chini (1 KG)"; behtar hai invoice line mein pack id / barcode bhi save ho (pack-wise report).
5. ⚠️ Cart / stock / sale return / counting **fractional qty (0.5, 1.5)** sahi handle karein (pehle `total_items integer` jaisa masla na aaye).

### Test
- Local TEST DB (asal datasource, product "Suger" kg): 0.5 / 1 / 2 → `2000000000015 / 022 / 039` (sequence + valid EAN-13, `barcode` library bhi accept) · same qty dobara → error · band → naya 1 KG chala · purana chalu → clash error · label/price update · count · ghalat product → error · `is_synced=false` ✅ · test rows delete (0 bachi).
- Widget test (fake datasource, asal theme): owner add 3 + auto label + "Rs 460 (auto)" + duplicate error + band + print dialog · `stock.packs` ke baghair staff → Add / ⋮ nahi, print hai ✅ · label PDF bana kar dekha ✅. Tests delete. `flutter analyze lib` 0 errors.
- **NAHI hua:** asal printer par print, asal app mein click, Supabase sync (table abhi Supabase par nahi).

---

## Session 32 — Assign Stock: product search keyboard flow (Purchase Invoice jaisa) ⭐

> **Sirf ek file:** `assign_stock/presentation/widgets/assign_stock_product_list_panel.dart`. Provider (`addToCart`, `updateSearch`) / cart / assign **untouched**. S27/S28 (New Purchase Invoice) ka hoo-ba-hoo copy.

| Kahan | Key | Kya hota hai |
|---|---|---|
| Screen khulte hi | — | Search par cursor (seedha likho / scan karo) |
| Search | **Enter** | Barcode ya SKU **bilkul barabar** → seedha cart · warna sirf **ek** product mila → seedha cart · warna list ka pehla highlight + focus list |
| Search | **↓** | List ka pehla product highlight |
| List | **↓ / ↑** | Highlight neeche / upar (auto-scroll, dabaye rakho to repeat) |
| List | **Enter** | Highlighted product cart mein |
| List | **↑** (sab se upar) / **Esc** | Wapas search (kuch add nahi) |
| Keyboard se add ke baad | — | Search text saaf + search focus |
| Mouse | single / double-click | click = highlight · double-click = cart (pehle jaisa, text saaf NAHI) |
| Kahin bhi (cart qty field se bhi) | **F1** / **Ctrl+F** (Mac **Cmd+F**) | Search focus + text select · dialog khula ho to kuch nahi |

- List order pehle jaisa: aakhri edit hua product (`updated_at`) upar. `_filterProducts()` build + Enter dono mein (scanner ka tez Enter).
- Assign ka `addToCart` pehle se cart mein ho to kuch nahi karta (PO jaisa +1 NAHI) — qty default poora available stock (S21). Negative stock → error snackbar (provider, pehle jaisa).
- Highlight neela (`info` 2px + `infoLight`), cart wale purple se alag.
- Sidebar Alt shortcuts se takraav nahi (F1 / Ctrl+F alag). Assign screen sidebar ka hissa hai (push nahi), handler sirf jab screen khuli ho.
- **Test:** temp widget test (asal theme, fake repo + 40 products) — auto focus · Enter → ↓↓ Enter = 3rd + saaf + focus · 25× ↓ auto-scroll · Esc / ↑ top → search · barcode exact (substring wala bhi) · SKU exact · ek match · F1 / Ctrl+F / Cmd+F cart field se · dialog khula → nahi · double-click pehle jaisa → 5/5, test delete. `flutter analyze` 0 errors. **Asal scanner / app mein nahi dekha.**

---

## Session 31 — Warehouse Permissions (user-wise access, branch jaisa) ⭐⭐

> **Maqsad:** Branch ke `PermissionsScreen` jaisi warehouse screen — har user kaun si screen dekhe aur kya kar sake (Add / Edit / Delete / Pay / Reverse / Accept…). Sidebar ADMIN → **Permissions** (Alt+G). Reference: `lib/features/branch/permissions/` (branch code chhuna nahi).

### Catalog (`warehouse_permissions/domain/warehouse_permission_catalog.dart`) — 20 modules · 55 keys
Key = `<module>.<action>`. Pehla action hamesha `view` (sidebar + screen).
| Group | Module (key) | Actions |
|---|---|---|
| Overview | Dashboard (`dashboard`) · Reports (`reports`) | view |
| Inventory | Stock (`stock`) | view, create, edit (**Edit info** — naam, barcode, price, category, min/max/reorder…), qty (**Qty edit** — stock ki miqdar), delete — info aur qty ALAG (23 Nov 2026) |
| | Assign Stock (`assign_stock`) | view, create (Assign button) |
| | Branch Returns (`branch_returns`) | view, approve (Accept/Reject) |
| | Inventory Balance (`inventory_balance`) | view, create (Create Request tab; warna sirf History) |
| | Category (`category`) | view, create, edit (delete UI pehle se band) |
| | Company (`company`) | view, create, edit, delete |
| | Deleted Products (`deleted_products`) | view, restore (Recover) — ⭐ S37 **owner-only grant** |
| Purchasing | Purchase Order (`purchase_order`) | view, create (New PO + Ctrl/Alt+N), edit, return (Purchase Return) |
| | Supplier (`supplier`) | view, create, edit, delete, pay (list ⋮ + detail "Pay Amount"), reverse (ledger ↺) |
| Finance | Finance (`finance`) | view, create (Cash In) |
| | Cash Requests (`cash_request`) | view (Finance button + dashboard tile), approve (Accept/Reject + har screen wala global card) |
| | Expense (`expense`) | view, create, edit |
| | Salary (`salary`) | view, pay (Pay button) — delete payment UI app mein band hai isliye key nahi |
| | Employees (`employee`) | view (Salary ka Employees button), create, edit, delete |
| Admin | Link Stores (`link_stores`) | view, create (Link Store) |
| | Users (`users`) | view, edit (naam / role), delete (Permissions screen ka 🗑) — **Naya user + Password SIRF Owner** (26 Nov 2026: `users.create` / `users.password` keys hata di; purani saved keys ka ab koi asar nahi). Users screen sidebar se band (23 Nov 2026) |
| | Permissions (`permissions`) | view, edit |
| | Backup (`backup`) | view, create (Backup Lein) |

- **OWNER = `isFullAccessRole`** → hamesha sab, editor mein lock; Owner **kisi ka bhi** access de / le sakta hai (Manager ka bhi). (User ki request, 22 Nov 2026 — pehle Owner ka menu chhota tha.)
- **Manager** default = sab keys (S37: siwaye `ownerGrantOnly` = Deleted Products), lekin lock NAHI — Owner kam kar sakta hai. `canEditRole(editor, target)`: Owner → sab (Owner khud lock); baaki → sirf Staff / Data Entry (Manager ka access sirf Owner badle).
- **Staff / Data Entry** defaults = S31 se pehle ke sidebar menus (us module ke saare actions).
- **Password badlna — SIRF Owner** (26 Nov 2026; 23 Nov ko Manager ko bhi diya tha, wapas liya): `canChangePassword(...)` = `isFullAccessRole(editorRole)`. Owner kisi ka bhi (apna, Manager, Staff…). Baaki kisi role / permission se NAHI.
  - Permissions editor header mein **"Password badlein"** button (rule ke mutabiq) → `_ChangePasswordDialog` (naya + dobara, min 6, show/hide) → `UserNotifier.changePassword()` → `UserRemoteDataSource.updatePassword()` (`password_hash` = `PasswordHelper.hash` SHA-256, `is_synced = false` taake Supabase par bhi jaye; row na mile to error). Users screen ke Edit dialog mein password field bhi isi rule se (ijazat na ho to field chhupa + save par password clear). Naya user banate waqt password sab ke liye (pehle jaisa).
- **Naam / Role badlna** (23 Nov 2026) — Permissions editor header **"Naam / Role"** button → `_EditUserDialog` (poora naam + role dropdown) → `UserNotifier.updateNameRole()` → `UserRemoteDataSource.updateNameRole()` (`full_name`, `role`, `is_synced = false`). Rule `canEditUser(...)`:
  - **Owner** → sab ka (apna bhi, lekin **apna role nahi** — sirf naam), koi bhi role de sakta (`assignableRoles`).
  - **Baaki** → `users.edit` chahiye + sirf **Staff / Data Entry** users ka (apna, Owner, Manager ka NAHI), aur sirf Staff / Data Entry role de sakte (promote nahi).
  - Custom access wale user ka role badle to custom keys wahi rehti hain (dialog warning deta hai; naye role ke default chahiye to ⋮ → Role ke default).
- **Naya user / Delete — Permissions screen se** (23 Nov 2026):
  - Left list header **"Naya user"** (`canCreateUser`: **SIRF Owner**, 26 Nov 2026) → wahi `AddUserDialog`. Role options `assignableRoles` (non-owner sirf Staff / Data Entry). **Username ab chhote huroof mein save** (login `toLowerCase()` karke dhoondta hai — capital wala username kabhi login nahi hota tha, e.g. `warehouseUser`).
  - Editor header 🗑 (`canDeleteUser`: apna kabhi nahi; Owner baaki sab; dusre `users.delete` + sirf Staff / Data Entry) → confirm → soft delete (`deleted_at` + ab `is_synced = false`).
  - Screen `userProvider.errorMessage` par snackbar dikhati hai (clearError nahi — AddUserDialog usi se band hota hai).
- **Stock Edit dialog** (`stock_inventory_dialog.dart`, edit mode): `stock.edit` na ho → info hissa lock (dikhta, click/focus nahi, validation nahi) aur save par product purana; `stock.qty` na ho → "Update Stock" lock aur save par purani qty. Upar peela banner batata hai kya band hai. ⋮ Edit item `stock.edit` YA `stock.qty` par dikhta. Role defaults mein dono ON (pehle jaisa). ⚠️ Pehle se custom-save users ke paas `stock.qty` nahi hoga — zaroorat ho to Permissions se de dein.
- **Users screen** (abhi sidebar se band): Owner role sirf Owner de sakta hai (`add_user_dialog` dropdown mein Owner option sirf Owner ko; non-owner Owner user edit kare to role dropdown band); Owner rows par Edit / Delete sirf Owner ko.

### Storage — SIRF LOCAL (`warehouse_user_permissions`)
- `user_id uuid PK, warehouse_id, perm_keys text[], updated_by, updated_by_name, created_at, updated_at`. Row nahi = role default; row = exact keys (khaali array = sab band). `warehouse_users` ALTER nahi (owner postgres). FK nahi.
- Migration: `…/zero_start_schema/warehouse_user_permissions_migration.sql` (v3.12 → v3.13, idempotent) + `ensureTable()` safety net (Backup jaisa). Supabase sync NAHI (`_allTables` mein nahi).

### Provider (`presentation/provider/warehouse_permissions_provider.dart`)
- `warehousePermissionsProvider` — `saved` (DB) + `draft` (unsaved) + `resetPending`; `toggle` (koi action on → view on; view off → poora module off), `toggleModule/Group`, `grantAll/revokeAll/copyFrom/resetToRoleDefaults/discard/save`.
- **`warehouseAccessProvider`** → `WarehouseAccess.can('supplier.pay')` / `canView('stock')` — logged-in user ka **saved** access (draft ka asar nahi). Naye button par yahi use karo.
- SideBar `initState` par `load(force: true)`.

### Screen (`presentation/screens/warehouse_permissions_screen.dart`)
TopBar · 3 KPI (Users / Custom access / Full access) · left users list (search, role badge, CUSTOM / INACTIVE tag, unsaved dot) · right editor: group sections ("Sab" tristate) → module row (checkbox = view + hint) + action chips · ⋮ (Sab access do / Sab band / Doosre user jaisa / Role default) · footer (count, Cancel, Save). Lock: Owner (full), **apna khud ka access** (self-lockout se bachao), Manager (jab editor Owner na ho), ya `permissions.edit` na ho. Save par koi screen na bache to confirm.

### Sidebar (`core/widget/sidebar/sidebar_widget.dart`)
- `NavItem.permKey` (required); 3 role lists → ek `_allItems` + `_visibleItems(access)`. Selection ab **label** se (`_selectedLabel`) — permission badle to galat screen na khule. Alt shortcuts bhi visible items par.
- Koi item na ho → `_NoAccessView` (message + Logout). Cash request card sirf `cash_request.approve` par.

### Screens jinke buttons gate hue (hide / disable)
user dialog + users screen (Owner guard) · stock inventory · assign cart summary ("Assign ki ijazat nahi") · branch return detail · inventory balance · category · company · purchase order (+Ctrl/Alt+N) · supplier list + detail · finance header · cash requests screen · dashboard cash tile · expense · salary tracking (accountant read-only mode unchanged) · employees · users · link stores · backup.

### Test
- `flutter analyze` — 0 errors, issue count same.
- Temp `flutter test` (delete kar diye): role defaults = purane menus ✅ · local test DB par save / load / khaali save / reset ✅ · fake-data render 1440 / 1000px (staff edit, manager lock) 0 overflow ✅ · access provider ✅.
- **NAHI hua:** asal app chala kar har screen ke buttons nahi dekhe; production DB par migration nahi chali.

### ⚠️ Dhyan
- Jis ke paas `users.edit` ho woh kisi ka role **Manager** kar sakta hai (Manager default = sab, siwaye Deleted Products). Owner role sirf Owner de sakta hai.
- Production par pehle migration chalao (ya `warehouseuser` ko CREATE ijazat ho to app khud table bana legi).

---

## ⚠️ Known Open Issues (pending fixes)

### A. Cash chain drift — `cash_in_hand_before/after` snapshots
> Root cause discovered Sep 2026. Fix approach agreed (Option D short-term + Option A long-term) but NOT yet implemented.

- **Symptom:** Purani rows ke `before/after` chain break ho jati hai jab koi bhi code path `warehouse_cash_transactions.amount` UPDATE karta hai purani row par.
- **Offending code paths:**
  - `updateExpense()` — [warehouse_expense_repository.dart:163-226](lib/features/warehouse/warehouse_expense/data/warehouse_expense_repository.dart:163) Step 2 mein linked cash_txn ki amount update karta hai.
  - `updatePO()` — purchase_order_remote_datasource.dart (received-branch).
  - `deletePayment()` — [employee_repository.dart:249](lib/features/warehouse/employee/data/employee_repository.dart:249) salary delete par amount=0 set.
- **Design flaw:** `warehouse_finance.cash_in_hand` trigger-recomputed hai (sahi rehta), lekin per-row `before/after` insert-time snapshot hai — edit par recompute nahi hoti → subsequent rows historically wrong.
- **Recommended fix:** Immutable historical rows + reversal-entry pattern (`entry_type='adjustment'` new type) instead of editing amount. Naye edit se ek adjustment row bane, purani row untouched.
- **Also secondary:** `_insertTransaction()` mein `runTx` + `SELECT ... FOR UPDATE` wrap missing — race window still exists for concurrent inserts.
- **Trigger status:** `fn_update_cash_in_hand()` production laptop par salary case **already correct** (verified with `pg_get_functiondef`). No trigger update needed.
- **Sync:** one-way local → Supabase confirmed. Supabase-side trigger not needed.
- Details in personal memory `janghani-cash-chain-drift-bug.md`.

### B. Inventory Balance — Store apply ABSOLUTE hai, delta nahi (STORE side — doosre developer ka)
> Apply step ab **ban chuka hai** (Shahabmustafa, 13 + 16 Sep 2026), lekin `stock = physical_stock` (absolute) — warehouse ka `delta` nazar-andaz. Tafseel + tajweez: **Session 16 §2** aur shared doc (https://claude.ai/code/artifact/7ce71763-6903-4801-862f-a1b5bb9ff827).
- **Feature paths:**
  - Warehouse: [`lib/features/warehouse/inventory_balance/`](lib/features/warehouse/inventory_balance/)
  - Reviewer: [`lib/features/accountant/accountant_inventory_review/`](lib/features/accountant/accountant_inventory_review/)
  - Store counting: [`lib/features/branch/inventory_management/`](lib/features/branch/inventory_management/) · Store apply: [`lib/features/branch/inventory_balance/`](lib/features/branch/inventory_balance/)
  - RPC: `supabase/migrations/2026_09_15_inventory_balance_apply_absolute.sql` (`apply_inventory_balance_item`)
- **Sahi formula:** `after = live stock + delta` (count aur apply ke beech sales/transfers ho sakti hain; absolute un ko nazar-andaz karta). Fix store developer karega — hum branch code NAHI chhooté.
- Warehouse side baaqi: #3 sync insert-only, #4b hardcoded password (Session 16 §5).

---

## Project Path
```
/Users/hashimkhan/Desktop/programming/jan_ghani_final/
```

## Schema Path
```
/Users/hashimkhan/Desktop/janghani pos resourses/db releated/schema v3/zero_start_schema/warehouse_zero_start_schema_v3.11.sql
```
