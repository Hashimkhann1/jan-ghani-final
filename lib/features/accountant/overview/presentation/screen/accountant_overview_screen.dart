import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../core/color/app_color.dart';
import '../provider/customer_value_provider.dart';
import '../provider/inventory_value_provider.dart';
import '../provider/monthly_sales_provider.dart';
import '../provider/new_customers_provider.dart';
import '../provider/overview_summary_provider.dart';

bool _compact(BuildContext c) => MediaQuery.of(c).size.width < 600;

String _rs(double v) => 'Rs ${NumberFormat('#,##0.00').format(v)}';

/// Overview — inventory value: static baseline vs live, aur difference.
class AccountantOverviewScreen extends ConsumerWidget {
  const AccountantOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveInventoryValueProvider);
    final warehouse = ref.watch(liveWarehouseValueProvider);
    final monthly = ref.watch(monthlyOverviewProvider);
    final customer = ref.watch(liveCustomerValueProvider);
    final newCust = ref.watch(newCustomersProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: _compact(context)
            ? const EdgeInsets.fromLTRB(12, 12, 12, 24)
            : const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Overview',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AppColor.textDark)),
                      Text('Jaga Branch (BR-001)',
                          style: TextStyle(
                              fontSize: 13, color: AppColor.textMuted)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: () {
                    ref.invalidate(overviewSummaryProvider);
                    ref.invalidate(liveInventoryValueProvider);
                    ref.invalidate(liveWarehouseValueProvider);
                    ref.invalidate(monthlyOverviewProvider);
                    ref.invalidate(liveCustomerValueProvider);
                    ref.invalidate(newCustomersProvider);
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            _CardGrid(columns: 4, cards: [
              _StatCard(
                title: 'Static Branch Inventory',
                value: _rs(kStaticInventoryValue),
                subtitle: 'Baseline as of $kStaticInventoryDate (Jaga branch)',
                icon: Icons.push_pin_outlined,
                color: const Color(0xFF534AB7),
                bg: const Color(0xFFEEEDFE),
              ),
              _liveCard(
                live,
                title: 'Current Branch Inventory',
                subtitle: 'Live: Jaga branch',
              ),
              _StatCard(
                title: 'Static Warehouse Inventory',
                value: _rs(kStaticWarehouseValue),
                subtitle: 'Baseline as of $kStaticInventoryDate',
                icon: Icons.push_pin_outlined,
                color: const Color(0xFF6D28D9),
                bg: const Color(0xFFEDE9FE),
              ),
              _liveCard(
                warehouse,
                title: 'Current Warehouse Inventory',
                subtitle: 'Live: all warehouses',
              ),
            ]),
            const SizedBox(height: 16),
            _CardGrid(columns: 2, cards: _targetCards(monthly)),
            const SizedBox(height: 16),
            _CardGrid(columns: 3, cards: _customerCards(customer)),
            const SizedBox(height: 16),
            _CardGrid(columns: 4, cards: _newCustomerCards(newCust)),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title, value, subtitle;
  final IconData icon;
  final Color color, bg;
  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    final cp = _compact(context);
    return Container(
      padding: EdgeInsets.all(cp ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Row(
        children: [
          Container(
            width: cp ? 38 : 44,
            height: cp ? 38 : 44,
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color),
          ),
          SizedBox(width: cp ? 10 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 12, color: AppColor.textMuted)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value,
                      style: TextStyle(
                          fontSize: cp ? 18 : 22,
                          fontWeight: FontWeight.w700,
                          color: color)),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 11, color: AppColor.textMuted)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _mon(DateTime d) => DateFormat('MMM yyyy').format(d);
String _day(DateTime d) => DateFormat('d MMM').format(d);

List<Widget> _targetCards(AsyncValue<MonthlyOverview> m) {
  return m.when(
    loading: () => const [
      _StatCard(
          title: 'Sale Target',
          value: '…',
          subtitle: 'Loading',
          icon: Icons.flag_outlined,
          color: Color(0xFF185FA5),
          bg: Color(0xFFE6F1FB)),
      _StatCard(
          title: 'Profit Target',
          value: '…',
          subtitle: 'Loading',
          icon: Icons.flag_outlined,
          color: Color(0xFF0F6E56),
          bg: Color(0xFFE1F5EE)),
    ],
    error: (e, _) => const [],
    data: (d) => [
      _TargetCard(
        title: 'Monthly Sale Target',
        target: kMonthlySaleTarget,
        color: const Color(0xFF185FA5),
        bg: const Color(0xFFE6F1FB),
        rows: [
          (
            label: 'Last Month (${_mon(d.last.from)})',
            achieved: d.last.netSale
          ),
          (
            label:
                'This Month (${_day(d.current.from)} – ${_day(d.current.to)})',
            achieved: d.current.netSale
          ),
        ],
      ),
      _TargetCard(
        title: 'Monthly Profit Target',
        target: kMonthlyProfitTarget,
        color: const Color(0xFF0F6E56),
        bg: const Color(0xFFE1F5EE),
        rows: [
          (label: 'Last Month (${_mon(d.last.from)})', achieved: d.last.profit),
          (
            label:
                'This Month (${_day(d.current.from)} – ${_day(d.current.to)})',
            achieved: d.current.profit
          ),
        ],
      ),
    ],
  );
}

/// Target card: upar target, neeche har period ka achieved + % + progress bar.
class _TargetCard extends StatelessWidget {
  final String title;
  final double target;
  final Color color, bg;
  final List<({String label, double achieved})> rows;
  const _TargetCard({
    required this.title,
    required this.target,
    required this.color,
    required this.bg,
    required this.rows,
  });

  @override
  Widget build(BuildContext context) {
    final cp = _compact(context);
    return Container(
      padding: EdgeInsets.all(cp ? 14 : 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: bg, borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.flag_outlined, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 12, color: AppColor.textMuted)),
                  const SizedBox(height: 4),
                  Text('Target: ${_rs(target)}',
                      style: TextStyle(
                          fontSize: cp ? 17 : 20,
                          fontWeight: FontWeight.w700,
                          color: color)),
                ],
              ),
            ),
          ]),
          for (final r in rows) ...[
            const SizedBox(height: 16),
            _progressRow(r.label, r.achieved),
          ],
        ],
      ),
    );
  }

  Widget _progressRow(String label, double achieved) {
    final pct = target <= 0 ? 0.0 : achieved / target * 100;
    final done = pct >= 100;
    final barColor = done ? const Color(0xFF0F6E56) : color;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: Text(label,
                style:
                    const TextStyle(fontSize: 12, color: AppColor.textMuted)),
          ),
          Text('${pct.toStringAsFixed(1)}%',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: barColor)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: (pct / 100).clamp(0.0, 1.0),
            minHeight: 10,
            backgroundColor: bg,
            valueColor: AlwaysStoppedAnimation(barColor),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          done
              ? 'Achieved ${_rs(achieved)} — target reached'
              : 'Achieved ${_rs(achieved)} · remaining ${_rs(target - achieved)}',
          style: const TextStyle(fontSize: 11, color: AppColor.textMuted),
        ),
      ],
    );
  }
}

