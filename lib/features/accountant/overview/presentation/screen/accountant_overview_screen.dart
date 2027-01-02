import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../core/color/app_color.dart';
import '../provider/customer_value_provider.dart';
import '../provider/inventory_value_provider.dart';
import '../provider/monthly_sales_provider.dart';
import '../provider/new_customers_provider.dart';
import '../provider/overview_summary_provider.dart';
import '../provider/supplier_value_provider.dart';

bool _compact(BuildContext c) => MediaQuery.of(c).size.width < 600;

final BoxDecoration _cardDeco = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: const Color(0xFFEAECF0)),
  boxShadow: const [
    BoxShadow(color: Color(0x0D101828), blurRadius: 12, offset: Offset(0, 4)),
  ],
);

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
                color: const Color(0xFF534AB7),
                borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 8),
          Text(text,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColor.textDark)),
        ]),
      );
}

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
    final supplier = ref.watch(liveSupplierValueProvider);
    final trend = ref.watch(monthlyTrendProvider);
    final staticSupplier = ref.watch(staticSupplierValueProvider);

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
                    ref.invalidate(monthlyTrendProvider);
                    ref.invalidate(liveCustomerValueProvider);
                    ref.invalidate(newCustomersProvider);
                    ref.invalidate(liveSupplierValueProvider);
                    ref.invalidate(staticSupplierValueProvider);
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
            const _SectionTitle('Business Position'),
            _PositionCards(
              live: [live, warehouse, customer, supplier],
              staticSupplier: staticSupplier,
            ),
            const SizedBox(height: 24),
            const _SectionTitle('Monthly Targets'),
            _CardGrid(columns: 2, cards: _targetCards(monthly)),
            const SizedBox(height: 24),
            const _SectionTitle('Month-wise Performance (Jul → now)'),
            _CardGrid(columns: 2, cards: _trendCards(trend)),
            const SizedBox(height: 24),
            const _SectionTitle('New Customers'),
            _CardGrid(columns: 5, cards: _newCustomerCards(newCust)),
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
  final bool loading;
  const _StatCard({
    this.loading = false,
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
      decoration: _cardDeco,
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
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColor.textMuted)),
                const SizedBox(height: 4),
                if (loading) ...[
                  const SizedBox(height: 4),
                  _Shimmer(width: cp ? 110 : 140, height: cp ? 18 : 22),
                  const SizedBox(height: 8),
                  const _Shimmer(width: 150, height: 10),
                ] else
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(value,
                        style: TextStyle(
                            fontSize: cp ? 18 : 22,
                            fontWeight: FontWeight.w700,
                            color: color)),
                  ),
                if (!loading && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(children: [
                    if (icon == Icons.push_pin_outlined) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: bg, borderRadius: BorderRadius.circular(20)),
                        child: Text('BASELINE',
                            style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: color)),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColor.textMuted)),
                    ),
                  ]),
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
          value: '',
          loading: true,
          subtitle: 'Loading',
          icon: Icons.flag_outlined,
          color: Color(0xFF185FA5),
          bg: Color(0xFFE6F1FB)),
      _StatCard(
          title: 'Profit Target',
          value: '',
          loading: true,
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
      decoration: _cardDeco,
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
      final rows = <Widget>[];
      for (var i = 0; i < cards.length; i += cols) {
        final chunk = cards.skip(i).take(cols).toList();
        rows.add(IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < cols; j++) ...[
                if (j > 0) SizedBox(width: gap),
                Expanded(child: j < chunk.length ? chunk[j] : const SizedBox()),
              ],
            ],
          ),
        ));
        if (i + cols < cards.length) rows.add(SizedBox(height: gap));
      }
      return Column(children: rows);
    });
  }
}

