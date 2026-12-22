### 2026-12-22 — Push: customer balance fix, sync tables card, sale invoice report
- Commit + push `origin/main`: customer balance/stale previous_amount fix, Supabase sync tables card (Backup screen), Credit-without-customer guard, sale invoice report product naam wrap + badge, tests.
- Commit nahi kiya: `pubspec.lock`, `macos/Podfile.lock`, `branch_config.json`, screenshots, `supabase/` SQL files (local). Pending: live DB par SQL/visual check.
### 2026-12-20 — Branch sale return: Cash / Credit toggle
- Toggle ab Sale Return mein bhi (Row 1). Cash = customer ho tab bhi cash refund; Credit + customer = refund customer ke khate (odhar) se kam; Credit bina customer = error.
- Files: `sale_return_model.dart`, `sale_return_provider.dart`, `return_payment_dialog.dart`, `cart_panel.dart`. Analyze: koi error nahi. Commit nahi kiya, visual check pending.

### 2026-12-20 — Branch sale invoice: Cash / Credit toggle
- Header mein 2 buttons (Cash default / Credit). Cash par customer select ho tab bhi payment dialog mein poora total cash; udhar nahi banta. Credit + customer = poora total customer ke khate mein; Credit bina customer = save par error.
- Files: `sale_invoice_model.dart` (`isCredit`), `sale_invoice_provider.dart` (`setCredit`), `cart_panel.dart` (`_CashCreditToggle`), `payment_dialog.dart` (`_creditMode`). Analyze: koi error nahi. Commit nahi kiya, app mein visual check pending.

### 2026-12-13 — Push main + tag acc-v1.4.27
- Commit `bc5361c` (Stock Officer: sirf Stock Inventory + Available Stock → `inventory_ground_stock`) `origin/main` par push; tag `acc-v1.4.27` push (Netlify web deploy).
- Commit nahi kiya: `pubspec.lock`, `branch_config.json`, screenshot delete, supabase SQL files (local).
- Pending: Supabase par `2026_12_13_sale_invoice_items_product_index.sql` chalani hai; store_db mein ground stock SQL; branch app ke liye `br-v*` tag; GitHub Actions run check.

### 2026-12-13 — Reports statement timeout (57014) diagnose
- Supabase logs: PostgREST `sale_invoice_items WHERE product_id = ANY(...)` (digital/PMG ids) par Parallel Seq Scan — `sale_invoice_items.product_id` par index nahi; 3 mahine range ~4.4s vs 8s authenticated timeout.
- Fix SQL: `supabase/migrations/2026_12_13_sale_invoice_items_product_index.sql` (user ko Supabase SQL editor mein chalani hai). Pending: chalane ke baad reports dobara check.

### 2026-12-13 — Stock Officer: Available Stock → ground stock table
- Stock Officer ka edit dialog ab sirf 'Available Stock' field; save par `inventory_ground_stock` mein upsert (barcode, product id/name, sale/purchase price, system stock, available stock, category). `branch_stock_inventory` ka stock nahi badalta.
- Files: `ground_stock_datasource.dart`, `edit_dilog_widget.dart`; SQL `supabase/migrations/2026_12_13_inventory_ground_stock.sql` (store_db mein pgAdmin se chalani hai; app bhi table khud bana leti hai). Commit nahi kiya.

### 2026-12-13 — Stock Officer: sirf Stock Inventory screen
- Branch sidebar mein `stock_officer` ko sirf `BranchStockInventoryScreen` (barcode, name, shelf, cost, sale, stock); purchase price ab stock officer ko bhi dikhta hai (`canSeeCost` mein `isStock`).
- LAN stock screen ka experiment wapas hata diya. Commit nahi kiya.

### 2026-12-13 — Accountant dashboard purple → branch navy
- `dashboard_screen.dart`: `AppColor.primary` ki jagah `BranchColor.navy`, cash card gradient navy/slate. Commit nahi kiya.

### 2026-12-13 — Accountant sidebar icons
- Inventory Review → `ic_total_products`, Investment → `ic_bank_net` (pehle dono same icon the). File: `dashboard_screen.dart`. Commit nahi kiya.