/// Wide screen par [columns] cards ek row mein, chhoti screen par 2 / 1 column.
class _CardGrid extends StatelessWidget {
  final int columns;
  final List<Widget> cards;
  const _CardGrid({required this.columns, required this.cards});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 900
          ? columns
          : c.maxWidth >= 560
              ? 2
              : 1;
      final gap = _compact(context) ? 12.0 : 16.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final x in cards) SizedBox(width: w, child: x)],
      );
    });
  }
}

/// Live inventory card (loading / error / value).
Widget _liveCard(AsyncValue<double> v,
    {required String title, required String subtitle}) {
  return v.when(
    loading: () => _StatCard(
      title: title,
      value: '…',
      subtitle: 'Loading live value',
      icon: Icons.inventory_2_outlined,
      color: const Color(0xFF0F6E56),
      bg: const Color(0xFFE1F5EE),
    ),
    error: (e, _) => _StatCard(
      title: title,
      value: 'Error',
      subtitle: 'Could not load — tap refresh',
      icon: Icons.error_outline,
      color: const Color(0xFFB42318),
      bg: const Color(0xFFFEE4E2),
    ),
    data: (x) => _StatCard(
      title: title,
      value: _rs(x),
      subtitle: subtitle,
      icon: Icons.inventory_2_outlined,
      color: const Color(0xFF0F6E56),
      bg: const Color(0xFFE1F5EE),
    ),
  );
}