List<Widget> _newCustomerCards(AsyncValue<NewCustomersSummary> a) {
  final from = DateFormat('d MMM yyyy').format(kNewCustomersFrom);
  return a.when(
    loading: () => const [
      _StatCard(
          title: 'New Customers',
          value: '',
          loading: true,
          subtitle: 'Loading',
          icon: Icons.person_add_alt_1_outlined,
          color: Color(0xFF185FA5),
          bg: Color(0xFFE6F1FB)),
    ],
    error: (e, _) => [
      _StatCard(
          title: 'New Customers',
          value: 'Error',
          subtitle: e.toString().length > 120
              ? e.toString().substring(0, 120)
              : e.toString(),
          icon: Icons.error_outline,
          color: Color(0xFFB42318),
          bg: Color(0xFFFEE4E2)),
    ],
    data: (d) => [
      _StatCard(
        title: 'New Customers',
        value: '${d.count}',
        subtitle: 'Opened since $from',
        icon: Icons.person_add_alt_1_outlined,
        color: const Color(0xFF185FA5),
        bg: const Color(0xFFE6F1FB),
      ),
      _StatCard(
        title: 'New Customers — Credit Taken',
        value: _rs(d.creditTaken),
        subtitle: 'Credit sales since $from',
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
        subtitle: 'Actual balance ${_rs(d.balance)}',
        icon: Icons.account_balance_wallet_outlined,
        color: const Color(0xFFB42318),
        bg: const Color(0xFFFEE4E2),
      ),
      _CountTargetCard(
          title: 'Customer Target',
          achieved: d.count,
          target: kNewCustomersTarget),
    ],
  );
}