### 2026-12-13 — Accountant dashboard: transaction note, Cash Flow panel hata
- `branch_transaction_to_janghani.note` ab select hota hai aur transaction tile mein dikhta hai; "Recent Cash Flow" panel hata kar history full width.
- Files: `dashboard_screen.dart`, `dashboard_model.dart`, `dashboard_remote_datasource.dart`. Commit nahi kiya.

### 2026-12-13 — Website login popup: branch navy theme
- Popup `BranchColor.theme` mein wrap; `auth_widgets.dart` / `accountant_login_form.dart` ab `colorScheme.primary` lete hain (accountant login screen purple hi rehti hai).
- Commit nahi kiya (pending).

### 2026-12-13 — Website hero UI improve
- Hero: chhoti headline, pill trust points, image par red offset card + floating badge, overlapping blob hataya.
- File: `lib/features/website/presentation/widget/website_sections.dart`; commit nahi kiya (pending).

### 2026-12-08 — Push main + accountant web release
- `origin/main` ke warehouse commits merge kiye, phir `feat/branch-ui-redesign` aur `main` push; tag `acc-v1.4.25` (Netlify deploy).
- Pending: GitHub Actions run check; WhatsApp "Rs Rs" bug.

### 2026-12-08 — Mobile: Stock Return cards + Inventory Report
- Graph/Expense/Stock Return reports mein ek row mein 2 KPI cards (`cf75442`).
- Inventory phone: 2x2 values, tabs mein counts, compact expansion tile product cards. Push nahi hua.

### 2026-12-08 — Mobile: tables ki jagah ExpansionTile
- 600px se tang screen par `ReportDataTable` aur `ReportTableCard` expansion tiles banate hain (`ReportExpandTile`).
- Invoice items (Sale Summary list + detail panel) bhi table ke baghair. Push nahi hua.

### 2026-12-08 — Mobile: Customer Report
- Compact customer card (navy initial, balance, limit, Remind); search aur tabs screen par, filter dialog hataya.
- WhatsApp "Rs Rs" bug abhi baqi. Push nahi hua.

### 2026-12-08 — Mobile: Branch Reports list
- `branch_report_list_screen.dart`: navy dabbe mein safed icon, border wale cards, rangeen arrows hataye.
- Baqi reports ke phone layouts abhi pending. Push nahi hua.

### 2026-12-08 — Sab branch reports Customer Report wale design par
- Shared widgets: `accountant/branch_reports/common/layout/report_layout.dart` (header, KPI cards, tabs/search, table).
- Branch Summary ka "Period Summary" card aur din wale expandable cards hata kar KPI cards + table.
- Mobile card layouts zyada tar waise hi. Push nahi hua; asal data par browser check baqi.

### 2026-12-08 — Customer Report (desktop) redesign
- 3 KPI cards, table card mein tabs (All/Credit/Petrol/Over limit) + search; avatar, badges, progress bar hataye.
- Mobile layout waisa hi. Push nahi hua. WhatsApp message mein "Rs Rs" (purana bug) abhi theek nahi kiya.

### 2026-12-08 — Cash Counter Report: Period Summary card hataya
- Screen par sirf Daily Breakdown table; export ki "Period Summary" sheet waisi hi. Push nahi hua.

### 2026-12-08 — Branch reports: naya saada design (pehla marhala)
- Mushtarka KPI card (icon box hataya), table card, toolbar buttons, pagination; web par page title left.
- Profit & Loss poora redesign (3 cards, 2 tables, All/Profit/Loss tabs, Today/Month toggle).
- Pending: user ki manzoori ke baad baqi screens ke apne headers / rows isi design par. Push nahi hua.

### 2026-12-08 — Accountant reports: table header sidebar jaisa navy
- Saari report tables ka header `BranchColor.header` (navy) + safed text; mushtarka `report_widgets.dart` aur alag screens.
- Baad mein Sale Summary ki items tables aur Stock Movement ka header bhi same rang.
- `flutter analyze` mein error nahi; browser mein dekhna baqi. Push / `acc*` tag nahi hua.

### 2026-12-08 — Branch push + tag br-v1.3.32
- `feat/branch-ui-redesign` push; tag `br-v1.3.32` (Windows Branch build): Printer Settings print fix + Cash Out note.
- Bahar rakha: `assets/json/branch_config.json` (phone typo, local password), root screenshot, `supabase/` SQL files.
- Pending: Supabase + branch PC par SQL migrations; accountant web par note ke liye alag `acc*` tag.

