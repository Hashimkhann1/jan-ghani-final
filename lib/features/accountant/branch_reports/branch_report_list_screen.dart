import 'package:jan_ghani_final/features/accountant/branch_reports/common/layout/report_layout.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/graph_reports/presentation/widget/report_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:jan_ghani_final/core/routes/accountant_paths.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/account_branch_stock_inventory_report/presentation/screen/accountant_branch_stock_inventory_report_screen.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_dashboard/presentation/screen/accountant_dashboard_screen.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/accountant_discount_wise_sale_report/presentation/screen/accountant_discount_wise_sale_report_screen.dart';
import 'package:jan_ghani_final/features/accountant/branch_reports/pareto_report/presentation/screen/pareto_report_screen.dart';
import 'package:jan_ghani_final/core/widget/app_icon.dart';
import '../../../../../../core/color/branch_color.dart';
import 'accountant_branch_transaction/presentation/screen/accountant_branch_transaction_report_screen.dart';
import 'accountant_category_wise_sale_report/presentaion/screen/category_sale_report_screen.dart';
import 'accountant_customer/presentation/screen/accountant_customer_report_screen.dart';
import 'accountant_profit_loss_report/presentation/screen/accountant_profit_loss_report_screen.dart';
import 'accountant_sale_summary_report/presentation/screen/sale_summary_screen.dart';
import 'common/special_products.dart';
import 'graph_reports/data/model/graph_report_model.dart';
import 'graph_reports/presentation/screen/graph_report_screen.dart';
import 'graph_reports/presentation/screen/simple_report_screen.dart';
import 'branch_cash_counter_report/presentation/screen/branch_cash_counter_screen.dart';
import 'branch_cash_difference/presentation/screen/branch_cash_difference_screen.dart';
import 'branch_stock_damage_report/presentation/screen/accountant_branch_stock_damage_report_screen.dart';
import 'branch_stock_inventory_logs/presentation/screen/branch_stock_inventory_logs_screen.dart';
import 'customer_logs/presentation/screen/customer_logs_screen.dart';
import 'recovery_schedule_report/recovery_schedule_report_screen.dart';
import 'customer_ledger/presentation/screen/customer_ledger_report_screen.dart';
import 'inventory_counting/presentation/screen/inventory_counting_report_screen.dart';
import 'product_profit_loss_report/presentation/screen/product_profit_loss_report_screen.dart';
import 'stock_movement_log/presentation/screen/stock_movement_screen.dart';
import 'assigned_stock_report/presentation/screen/assigned_stock_report_screen.dart';

/// Web/desktop par sidebar dikhane ke liye minimum width.
const double _kSidebarBreakpoint = 900;

/// Accountant web par go_router ke andar chalti hai (report URL mein:
/// /branches/:branchId/:report). Warehouse desktop app (linked stores) mein
/// bina router ke push hoti hai — wahan selection local state se.
class BranchReportListScreen extends StatefulWidget {
  const BranchReportListScreen(
      {super.key, required this.branchId, this.report});
  final String branchId;

  /// URL ka report slug (null = list / pehli report).
  final String? report;

  @override
  State<BranchReportListScreen> createState() => _BranchReportListScreenState();
}

class _BranchReportListScreenState extends State<BranchReportListScreen> {
  /// Desktop sidebar par abhi kaunsi report khuli hai.
  int _selected = 0;

  /// Sidebar compressed (sirf icons) ya expanded.
  bool _collapsed = false;

  bool get _hasRouter => GoRouter.maybeOf(context) != null;

  int _indexOf(String? slug) {
    final i = _reports.indexWhere((r) => r.slug == slug);
    return i < 0 ? 0 : i;
  }

  @override
  void initState() {
    super.initState();
    _selected = _indexOf(widget.report);
  }

  @override
  void didUpdateWidget(covariant BranchReportListScreen old) {
    super.didUpdateWidget(old);
    if (old.report != widget.report) _selected = _indexOf(widget.report);
  }

  void _select(int index) {
    if (_hasRouter) {
      context.go(AccPaths.branchReport(widget.branchId, _reports[index].slug));
    } else {
      setState(() => _selected = index);
    }
  }