/// Shimmer placeholder bar (koi extra package nahi).
class _Shimmer extends StatefulWidget {
  final double width, height;
  const _Shimmer({required this.width, required this.height});

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = _c.value * 2 - 0.5; // sweep left → right
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            gradient: LinearGradient(
              begin: Alignment(-1 + t * 2, 0),
              end: Alignment(1 + t * 2, 0),
              colors: const [
                Color(0xFFEAECF0),
                Color(0xFFF7F8FA),
                Color(0xFFEAECF0),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ───────────────── Business position: Static vs Live ─────────────────

const _posLabels = [
  'Branch Inventory',
  'Warehouse Inventory',
  'Customers (receivable)',
  'Suppliers (payable)',
];
const _posIcons = [
  Icons.storefront_outlined,
  Icons.warehouse_outlined,
  Icons.groups_outlined,
  Icons.local_shipping_outlined,
];

/// Net = branch + warehouse + customers − suppliers.
double _net(List<double> v) => v[0] + v[1] + v[2] - v[3];

class _PositionCards extends StatelessWidget {
  final List<AsyncValue<double>> live; // branch, warehouse, customer, supplier
  final AsyncValue<double> staticSupplier;
  const _PositionCards({required this.live, required this.staticSupplier});

  @override
  Widget build(BuildContext context) {
    final staticVals = <double?>[
      kStaticInventoryValue,
      kStaticWarehouseValue,
      kStaticCustomerValue,
      staticSupplier.valueOrNull,
    ];
    final staticNet = _net([for (final v in staticVals) v ?? 0]);

    final liveReady = live.every((a) => a.hasValue);
    final liveVals = [for (final a in live) a.valueOrNull ?? 0.0];
    final liveNet = _net(liveVals);

    final staticCard = _PositionCard(
      title: 'Static (31 Dec 2026)',
      badge: 'BASELINE',
      color: const Color(0xFF534AB7),
      bg: const Color(0xFFEEEDFE),
      rows: [
        for (var i = 0; i < 4; i++)
          _PosRow(
            label: _posLabels[i],
            icon: _posIcons[i],
            loading: staticVals[i] == null && staticSupplier.isLoading,
            error: staticVals[i] == null && staticSupplier.hasError,
            value: staticVals[i] == null ? '' : _rs(staticVals[i]!),
          ),
      ],
      netLabel: 'Net Position',
      loadingNet: staticSupplier.isLoading,
      net: _rs(staticNet),
    );

    final liveCard = _PositionCard(
      title: 'Live (abhi)',
      badge: 'LIVE',
      color: const Color(0xFF0F6E56),
      bg: const Color(0xFFE1F5EE),
      rows: [
        for (var i = 0; i < 4; i++)
          _PosRow(
            label: _posLabels[i],
            icon: _posIcons[i],
            loading: live[i].isLoading,
            error: live[i].hasError,
            value: live[i].hasValue ? _rs(liveVals[i]) : '',
            delta: live[i].hasValue && staticVals[i] != null
                ? liveVals[i] - staticVals[i]!
                : null,
            // Suppliers ka payable barhna bura hai.
            upIsGood: i != 3,
          ),
      ],
      netLabel: 'Net Position',
      loadingNet: !liveReady,
      net: _rs(liveNet),
      netDelta:
          (liveReady && staticSupplier.hasValue) ? liveNet - staticNet : null,
    );

    final chartReady = liveReady && staticSupplier.hasValue;
    return Column(children: [
      _CardGrid(columns: 2, cards: [staticCard, liveCard]),
      SizedBox(height: _compact(context) ? 12 : 16),
      _PositionChart(
        ready: chartReady,
        staticVals: [for (final v in staticVals) v ?? 0],
        liveVals: liveVals,
      ),
    ]);
  }
}

class _PosRow {
  final String label, value;
  final IconData icon;
  final bool loading, error, upIsGood;
  final double? delta;
  const _PosRow({
    required this.label,
    required this.icon,
    required this.value,
    this.loading = false,
    this.error = false,
    this.delta,
    this.upIsGood = true,
  });
}

class _PositionCard extends StatelessWidget {
  final String title, badge, netLabel, net;
  final Color color, bg;
  final List<_PosRow> rows;
  final bool loadingNet;
  final double? netDelta;
  const _PositionCard({
    required this.title,
    required this.badge,
    required this.color,
    required this.bg,
    required this.rows,
    required this.netLabel,
    required this.net,
    this.loadingNet = false,
    this.netDelta,
  });

  static const _good = Color(0xFF0F6E56);
  static const _bad = Color(0xFFB42318);

  Widget _delta(double d, bool upIsGood, {double size = 11}) {
    if (d.abs() < 0.01) {
      return Text('no change',
          style: TextStyle(fontSize: size, color: AppColor.textMuted));
    }
    final up = d > 0;
    final c = (up == upIsGood) ? _good : _bad;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(up ? Icons.arrow_upward : Icons.arrow_downward,
          size: size + 2, color: c),
      const SizedBox(width: 2),
      Text(_rs(d.abs()),
          style:
              TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: c)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final cp = _compact(context);
    return Container(
      padding: EdgeInsets.all(cp ? 14 : 18),
      decoration: _cardDeco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColor.textDark)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                  color: bg, borderRadius: BorderRadius.circular(20)),
              child: Text(badge,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: color)),
            ),
          ]),
          const SizedBox(height: 14),
          for (final r in rows) ...[
            Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                    color: bg, borderRadius: BorderRadius.circular(10)),
                child: Icon(r.icon, size: 18, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(r.label,
                    style: const TextStyle(
                        fontSize: 13, color: AppColor.textMuted)),
              ),
              if (r.loading)
                const _Shimmer(width: 110, height: 16)
              else
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(r.error ? 'Error' : r.value,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: r.error ? _bad : AppColor.textDark)),
                  if (r.delta != null) _delta(r.delta!, r.upIsGood),
                ]),
            ]),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: Color(0xFFEAECF0)),
            ),
          ],
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: bg, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(netLabel,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: color)),
                      const Text('Inventory + Customers − Suppliers',
                          style: TextStyle(
                              fontSize: 10.5, color: AppColor.textMuted)),
                    ]),
              ),
              if (loadingNet)
                const _Shimmer(width: 130, height: 22)
              else
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(net,
                      style: TextStyle(
                          fontSize: cp ? 17 : 20,
                          fontWeight: FontWeight.w800,
                          color: color)),
                  if (netDelta != null) _delta(netDelta!, true, size: 12),
                ]),
            ]),
          ),
        ],
      ),
    );
  }
}

// ───────────────── Month-wise charts: sale & profit vs target ─────────────────