List<Widget> _customerCards(AsyncValue<double> live) {
  const base = _StatCard(
    title: 'Static Customer Value',
    value: 'Rs 3,202,826.98',
    subtitle: 'Baseline as of $kStaticCustomerDate (tracking from 1 Jan 2027)',
    icon: Icons.push_pin_outlined,
    color: Color(0xFF534AB7),
    bg: Color(0xFFEEEDFE),
  );
  const grey = (Color(0xFF667085), Color(0xFFF2F4F7));
  return live.when(
    loading: () => const [
      base,
      _StatCard(
          title: 'Current Customer Value',
          value: '…',
          subtitle: 'Loading',
          icon: Icons.groups_outlined,
          color: Color(0xFF854F0B),
          bg: Color(0xFFFAEEDA)),
      _StatCard(
          title: 'Customer Difference',
          value: '…',
          subtitle: 'Current − Static',
          icon: Icons.compare_arrows,
          color: Color(0xFF667085),
          bg: Color(0xFFF2F4F7)),
    ],
    error: (e, _) => const [
      base,
      _StatCard(
          title: 'Current Customer Value',
          value: 'Error',
          subtitle: 'Could not load — tap refresh',
          icon: Icons.error_outline,
          color: Color(0xFFB42318),
          bg: Color(0xFFFEE4E2)),
      _StatCard(
          title: 'Customer Difference',
          value: '—',
          subtitle: 'Current − Static',
          icon: Icons.compare_arrows,
          color: Color(0xFF667085),
          bg: Color(0xFFF2F4F7)),
    ],
    data: (v) {
      final diff = v - kStaticCustomerValue;
      final zero = diff.abs() < 0.01;
      final up = diff > 0;
      return [
        base,
        _StatCard(
          title: 'Current Customer Value',
          value: _rs(v),
          subtitle: 'Live: Jaga branch customers',
          icon: Icons.groups_outlined,
          color: const Color(0xFF854F0B),
          bg: const Color(0xFFFAEEDA),
        ),
        _StatCard(
          title: 'Customer Difference',
          value: '${zero ? '' : up ? '+' : '−'}${_rs(diff.abs())}',
          subtitle: zero
              ? 'No change'
              : up
                  ? 'Gone UP since baseline'
                  : 'Gone DOWN since baseline',
          icon: zero
              ? Icons.remove
              : up
                  ? Icons.trending_up
                  : Icons.trending_down,
          color: zero
              ? grey.$1
              : up
                  ? const Color(0xFF0F6E56)
                  : const Color(0xFFB42318),
          bg: zero
              ? grey.$2
              : up
                  ? const Color(0xFFE1F5EE)
                  : const Color(0xFFFEE4E2),
        ),
      ];
    },
  );
}

List<Widget> _newCustomerCards(AsyncValue<NewCustomersSummary> a) {
  final from = DateFormat('d MMM yyyy').format(kNewCustomersFrom);
  return a.when(
    loading: () => const [
      _StatCard(
          title: 'New Customers',
          value: '…',
          subtitle: 'Loading',
          icon: Icons.person_add_alt_1_outlined,
          color: Color(0xFF185FA5),
          bg: Color(0xFFE6F1FB)),
    ],
    error: (e, _) => const [
      _StatCard(
          title: 'New Customers',
          value: 'Error',
          subtitle: 'Could not load — tap refresh',
          icon: Icons.error_outline,
          color: Color(0xFFB42318),
          bg: Color(0xFFFEE4E2)),
    ],
    data: (d) => [
      _StatCard(
        title: 'New Customers',
        value: '${d.count}',
        subtitle: 'Accounts opened since $from',
        icon: Icons.person_add_alt_1_outlined,
        color: const Color(0xFF185FA5),
        bg: const Color(0xFFE6F1FB),
      ),
      _StatCard(
        title: 'New Customers — Credit Taken',
        value: _rs(d.creditTaken),
        subtitle: 'Credit sales (udhaar) since $from',
        icon: Icons.credit_score_outlined,
        color: const Color(0xFF854F0B),
        bg: const Color(0xFFFAEEDA),
      ),
      _StatCard(
        title: 'New Customers — Recovered',
        value: _rs(d.recovered),
        subtitle: 'Payments received back',
        icon: Icons.payments_outlined,
        color: const Color(0xFF0F6E56),
        bg: const Color(0xFFE1F5EE),
      ),
      _StatCard(
        title: 'New Customers — Remaining',
        value: _rs(d.remaining),
        subtitle: 'Credit − recovered (actual balance ${_rs(d.balance)})',
        icon: Icons.account_balance_wallet_outlined,
        color: const Color(0xFFB42318),
        bg: const Color(0xFFFEE4E2),
      ),
    ],
  );
}