  static const List<_ReportItem> _reports = [
    _ReportItem(
      slug: 'dashboard',
      iconAsset: 'sidebar_icons/dashboard',
      label: 'Dashboard',
      subtitle: 'Overview of branch activities',
    ),
    _ReportItem(
      slug: 'sale-summary',
      iconAsset: 'sidebar_icons/sale_invoice_report',
      label: 'Physical Sale Report',
      subtitle: 'Sale, return, net sale and customer collection',
      group: 'Sale Summary',
    ),
    _ReportItem(
      slug: 'sale-summary-digital',
      iconAsset: 'sidebar_icons/sale_invoice_report',
      label: 'Digital Sale Report',
      subtitle: 'Bank transfer, bill pay, SIM load, cash withdraw',
      group: 'Sale Summary',
    ),
    _ReportItem(
      slug: 'sale-summary-pmg',
      iconAsset: 'sidebar_icons/sale_invoice_report',
      label: 'PMG Sale Report',
      subtitle: 'Pull PMG category sales',
      group: 'Sale Summary',
    ),
    _ReportItem(
      slug: 'cash-counter',
      iconAsset: 'sidebar_icons/cash_counter',
      label: 'Cash Counter Report',
      subtitle: 'Cash transactions record',
    ),
    _ReportItem(
      slug: 'expenses',
      iconAsset: 'ic_net_amount',
      label: 'Expense Report',
      subtitle: 'Branch expenses by head',
    ),
    _ReportItem(
      slug: 'customers',
      iconAsset: 'sidebar_icons/customer',
      label: 'Customer Report',
      subtitle: 'Complete customers list',
    ),
    _ReportItem(
      slug: 'assigned-stock',
      iconAsset: 'sidebar_icons/branch_stock',
      label: 'Assigned Stock Report',
      subtitle: 'Stock assigned to this branch from warehouse',
    ),
    _ReportItem(
      slug: 'stock-return',
      iconAsset: 'sidebar_icons/branch_stock',
      label: 'Stock Return Report',
      subtitle: 'Stock returned to warehouse',
    ),
    _ReportItem(
      slug: 'inventory',
      iconAsset: 'sidebar_icons/branch_stock',
      label: 'Inventory Report',
      subtitle: 'Stock and items list',
    ),
    _ReportItem(
      slug: 'transactions',
      iconAsset: 'sidebar_icons/branch_transactions',
      label: 'Branch Transaction Report',
      subtitle: 'Details of all transactions',
    ),
    _ReportItem(
      slug: 'profit-loss',
      iconAsset: 'ic_sale_price_trend',
      label: 'Profit and Loss Report',
      subtitle: 'Sale profit and loss report',
    ),
    _ReportItem(
      slug: 'daily-sale',
      iconAsset: 'sidebar_icons/sale_invoice_report',
      label: 'Daily Sale Report',
      subtitle: 'Sale, returns and expense day by day',
    ),
    _ReportItem(
      slug: 'hourly-sale',
      iconAsset: 'ic_sale_price_trend',
      label: 'Hourly Sale Report',
      subtitle: 'Sale by hour of the day',
    ),
    _ReportItem(
      slug: 'top-products',
      iconAsset: 'ic_top_products',
      label: 'Top Selling Products',
      subtitle: 'Best selling products with profit and stock',
    ),
    _ReportItem(
      slug: 'category-sales',
      iconAsset: 'ic_top_products',
      label: 'Category Wise Sale Report',
      subtitle: 'Track sales by category',
    ),
    _ReportItem(
      slug: 'stock-alert',
      iconAsset: 'sidebar_icons/branch_stock',
      label: 'Stock Alert Report',
      subtitle: 'Low stock and dead stock',
    ),
    _ReportItem(
      slug: 'staff-sale',
      iconAsset: 'sidebar_icons/customer',
      label: 'Staff Wise Sale',
      subtitle: 'Sale by user',
    ),
    _ReportItem(
      slug: 'top-customers',
      iconAsset: 'ic_top_customers',
      label: 'Top Customers',
      subtitle: 'Customers with the highest purchases',
    ),
    _ReportItem(
      slug: 'discount-sales',
      iconAsset: 'ic_net_amount',
      label: 'Discount Wise Sale Report',
      subtitle: 'Details of Discount Wise items',
    ),
    _ReportItem(
      slug: 'product-profit-loss',
      iconAsset: 'ic_sale_price_trend',
      label: 'Product Profit & Loss Report',
      subtitle: 'Stock, sales, returns and profit per product',
    ),
    _ReportItem(
      slug: 'pareto',
      iconAsset: 'ic_top_customers',
      label: 'Pareto Principle Report',
      subtitle: 'Top 20% products, customers & balance',
    ),
    _ReportItem(
      slug: 'customer-ledger',
      iconAsset: 'sidebar_icons/customer_account',
      label: 'Customer Ledger',
      subtitle: 'Customer payments and balance entries',
    ),
    _ReportItem(
      slug: 'customer-logs',
      iconAsset: 'sidebar_icons/customer_account',
      label: 'Customer Logs',
      subtitle: 'Customer balance change history',
    ),
    _ReportItem(
      slug: 'recovery-schedule',
      iconAsset: 'sidebar_icons/customer_account',
      label: 'Recovery Schedule',
      subtitle: 'Customer recovery dates and notes set by manager',
    ),
    _ReportItem(
      slug: 'cash-difference',
      iconAsset: 'sidebar_icons/difference',
      label: 'Cash Difference Report',
      subtitle: 'Cash in/out transaction record',
    ),
    _ReportItem(
      slug: 'inventory-counting',
      iconAsset: 'ic_total_products',
      label: 'Branch Inventory Counting Report',
      subtitle: 'Complete Branch Inventory Counting Report',
    ),
    _ReportItem(
      slug: 'stock-damage',
      iconAsset: 'sidebar_icons/stock_damage',
      label: 'Inventory Stock Damage Report',
      subtitle: 'Show All damage Stock',
    ),
    _ReportItem(
      slug: 'stock-logs',
      iconAsset: 'sidebar_icons/branch_stock',
      label: 'Stock Inventory Logs',
      subtitle: 'Product stock and price change history',
    ),
    _ReportItem(
      slug: 'stock-movement',
      iconAsset: 'sidebar_icons/branch_stock',
      label: 'Stock Movement Log',
      subtitle: 'Every stock in/out event with reason',
    ),
  ];