List<Widget> _trendCards(AsyncValue<List<MonthTotals>> t) {
  return t.when(
    loading: () => const [
      _ChartShell(
          title: 'Sale vs Target',
          color: Color(0xFF185FA5),
          child: Center(child: _Shimmer(width: 260, height: 120))),
      _ChartShell(
          title: 'Profit vs Target',
          color: Color(0xFF0F6E56),
          child: Center(child: _Shimmer(width: 260, height: 120))),
    ],
    error: (e, _) => const [
      _ChartShell(
          title: 'Sale vs Target',
          color: Color(0xFFB42318),
          child: Center(child: Text('Could not load — tap refresh'))),
    ],
    data: (list) => [
      _TrendChart(
        title: 'Sale vs Target',
        months: list,
        values: [for (final m in list) m.netSale],
        target: kMonthlySaleTarget,
        color: const Color(0xFF185FA5),
      ),
      _TrendChart(
        title: 'Profit vs Target',
        months: list,
        values: [for (final m in list) m.profit],
        target: kMonthlyProfitTarget,
        color: const Color(0xFF0F6E56),
      ),
    ],
  );
}

class _ChartShell extends StatelessWidget {
  final String title;
  final Color color;
  final Widget child;
  final Widget? trailing;
  const _ChartShell(
      {required this.title,
      required this.color,
      required this.child,
      this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(_compact(context) ? 14 : 18),
      decoration: _cardDeco,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColor.textDark)),
            ),
            if (trailing != null) trailing!,
          ]),
          const SizedBox(height: 14),
          SizedBox(height: 240, child: child),
        ],
      ),
    );
  }
}

String _lakh(double v) {
  final l = v / 100000;
  return '${l.abs() >= 10 ? l.toStringAsFixed(0) : l.toStringAsFixed(1)}L';
}

class _TrendChart extends StatelessWidget {
  final String title;
  final List<MonthTotals> months;
  final List<double> values;
  final double target;
  final Color color;
  const _TrendChart({
    required this.title,
    required this.months,
    required this.values,
    required this.target,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    const hit = Color(0xFF12B76A);
    final maxV = values.fold<double>(target, (a, b) => b > a ? b : a);
    final minV = values.fold<double>(0, (a, b) => b < a ? b : a);
    final last = values.isEmpty ? 0.0 : values.last;
    final pct = target <= 0 ? 0.0 : last / target * 100;

    return _ChartShell(
      title: title,
      color: color,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20)),
        child: Text(
            'Target ${_lakh(target)}  ·  now ${pct.toStringAsFixed(0)}%',
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.w700, color: color)),
      ),
      child: BarChart(
        BarChartData(
          maxY: maxV * 1.18,
          minY: minV < 0 ? minV * 1.2 : 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: maxV * 1.18 / 5,
            getDrawingHorizontalLine: (_) =>
                const FlLine(color: Color(0xFFEAECF0), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                maxIncluded: false,
                interval: maxV * 1.18 / 5,
                getTitlesWidget: (v, meta) => Text(_lakh(v),
                    style: const TextStyle(
                        fontSize: 10, color: AppColor.textMuted)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= months.length) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(DateFormat('MMM').format(months[i].from),
                        style: const TextStyle(
                            fontSize: 11, color: AppColor.textMuted)),
                  );
                },
              ),
            ),
          ),
          extraLinesData: ExtraLinesData(horizontalLines: [
            HorizontalLine(
              y: target,
              color: const Color(0xFFF04438),
              strokeWidth: 1.5,
              dashArray: [6, 4],
              label: HorizontalLineLabel(
                show: true,
                alignment: Alignment.topLeft,
                labelResolver: (_) => 'Target ${_lakh(target)}',
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFF04438)),
              ),
            ),
          ]),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (g, gi, rod, ri) {
                final m = months[g.x];
                final p = target <= 0 ? 0 : rod.toY / target * 100;
                return BarTooltipItem(
                  '${DateFormat('MMM yyyy').format(m.from)}\n${_rs(rod.toY)}\n${p.toStringAsFixed(1)}% of target',
                  const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600),
                );
              },
            ),
          ),
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: values[i],
                  width: 22,
                  color: values[i] >= target ? hit : color,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(6)),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