### 2026-12-08 — Cash Out mein Note
- Branch Transactions ke Cash Out dialog mein optional note; branch history, accountant report, receive dialog aur export mein dikhta hai.
- SQL: `supabase/migrations/2026_12_08_cash_out_note.sql` (`branch_transaction_to_janghani.note`).
- Pending: pehle Supabase, phir har branch PC ke `store_db` par (`postgres` user) run karna; app mein test.
- `flutter analyze` mein error nahi; `flutter test` 443 pass / 58 fail (pehle jaisa).

### 2026-12-08 — Fix: Printer Settings sale invoice / return print par nahi lagti thin
- Wajah: save login user ki `store_id` par, print `branch_config.json` ki `store_id` se load karta tha; ab dono login wali.
- Return receipt par ab branch naam/address/phone aur cashier line; held invoice print par bhi branch info (`print_service.dart`).
- `flutter analyze` mein error nahi; `flutter test` 443 pass / 58 fail (pehle jaisa). Printer par test baqi.
- Pending: `2026_12_08_invoice_settings_logo_qr.sql` `postgres` user se run karna (local DB mein columns nahi, Save fail hoga).

### 2026-12-08 — Branch push + tag br-v1.3.31
- `feat/branch-ui-redesign` ka saara pending code commit + push; tag `br-v1.3.31` (Windows Branch build). Purani entries ka "Commit nahi hua" ab is commit mein hai.
- Bahar rakha: `assets/json/branch_config.json` (phone mein typo), root screenshots, nayi `supabase/` SQL files.
- Pending: branch PC par SQL migrations run karna. `flutter test` 443 pass / 58 fail.

### 2026-12-08 — Printer Settings: logo, QR code, cashier line, "Software by" edit
- Logo upload (400px PNG, size slider), QR (link + caption + size), cashier label/naam/upar-neeche, "Software by" title + website.
- Files: `printer_settings/`, `core/service/print/print_service.dart`; receipt PDF test se render karke dekhi.
- Pending: `supabase/migrations/2026_12_08_invoice_settings_logo_qr.sql` local `store_db` par run karna; app/printer par test. Commit nahi hua.

### 2026-12-08 — Branch app: database Backup (download) screen
- Sidebar → Shop → Backup: Poora backup (.backup), Sirf schema (.sql), Sirf data (.sql) — `features/branch/database_export/`.
- `pg_dump` dhoondne ka code ab mushtarka: `core/service/db/pg_dump_locator.dart` (warehouse bhi yahi use karta hai).
- "WhatsApp par bhejein" button: number save, poora backup, chat + file folder khulte hain; user file drag karta hai (Cloud API nahi lagaya).
- Supabase upload: `db-backups/<store_code>/backup.sql.gz` (overwrite), alag backup account se. Pending: user banana + `supabase/migrations/2026_12_08_db_backups_bucket.sql` run karna.
- Teeno `pg_dump` commands local `store_db` par chal gayin; app mein screen dekhna baqi. Commit nahi hua.

### 2026-12-08 — Branch reports: ek "Filter" button + Safi jaise cards
- Har report ke filters ab ek `Filter` button ke dialog mein (`common/filter/report_filter_dialog.dart`), saath chuni hui date range.
- Summary cards Safi `ReportSummaryCard` jaise (`dashboard_stat_card.dart`); navy theme; tang width ke overflow theek.
- `flutter analyze` mein error nahi; `flutter test` 436 pass / 58 fail (pehle bhi yahi). Commit nahi hua; real data par screens dekhna baqi; SQL migration run karni hai.

### 2026-12-08 — Accountant branch reports: Safi Shoes jaisa UI + nayi reports
- Navy sidebar; nayi reports: Daily/Hourly Sale, Top Products, Stock Alert, Staff Sale, Top Customers, Expense, Stock Return (`branch_reports/graph_reports/`).
- Purani reports mein Safi jaisa header, cards, date fields; Cash Counter, Category, P&L, Assigned Stock, Stock Logs ab table + side panel.
- Pending: `supabase/migrations/2026_12_08_branch_graph_reports.sql` Supabase SQL editor mein run karna; app mein screens dekhna; commit nahi hua.