  bool _isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= _kSidebarBreakpoint;

  /// Index -> uski report screen (mobile push aur desktop pane dono use karte hain).
  Widget _screenForIndex(int index, String branchId) {
    switch (_reports[index].slug) {
      case 'dashboard':
        return AccountantBranchDashboardScreen(branchId: branchId);
      case 'sale-summary':
        return SaleSummaryScreen(branchId: branchId);
      case 'sale-summary-digital':
        return SaleSummaryScreen(branchId: branchId, kind: SaleKind.digital);
      case 'sale-summary-pmg':
        return SaleSummaryScreen(branchId: branchId, kind: SaleKind.pmg);
      case 'cash-counter':
        return BranchCashCounterReportScreen(branchId: branchId);
      case 'expenses':
        return SimpleReportScreen(
            key: const ValueKey('expenses'),
            branchId: branchId,
            report: SimpleReport.expense);
      case 'customers':
        return AccountantCustomerReportScreen(branchId: branchId);
      case 'assigned-stock':
        return AssignedStockReportScreen(branchId: branchId);
      case 'stock-return':
        return SimpleReportScreen(
            key: const ValueKey('stock-return'),
            branchId: branchId,
            report: SimpleReport.stockReturn);
      case 'inventory':
        return AccountantBranchInventoryReportScreen(branchId: branchId);
      case 'transactions':
        return AccountantBranchTransactionScreen(branchId: branchId);
      case 'profit-loss':
        return PnlReportScreen(branchId: branchId);
      case 'daily-sale':
        return GraphReportScreen(
            key: const ValueKey('daily-sale'),
            branchId: branchId,
            report: BranchGraphReport.dailySale);
      case 'hourly-sale':
        return GraphReportScreen(
            key: const ValueKey('hourly-sale'),
            branchId: branchId,
            report: BranchGraphReport.hourlySale);
      case 'top-products':
        return GraphReportScreen(
            key: const ValueKey('top-products'),
            branchId: branchId,
            report: BranchGraphReport.topProducts);
      case 'category-sales':
        return CategorySaleReportScreen(branchId: branchId);
      case 'stock-alert':
        return GraphReportScreen(
            key: const ValueKey('stock-alert'),
            branchId: branchId,
            report: BranchGraphReport.stockAlert);
      case 'staff-sale':
        return GraphReportScreen(
            key: const ValueKey('staff-sale'),
            branchId: branchId,
            report: BranchGraphReport.staffSale);
      case 'top-customers':
        return GraphReportScreen(
            key: const ValueKey('top-customers'),
            branchId: branchId,
            report: BranchGraphReport.topCustomers);
      case 'discount-sales':
        return DiscountWiseSaleReportScreen(branchId: branchId);
      case 'product-profit-loss':
        return ProductProfitLossReportScreen(branchId: branchId);
      case 'pareto':
        return ParetoReportScreen(branchId: branchId);
      case 'customer-ledger':
        return CustomerLedgerReportScreen(branchId: branchId);
      case 'customer-logs':
        return CustomerLogsScreen(branchId: branchId);
      case 'recovery-schedule':
        return RecoveryScheduleReportScreen(branchId: branchId);
      case 'cash-difference':
        return BranchCashDifferenceScreen(branchId: branchId);
      case 'inventory-counting':
        return InventoryCountingReportScreen(storeId: branchId);
      case 'stock-damage':
        return AccountantBranchStockDamageReportScreen(branchId: branchId);
      case 'stock-logs':
        return BranchStockInventoryLogsScreen(branchId: branchId);
      case 'stock-movement':
        return StockMovementScreen(branchId: branchId);
      default:
        return const SizedBox.shrink();
    }
  }