/// Static vs Live: 4 cheezon ka grouped bar chart.
class _PositionChart extends StatelessWidget {
  final bool ready;
  final List<double> staticVals, liveVals;
  const _PositionChart(
      {required this.ready, required this.staticVals, required this.liveVals});

  static const _sColor = Color(0xFF534AB7);
  static const _lColor = Color(0xFF12B76A);
  static const _short = [
    'Branch\nInventory',
    'Warehouse\nInventory',
    'Customers\n(receivable)',
    'Suppliers\n(payable)'
  ];

  Widget _legend(String t, Color c) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
                color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(t,
            style: const TextStyle(fontSize: 12, color: AppColor.textMuted)),
      ]);

  @override
  Widget build(BuildContext context) {
    final maxV =
        [...staticVals, ...liveVals].fold<double>(0, (a, b) => b > a ? b : a);
    final top = (maxV <= 0 ? 1 : maxV) * 1.15;

    return _ChartShell(
      title: 'Static vs Live',
      color: _sColor,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        _legend('Static (31 Dec)', _sColor),
        const SizedBox(width: 14),
        _legend('Live', _lColor),
      ]),
      child: !ready
          ? const Center(child: _Shimmer(width: 320, height: 140))
          : BarChart(
              BarChartData(
                maxY: top,
                minY: 0,
                alignment: BarChartAlignment.spaceAround,
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: top / 5,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: Color(0xFFEAECF0), strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      maxIncluded: false,
                      interval: top / 5,
                      getTitlesWidget: (v, meta) => Text(_lakh(v),
                          style: const TextStyle(
                              fontSize: 10, color: AppColor.textMuted)),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (v, meta) {
                        final i = v.toInt();
                        if (i < 0 || i >= _short.length) {
                          return const SizedBox();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(_short[i],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 11, color: AppColor.textMuted)),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                      '${ri == 0 ? 'Static' : 'Live'}\n${_rs(rod.toY)}',
                      const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < 4; i++)
                    BarChartGroupData(x: i, barsSpace: 6, barRods: [
                      BarChartRodData(
                        toY: staticVals[i],
                        width: 26,
                        color: _sColor,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6)),
                      ),
                      BarChartRodData(
                        toY: liveVals[i],
                        width: 26,
                        color: _lColor,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6)),
                      ),
                    ]),
                ],
              ),
            ),
    );
  }
}

/// Target card (count): "11 / 36" + progress bar.
class _CountTargetCard extends StatelessWidget {
  final String title;
  final int achieved, target;
  const _CountTargetCard(
      {required this.title, required this.achieved, required this.target});

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFF185FA5), bg = Color(0xFFE6F1FB);
    final cp = _compact(context);
    final pct = target <= 0 ? 0.0 : achieved / target * 100;
    final done = pct >= 100;
    final bar = done ? const Color(0xFF0F6E56) : color;
    final left = (target - achieved).clamp(0, target);
    return Container(
      padding: EdgeInsets.all(cp ? 14 : 18),
      decoration: _cardDeco,
      child: Row(children: [
        Container(
          width: cp ? 38 : 44,
          height: cp ? 38 : 44,
          decoration:
              BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.flag_outlined, color: color),
        ),
        SizedBox(width: cp ? 10 : 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColor.textMuted)),
              const SizedBox(height: 4),
              Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('$achieved',
                        style: TextStyle(
                            fontSize: cp ? 18 : 22,
                            fontWeight: FontWeight.w700,
                            color: bar)),
                    Text(' / $target',
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColor.textMuted)),
                    const Spacer(),
                    Text('${pct.toStringAsFixed(0)}%',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: bar)),
                  ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: (pct / 100).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: bg,
                  valueColor: AlwaysStoppedAnimation(bar),
                ),
              ),
              const SizedBox(height: 6),
              Text(done ? 'Target reached' : '$left more to go',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColor.textMuted)),
            ],
          ),
        ),
      ]),
    );
  }
}
