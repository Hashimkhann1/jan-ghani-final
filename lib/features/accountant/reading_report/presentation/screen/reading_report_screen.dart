import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:postgres/postgres.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../../core/color/app_color.dart';
import '../../../../../core/service/db/db_service.dart';

/// Dropdown ke users (naye users yahan add karein).
const List<String> kReadingUsers = ['Khadim', 'Ukasha'];

class ReadingEntry {
  final String id, userName;
  final String readingType; // 'Opening' | 'Closing'
  final double reading, cashSale, sale;
  final DateTime createdAt;
  const ReadingEntry({
    required this.id,
    required this.userName,
    required this.reading,
    required this.cashSale,
    required this.sale,
    required this.readingType,
    required this.createdAt,
  });
}

double _n(dynamic v) => v == null ? 0 : (v as num).toDouble();

/// Sab entries, nayi pehle. (`reading_report` table:
/// supabase/migrations/2027_01_01_reading_report.sql)
/// Web (accountant) = Supabase; Branch app (desktop/mobile) = local Postgres.
final readingEntriesProvider =
    FutureProvider.autoDispose<List<ReadingEntry>>((ref) async {
  if (kIsWeb) {
    final rows = await Supabase.instance.client
        .from('reading_report')
        .select(
            'id, user_name, reading, cash_sale, sale, reading_type, created_at')
        .order('created_at', ascending: false)
        .limit(500) as List;
    return rows
        .map((r) => ReadingEntry(
              id: r['id'].toString(),
              userName: r['user_name'].toString(),
              reading: _n(r['reading']),
              cashSale: _n(r['cash_sale']),
              sale: _n(r['sale']),
              readingType: (r['reading_type'] ?? 'Closing').toString(),
              createdAt: DateTime.parse(r['created_at'].toString()).toLocal(),
            ))
        .toList();
  }
  final conn = await DataBaseService.getConnection();
  final res = await conn.execute(Sql.named('''
    SELECT id::text, user_name, reading::float8, cash_sale::float8,
           sale::float8, reading_type, created_at
    FROM public.reading_report
    ORDER BY created_at DESC
    LIMIT 500
  '''));
  return res.map((r) {
    final m = r.toColumnMap();
    return ReadingEntry(
      id: m['id'].toString(),
      userName: m['user_name'].toString(),
      reading: _n(m['reading']),
      cashSale: _n(m['cash_sale']),
      sale: _n(m['sale']),
      readingType: (m['reading_type'] ?? 'Closing').toString(),
      createdAt: (m['created_at'] as DateTime).toLocal(),
    );
  }).toList();
});

/// Inventory mein PMG (petrol) ki sale price — Sale auto-fill ke liye.
/// Web = Supabase, Branch app = local Postgres.
Future<double?> _fetchPmgPrice() async {
  if (kIsWeb) {
    final rows = await Supabase.instance.client
        .from('branch_stock_inventory')
        .select('sale_price')
        .ilike('product_name', 'pmg')
        .limit(1) as List;
    return rows.isEmpty ? null : _n(rows.first['sale_price']);
  }
  final conn = await DataBaseService.getConnection();
  final res = await conn.execute(
      Sql("SELECT sale_price::float8 FROM public.branch_stock_inventory "
          "WHERE product_name ILIKE 'pmg' ORDER BY updated_at DESC LIMIT 1"));
  return res.isEmpty ? null : _n(res.first.first);
}

String _num(double v) => NumberFormat('#,##0.##').format(v);

class ReadingReportScreen extends ConsumerStatefulWidget {
  const ReadingReportScreen({super.key, this.showAddForm = true});

  /// Branch can add entries; accountant only views the table.
  final bool showAddForm;

  @override
  ConsumerState<ReadingReportScreen> createState() =>
      _ReadingReportScreenState();
}

class _ReadingReportScreenState extends ConsumerState<ReadingReportScreen> {
  String? _user;
  String? _type; // Opening / Closing
  String? _filter; // list filter (null = sab)
  final _reading = TextEditingController();
  final _cash = TextEditingController();
  final _sale = TextEditingController();
  bool _saving = false;
  double? _pmgPrice; // inventory se PMG ki sale price

  String? _note; // calculation ka khulasa / masla

  @override
  void initState() {
    super.initState();
    _reading.addListener(_recalc);
    _fetchPmgPrice().then((p) {
      if (!mounted) return;
      _pmgPrice = p;
      _recalc();
    }).catchError((_) {});
  }