  void _openMobile(int index) {
    if (_hasRouter) {
      context
          .push(AccPaths.branchReport(widget.branchId, _reports[index].slug));
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _screenForIndex(index, widget.branchId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktop = _isDesktop(context);

    // Mobile + URL mein report → seedha wahi report (list ke upar push hui).
    if (!desktop && widget.report != null) {
      return _screenForIndex(_indexOf(widget.report), widget.branchId);
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: desktop
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ReportSidebar(
                  reports: _reports,
                  selected: _selected,
                  onSelect: _select,
                  collapsed: _collapsed,
                  onToggle: () => setState(() => _collapsed = !_collapsed),
                ),
                const VerticalDivider(width: 1, color: Color(0xFFE5E7EB)),
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, constraints) {
                      final mq = MediaQuery.of(ctx);
                      // Report screen ko pane ki width "screen width" ki tarah
                      // dikhao taake wo apna (desktop/mobile) layout theek chune.
                      return MediaQuery(
                        data: mq.copyWith(
                          size: Size(constraints.maxWidth, mq.size.height),
                        ),
                        child: Theme(
                          data: BranchColor.theme(Theme.of(ctx)),
                          child: KeyedSubtree(
                            key: ValueKey<int>(_selected),
                            child: _screenForIndex(_selected, widget.branchId),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            )
          : _MobileLayout(
              reports: _reports,
              onTap: _openMobile,
            ),
    );
  }
}

// ── Desktop Sidebar ───────────────────────────────────────────────────────────
/// Navy sidebar: upar Dashboard, neeche "Reports" ke andar saari reports.
class _ReportSidebar extends StatefulWidget {
  final List<_ReportItem> reports;
  final int selected;
  final ValueChanged<int> onSelect;
  final bool collapsed;
  final VoidCallback onToggle;

  const _ReportSidebar({
    required this.reports,
    required this.selected,
    required this.onSelect,
    required this.collapsed,
    required this.onToggle,
  });

  @override
  State<_ReportSidebar> createState() => _ReportSidebarState();
}

class _ReportSidebarState extends State<_ReportSidebar> {
  bool _open = true;

  Widget _item(int i) => _SidebarItem(
        item: widget.reports[i],
        selected: i == widget.selected,
        collapsed: widget.collapsed,
        onTap: () => widget.onSelect(i),
      );

  @override
  Widget build(BuildContext context) {
    final collapsed = widget.collapsed;
    final toggle = IconButton(
      tooltip: collapsed ? 'Expand' : 'Collapse',
      onPressed: widget.onToggle,
      icon: Icon(
        collapsed ? Icons.menu_rounded : Icons.menu_open_rounded,
        color: Colors.white,
        size: 20,
      ),
    );

    return Container(
      width: collapsed ? 76 : 280,
      color: BranchColor.navy,
      child: ClipRect(
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
                child: Row(
                  mainAxisAlignment: collapsed
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.spaceBetween,
                  children: [
                    if (!collapsed)
                      const Expanded(
                        child: Text(
                          'Branch Reports',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    toggle,
                  ],
                ),
              ),
              const Divider(height: 1, color: BranchColor.slate),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    // Pehla item Dashboard hai.
                    _item(0),
                    if (!collapsed)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: ListTile(
                          dense: true,
                          onTap: () => setState(() => _open = !_open),
                          leading: const Icon(Icons.format_list_bulleted,
                              size: 20, color: Colors.white),
                          title: const Text('Reports',
                              style: TextStyle(
                                  fontSize: 14, color: Colors.white)),
                          trailing: Icon(
                            _open
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    if (_open || collapsed)
                      for (var i = 1; i < widget.reports.length; i++) _item(i),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final _ReportItem item;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.item,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final icon = AppIcon(item.iconAsset, color: Colors.white, size: 20);
    final tile = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected ? BranchColor.slate : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          hoverColor: BranchColor.slate.withValues(alpha: 0.5),
          child: SizedBox(
            height: 46,
            child: collapsed
                ? Center(child: icon)
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        icon,
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 14, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
    return collapsed ? Tooltip(message: item.label, child: tile) : tile;
  }
}

// ── Mobile Layout ─────────────────────────────────────────────────────────────
class _MobileLayout extends StatelessWidget {
  final List<_ReportItem> reports;
  final ValueChanged<int> onTap;

  const _MobileLayout({
    required this.reports,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: reportBackground,
      appBar: const ReportAppBar(title: 'Branch Reports'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: _rows(),
      ),
    );
  }

  /// Flat list; same group ke reports ek expandable card ke andar.
  List<Widget> _rows() {
    final out = <Widget>[];
    final done = <String>{};
    void gap() {
      if (out.isNotEmpty) out.add(const SizedBox(height: 10));
    }

    for (var i = 0; i < reports.length; i++) {
      final g = reports[i].group;
      if (g == null) {
        gap();
        out.add(_ReportListCard(item: reports[i], onTap: () => onTap(i)));
      } else if (done.add(g)) {
        gap();
        out.add(_MobileGroup(
          title: g,
          reports: reports,
          members: [
            for (var j = 0; j < reports.length; j++)
              if (reports[j].group == g) j,
          ],
          onTap: onTap,
        ));
      }
    }
    return out;
  }
}

/// Mobile par expandable group card (Sale Summary → Physical / Digital / PMG).
class _MobileGroup extends StatefulWidget {
  final String title;
  final List<_ReportItem> reports;
  final List<int> members;
  final ValueChanged<int> onTap;

  const _MobileGroup({
    required this.title,
    required this.reports,
    required this.members,
    required this.onTap,
  });

  @override
  State<_MobileGroup> createState() => _MobileGroupState();
}

class _MobileGroupState extends State<_MobileGroup> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final first = widget.reports[widget.members.first];
    return Column(
      children: [
        _MobileTile(
          iconAsset: first.iconAsset,
          title: widget.title,
          subtitle: '${widget.members.length} reports',
          trailing: _open
              ? Icons.keyboard_arrow_up_rounded
              : Icons.keyboard_arrow_down_rounded,
          onTap: () => setState(() => _open = !_open),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 10),
            child: Column(children: [
              for (var k = 0; k < widget.members.length; k++) ...[
                if (k > 0) const SizedBox(height: 10),
                _ReportListCard(
                  item: widget.reports[widget.members[k]],
                  onTap: () => widget.onTap(widget.members[k]),
                ),
              ],
            ]),
          ),
      ],
    );
  }
}

// ── Report List Card (Mobile) ─────────────────────────────────────────────────
class _ReportListCard extends StatelessWidget {
  final _ReportItem item;
  final VoidCallback onTap;

  const _ReportListCard({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => _MobileTile(
        iconAsset: item.iconAsset,
        title: item.label,
        subtitle: item.subtitle,
        trailing: Icons.chevron_right_rounded,
        onTap: onTap,
      );
}

/// Sidebar jaisa navy dabba, safed icon; saath naam aur detail.
class _MobileTile extends StatelessWidget {
  final String iconAsset;
  final String title;
  final String subtitle;
  final IconData trailing;
  final VoidCallback onTap;

  const _MobileTile({
    required this.iconAsset,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(reportRadius),
          side: const BorderSide(color: reportBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: BranchColor.navy,
                  borderRadius: BorderRadius.circular(reportRadius),
                ),
                child: AppIcon(iconAsset, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: reportInk)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: const TextStyle(
                            fontSize: 12, color: reportMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(trailing, size: 20, color: reportMuted),
            ]),
          ),
        ),
      );
}

// ── Data Class ────────────────────────────────────────────────────────────────
class _ReportItem {
  /// URL slug: /branches/:branchId/<slug>
  final String slug;
  final String iconAsset;
  final String label;
  final String subtitle;

  /// Sidebar mein expandable group ka naam (null = alag item).
  final String? group;

  const _ReportItem({
    this.group,
    required this.slug,
    required this.iconAsset,
    required this.label,
    required this.subtitle,
  });
}
