import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../branch/customer_recovery_schedule/recovery_schedule_datasource.dart';
import '../accountant_dashboard/presentation/widget/dashboard_stat_card.dart';
import '../common/layout/report_layout.dart';
import '../common/action/report_refresh_button.dart';
import '../graph_reports/presentation/widget/report_widgets.dart';

/// Branch manager ne customers ko wasooli ke liye jo dates di hain — report.
class RecoveryScheduleReportScreen extends StatefulWidget {
  const RecoveryScheduleReportScreen({super.key, required this.branchId});
  final String branchId;

  @override
  State<RecoveryScheduleReportScreen> createState() => _State();
}

class _State extends State<RecoveryScheduleReportScreen> {
  static final _date = DateFormat('dd MMM yyyy');
  static final _amt = NumberFormat('#,##,###', 'en_IN');

  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  String? _error;
  String _filter = 'all'; // all | pending | overdue | done
  String _tab = 'customers'; // customers | schedules

  // Customers tab
  final _minCtrl = TextEditingController(text: '1000');
  final _maxCtrl = TextEditingController(text: '50000');
  List<Map<String, dynamic>> _customers = [];
  bool _custLoading = false;
  String? _custError;

  @override
  void initState() {
    super.initState();
    _load();
    _loadCustomers();
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    setState(() {
      _custLoading = true;
      _custError = null;
    });
    try {
      final res =
          await Supabase.instance.client.rpc('get_recovery_customers', params: {
        'p_store_id': widget.branchId,
        'p_min': double.tryParse(_minCtrl.text.trim()) ?? 0,
        'p_max': double.tryParse(_maxCtrl.text.trim()) ?? 1e15,
      });
      _customers = List<Map<String, dynamic>>.from(res as List);
    } catch (e) {
      _custError = '$e';
    }
    if (mounted) setState(() => _custLoading = false);
  }

  Future<void> _whatsapp(String phone) async {
    var p = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (p.startsWith('00')) p = p.substring(2);
    if (p.startsWith('0')) p = '92${p.substring(1)}';
    if (p.length < 10) return;
    await launchUrl(Uri.parse('https://wa.me/$p'),
        mode: LaunchMode.externalApplication);
  }