  /// Is user ki sab se latest Opening reading (entries nayi pehle hain).
  double? _latestOpening() {
    final all = ref.read(readingEntriesProvider).valueOrNull ?? const [];
    for (final e in all) {
      if (e.userName == _user && e.readingType == 'Opening') return e.reading;
    }
    return null;
  }

  String _fmt(double v) =>
      v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

  /// Opening: petrol sale & sale = 0.
  /// Closing: Petrol Sale = closing − user ki latest Opening;
  ///          Sale = Petrol Sale × PMG price. Dono automatic.
  void _recalc() {
    String? note;
    String cash = '', sale = '';
    if (_type == 'Opening') {
      cash = '0';
      sale = '0';
    } else if (_type == 'Closing' && _user != null) {
      final closing = double.tryParse(_reading.text.trim());
      final opening = _latestOpening();
      if (opening == null) {
        note =
            '$_user ki Opening reading nahi mili — pehle Opening add karein.';
      } else if (closing != null) {
        final litres = closing - opening;
        if (litres < 0) {
          note = 'Closing (${_fmt(closing)}) Opening (${_fmt(opening)}) se '
              'kam nahi ho sakti.';
        } else if (_pmgPrice == null) {
          note = 'PMG price inventory mein nahi mili.';
        } else {
          cash = _fmt(litres);
          sale = (litres * _pmgPrice!).toStringAsFixed(2);
          note = '${_fmt(closing)} − ${_fmt(opening)} = ${_fmt(litres)} '
              'petrol × Rs ${_fmt(_pmgPrice!)} (PMG)';
        }
      }
    }
    _cash.text = cash;
    _sale.text = sale;
    if (mounted) setState(() => _note = note);
  }

  @override
  void dispose() {
    _reading.dispose();
    _cash.dispose();
    _sale.dispose();
    super.dispose();
  }

  void _toast(String m, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(m),
      backgroundColor: error ? AppColor.error : null,
    ));
  }

  Future<void> _save() async {
    final reading = double.tryParse(_reading.text.trim());
    final cash = double.tryParse(_cash.text.trim());
    final sale = double.tryParse(_sale.text.trim());
    if (_user == null) return _toast('Select a user', error: true);
    if (reading == null) return _toast('Enter reading', error: true);
    if (_type == null) return _toast('Select opening or closing', error: true);
    if (cash == null || sale == null) {
      return _toast(_note ?? 'Petrol sale calculate nahi hui', error: true);
    }
    setState(() => _saving = true);
    try {
      if (kIsWeb) {
        await Supabase.instance.client.from('reading_report').insert({
          'user_name': _user,
          'reading': reading,
          'cash_sale': cash,
          'sale': sale,
          'reading_type': _type,
        });
      } else {
        final conn = await DataBaseService.getConnection();
        await conn.execute(
          Sql.named('INSERT INTO public.reading_report '
              '(user_name, reading, cash_sale, sale, reading_type) '
              'VALUES (@u, @r, @c, @s, @t)'),
          parameters: {
            'u': _user,
            'r': reading,
            'c': cash,
            's': sale,
            't': _type
          },
        );
      }
      _reading.clear();
      ref.invalidate(readingEntriesProvider);
      await ref.read(readingEntriesProvider.future);
      _recalc();
      _toast('Saved');
    } catch (e) {
      _toast('Could not save: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(readingEntriesProvider);
    final compact = MediaQuery.of(context).size.width < 600;

    return SafeArea(
      child: SingleChildScrollView(
        padding: compact
            ? const EdgeInsets.fromLTRB(12, 12, 12, 24)
            : const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Reading Report',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColor.textDark)),
                    Text('Petrol reading & sale',
                        style:
                            TextStyle(fontSize: 13, color: AppColor.textMuted)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh),
                onPressed: () => ref.invalidate(readingEntriesProvider),
              ),
            ]),
            const SizedBox(height: 16),
            if (widget.showAddForm) ...[
              _card(
                compact,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Add entry',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    LayoutBuilder(builder: (context, c) {
                      final fields = [
                        DropdownButtonFormField<String>(
                          value: _user,
                          decoration: const InputDecoration(
                              labelText: 'User', border: OutlineInputBorder()),
                          items: [
                            for (final u in kReadingUsers)
                              DropdownMenuItem(value: u, child: Text(u)),
                          ],
                          onChanged: (v) {
                            setState(() => _user = v);
                            _recalc();
                          },
                        ),
                        DropdownButtonFormField<String>(
                          value: _type,
                          decoration: const InputDecoration(
                              labelText: 'Opening / Closing',
                              border: OutlineInputBorder()),
                          items: const [
                            DropdownMenuItem(
                                value: 'Opening', child: Text('Opening')),
                            DropdownMenuItem(
                                value: 'Closing', child: Text('Closing')),
                          ],
                          onChanged: (v) {
                            setState(() => _type = v);
                            _recalc();
                          },
                        ),
                        _numField(_reading, 'Reading'),
                        _numField(_cash, 'Petrol Sale', readOnly: true),
                        _numField(_sale, 'Sale', readOnly: true),
                      ];
                      final cols =
                          c.maxWidth < 600 ? 1 : (c.maxWidth < 1000 ? 2 : 3);
                      final w = (c.maxWidth - 12 * (cols - 1)) / cols;
                      return Wrap(spacing: 12, runSpacing: 12, children: [
                        for (final f in fields) SizedBox(width: w, child: f),
                      ]);
                    }),
                    if (_note != null) ...[
                      const SizedBox(height: 10),
                      Text(_note!,
                          style: const TextStyle(
                              fontSize: 12, color: AppColor.textMuted)),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      width: compact ? double.infinity : null,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.add),
                        label: const Text('Add'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _filter == null,
                onSelected: (_) => setState(() => _filter = null),
              ),
              for (final u in kReadingUsers)
                ChoiceChip(
                  label: Text(u),
                  selected: _filter == u,
                  onSelected: (_) => setState(() => _filter = u),
                ),
            ]),
            const SizedBox(height: 12),
            entries.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => _card(
                compact,
                Text('Could not load: $e',
                    style: const TextStyle(color: AppColor.error)),
              ),
              data: (all) {
                final list = _filter == null
                    ? all
                    : all.where((e) => e.userName == _filter).toList();
                if (list.isEmpty) {
                  return _card(
                      compact,
                      const Text('No entries yet',
                          style: TextStyle(color: AppColor.textMuted)));
                }
                return _card(compact, _table(list));
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _table(List<ReadingEntry> list) {
    const head = TextStyle(fontSize: 13, fontWeight: FontWeight.w700);
    DataCell cell(String t, {bool bold = false, Color? color}) =>
        DataCell(Text(t,
            style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: color)));
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: c.maxWidth),
          child: DataTable(
            headingRowHeight: 44,
            dataRowMinHeight: 44,
            dataRowMaxHeight: 48,
            columnSpacing: 32,
            columns: const [
              DataColumn(label: Text('#', style: head)),
              DataColumn(label: Text('User', style: head)),
              DataColumn(label: Text('Date', style: head)),
              DataColumn(label: Text('Type', style: head)),
              DataColumn(label: Text('Reading', style: head), numeric: true),
              DataColumn(
                  label: Text('Petrol Sale', style: head), numeric: true),
              DataColumn(
                  label: Text('Petrol Price', style: head), numeric: true),
              DataColumn(label: Text('Sale (Rs)', style: head), numeric: true),
            ],
            rows: [
              for (var i = 0; i < list.length; i++)
                DataRow(cells: [
                  cell('${i + 1}'),
                  cell(list[i].userName, bold: true),
                  cell(DateFormat('d MMM yyyy, h:mm a')
                      .format(list[i].createdAt)),
                  cell(list[i].readingType),
                  cell(_num(list[i].reading)),
                  cell(_num(list[i].cashSale)),
                  // Price = Sale ÷ Petrol Sale (jo us waqt use hui).
                  cell(list[i].cashSale > 0
                      ? _num(list[i].sale / list[i].cashSale)
                      : '—'),
                  cell(_num(list[i].sale),
                      bold: true, color: const Color(0xFF0F6E56)),
                ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numField(TextEditingController c, String label,
      {bool readOnly = false}) {
    return TextField(
      controller: c,
      enabled: !readOnly,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      decoration:
          InputDecoration(labelText: label, border: const OutlineInputBorder()),
    );
  }

  Widget _card(bool compact, Widget child) => Container(
        width: double.infinity,
        padding: EdgeInsets.all(compact ? 14 : 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEEEEEE)),
        ),
        child: child,
      );
}