  Future<void> _schedule(Map<String, dynamic> c) async {
    DateTime? date;
    final note = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('Schedule — ${c['name']}'),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(date == null ? 'Last date' : _date.format(date!)),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.now().add(const Duration(days: 1)),
                    firstDate:
                        DateTime.now().subtract(const Duration(days: 30)),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (d != null) setD(() => date = d);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'Note', border: OutlineInputBorder()),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () {
                  if (date == null) return;
                  Navigator.pop(ctx, true);
                },
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved != true || date == null) return;
    try {
      await Supabase.instance.client.from('customer_recovery_schedule').insert({
        'store_id': widget.branchId,
        'customer_id': c['id'],
        'customer_name': c['name'],
        'phone': c['phone'],
        'balance_at_schedule': c['balance'],
        'scheduled_date': date!.toIso8601String().substring(0, 10),
        'note': note.text.trim(),
      });
      _load();
      _loadCustomers();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save nahi hua: $e')));
      }
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Supabase.instance.client
          .from('customer_recovery_schedule')
          .select()
          .eq('store_id', widget.branchId)
          .isFilter('deleted_at', null)
          .order('scheduled_date', ascending: false)
          .limit(2000);
      _all = List<Map<String, dynamic>>.from(res as List);
      final paid = await RecoveryScheduleDatasource.paidScheduleIds(
          Supabase.instance.client, _all);
      for (final m in _all) {
        if (paid.contains('${m['id']}')) m['status'] = 'done';
      }
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  DateTime _day(dynamic v) {
    final d = DateTime.tryParse('$v') ?? DateTime.now();
    return DateTime(d.year, d.month, d.day);
  }

  bool _overdue(Map<String, dynamic> m) {
    final t = DateTime.now();
    return m['status'] == 'pending' &&
        _day(m['scheduled_date']).isBefore(DateTime(t.year, t.month, t.day));
  }

  List<Map<String, dynamic>> get _rows => _all.where((m) {
        switch (_filter) {
          case 'pending':
            return m['status'] == 'pending' && !_overdue(m);
          case 'overdue':
            return _overdue(m);
          case 'done':
            return m['status'] == 'done';
          default:
            return true;
        }
      }).toList();

  String _money(num v) => 'Rs ${_amt.format(v.toInt())}';

  @override
  Widget build(BuildContext context) {
    final pending =
        _all.where((m) => m['status'] == 'pending' && !_overdue(m)).length;
    final overdue = _all.where(_overdue).length;
    final done = _all.where((m) => m['status'] == 'done').length;
    final rows = _rows;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ReportAppBar(
          title: 'Recovery Schedule',
          actions: [
            ReportRefreshButton(onPressed: () {
              _load();
              _loadCustomers();
            })
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'customers', label: Text('Customers')),
              ButtonSegment(value: 'schedules', label: Text('Schedules')),
            ],
            selected: {_tab},
            onSelectionChanged: (v) => setState(() => _tab = v.first),
          ),
        ),
        if (_tab == 'customers')
          ..._customersTab()
        else ...[
          ReportKpiBar([
            DashboardStatCard(
                title: 'Total', value: '${_all.length}', color: reportInk),
            DashboardStatCard(
                title: 'Pending', value: '$pending', color: reportInk),
            DashboardStatCard(
                title: 'Overdue', value: '$overdue', color: reportInk),
            DashboardStatCard(title: 'Done', value: '$done', color: reportInk),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(spacing: 8, children: [
              for (final f in const ['all', 'pending', 'overdue', 'done'])
                ChoiceChip(
                  label: Text(f[0].toUpperCase() + f.substring(1)),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                ),
            ]),
          ),
          Expanded(
            child: ReportPanelCard(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Text(_error!))
                      : rows.isEmpty
                          ? const Center(child: Text('Koi schedule nahi'))
                          : ReportDataTable<Map<String, dynamic>>(
                              items: rows,
                              columns: [
                                ReportColumn(
                                    'Customer',
                                    (m, _) => ReportTitleCell(
                                        '${m['customer_name']}',
                                        '${m['phone'] ?? ''}'),
                                    flex: 5),
                                ReportColumn(
                                    'Balance',
                                    (m, _) => ReportCell(
                                        _money(num.tryParse(
                                                '${m['balance_at_schedule']}') ??
                                            0),
                                        strong: true),
                                    right: true),
                                ReportColumn(
                                    'Last date',
                                    (m, _) => ReportCell(
                                        _date.format(_day(m['scheduled_date'])),
                                        color: _overdue(m)
                                            ? Colors.red.shade700
                                            : null),
                                    flex: 3),
                                ReportColumn(
                                    'Set on',
                                    (m, _) => ReportCell(
                                        _date.format(DateTime.tryParse(
                                                    '${m['created_at']}')
                                                ?.toLocal() ??
                                            DateTime.now()),
                                        muted: true),
                                    flex: 3),
                                ReportColumn('Note',
                                    (m, _) => ReportCell('${m['note'] ?? ''}'),
                                    flex: 6),
                                ReportColumn(
                                    'Status',
                                    (m, _) => ReportCell(
                                        _overdue(m)
                                            ? 'Overdue'
                                            : '${m['status']}',
                                        strong: true),
                                    mobileTag: true,
                                    flex: 2),
                              ],
                            ),
            ),
          ),
        ],
      ]),
    );
  }

  List<Widget> _customersTab() {
    final total = _customers.fold<double>(
        0, (a, c) => a + (num.tryParse('${c['balance']}') ?? 0));
    String d(dynamic v) {
      final t = DateTime.tryParse('$v');
      return t == null ? '—' : _date.format(t.toLocal());
    }

    String amt(dynamic v) => v == null ? '' : _money(num.tryParse('$v') ?? 0);

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 130,
                child: TextField(
                  controller: _minCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Credit from',
                      isDense: true,
                      border: OutlineInputBorder()),
                  onSubmitted: (_) => _loadCustomers(),
                ),
              ),
              SizedBox(
                width: 130,
                child: TextField(
                  controller: _maxCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Credit to',
                      isDense: true,
                      border: OutlineInputBorder()),
                  onSubmitted: (_) => _loadCustomers(),
                ),
              ),
              FilledButton.icon(
                onPressed: _loadCustomers,
                icon: const Icon(Icons.filter_alt_outlined, size: 18),
                label: const Text('Filter'),
              ),
              Text('${_customers.length} customers  •  ${_money(total)}'),
            ]),
      ),
      Expanded(
        child: ReportPanelCard(
          child: _custLoading
              ? const Center(child: CircularProgressIndicator())
              : _custError != null
                  ? Center(child: Text(_custError!))
                  : _customers.isEmpty
                      ? const Center(
                          child: Text('Is range mein koi customer nahi'))
                      : ReportDataTable<Map<String, dynamic>>(
                          minWidth: 1100,
                          items: _customers,
                          columns: [
                            ReportColumn(
                                'Customer',
                                (c, _) =>
                                    ReportCell('${c['name']}', strong: true),
                                flex: 4),
                            ReportColumn(
                                'Credit',
                                (c, _) => ReportCell(amt(c['balance']),
                                    strong: true, color: Colors.red.shade700),
                                right: true,
                                mobileMain: true,
                                flex: 3),
                            ReportColumn(
                                'Last payment',
                                (c, _) => ReportTitleCell(
                                    amt(c['last_pay_amount']),
                                    c['last_pay_date'] == null
                                        ? ''
                                        : d(c['last_pay_date'])),
                                flex: 3),
                            ReportColumn(
                                'Last sale',
                                (c, _) => ReportTitleCell(
                                    amt(c['last_sale_amount']),
                                    c['last_sale_date'] == null
                                        ? ''
                                        : d(c['last_sale_date'])),
                                flex: 3),
                            ReportColumn('Address',
                                (c, _) => ReportCell('${c['address'] ?? ''}'),
                                flex: 4),
                            ReportColumn('Phone', (c, _) {
                              final ph = '${c['phone'] ?? ''}';
                              if (ph.isEmpty) return const ReportCell('');
                              return InkWell(
                                onTap: () => _whatsapp(ph),
                                child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.chat,
                                          size: 14, color: Color(0xFF25D366)),
                                      const SizedBox(width: 4),
                                      Text(ph,
                                          style: const TextStyle(
                                              fontSize: 13,
                                              color: Colors.blue,
                                              decoration:
                                                  TextDecoration.underline)),
                                    ]),
                              );
                            }, flex: 3),
                            ReportColumn(
                                'Next date',
                                (c, _) => ReportCell(c['next_date'] == null
                                    ? ''
                                    : d(c['next_date'])),
                                flex: 3),
                            ReportColumn(
                                '',
                                (c, _) => TextButton(
                                    onPressed: () => _schedule(c),
                                    child: const Text('Schedule')),
                                flex: 3),
                          ],
                        ),
        ),
      ),
    ];
  }
}
