import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/color/branch_color.dart';
import '../../../core/widget/app_toast.dart';
import '../authentication/presentation/provider/auth_provider.dart';
import 'recovery_schedule_datasource.dart';

final _fmtDate = DateFormat('dd MMM yyyy');
final _fmtMoney = NumberFormat('#,##0');

/// Pakistani number → wa.me format (03xx → 923xx).
String _waNumber(String phone) {
  var p = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (p.startsWith('00')) p = p.substring(2);
  if (p.startsWith('0')) p = '92${p.substring(1)}';
  return p;
}

Future<void> _openWhatsApp(String phone) async {
  final n = _waNumber(phone);
  if (n.length < 10) {
    AppToast.error('Phone number valid nahi hai');
    return;
  }
  final ok = await launchUrl(Uri.parse('https://wa.me/$n'),
      mode: LaunchMode.externalApplication);
  if (!ok) AppToast.error('WhatsApp nahi khul saka');
}

class CustomerRecoveryScheduleScreen extends ConsumerStatefulWidget {
  const CustomerRecoveryScheduleScreen({super.key});

  @override
  ConsumerState<CustomerRecoveryScheduleScreen> createState() => _State();
}

class _State extends ConsumerState<CustomerRecoveryScheduleScreen> {
  final _ds = RecoveryScheduleDatasource();
  final _minCtrl = TextEditingController(text: '1000');
  final _maxCtrl = TextEditingController(text: '50000');
  List<RecoveryCustomerRow> _rows = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await _ds.getCustomers(
        ref.read(authProvider).storeId,
        min: double.tryParse(_minCtrl.text.trim()),
        max: double.tryParse(_maxCtrl.text.trim()),
      );
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      AppToast.error('Load nahi hua: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _schedule(RecoveryCustomerRow c) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ScheduleDialog(customer: c, ds: _ds),
    );
    if (saved == true) _load();
  }

  void _openHistory() => showDialog(
        context: context,
        builder: (_) => _HistoryDialog(ds: _ds),
      );

  @override
  Widget build(BuildContext context) {
    final total = _rows.fold<double>(0, (s, r) => s + r.balance);
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('Customer Recovery Schedule',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const Spacer(),
            SizedBox(
              width: 130,
              child: TextField(
                controller: _minCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Credit from', isDense: true,
                    border: OutlineInputBorder()),
                onSubmitted: (_) => _load(),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 130,
              child: TextField(
                controller: _maxCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Credit to', isDense: true,
                    border: OutlineInputBorder()),
                onSubmitted: (_) => _load(),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: BranchColor.navy),
              onPressed: _load,
              icon: const Icon(Icons.filter_alt_outlined, size: 18),
              label: const Text('Filter'),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: _openHistory,
              icon: const Icon(Icons.event_note_outlined, size: 18),
              label: const Text('Check Schedules'),
            ),
          ]),
          const SizedBox(height: 8),
          Text('${_rows.length} customers  •  Total Rs ${_fmtMoney.format(total)}',
              style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _rows.isEmpty
                    ? const Center(child: Text('Is range mein koi customer nahi'))
                    : Card(
                        child: SingleChildScrollView(
                          child: SizedBox(
                            width: double.infinity,
                            child: DataTable(
                              headingRowColor:
                                  WidgetStatePropertyAll(BranchColor.navy),
                              headingTextStyle: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600),
                              columns: const [
                                DataColumn(label: Text('Customer')),
                                DataColumn(label: Text('Credit'), numeric: true),
                                DataColumn(label: Text('Last Payment')),
                                DataColumn(label: Text('Last Sale')),
                                DataColumn(label: Text('Address')),
                                DataColumn(label: Text('Phone')),
                                DataColumn(label: Text('Next Date')),
                                DataColumn(label: Text('')),
                              ],
                              rows: _rows.map(_row).toList(),
                            ),
                          ),
                        ),
                      ),
          ),
        ]),
      ),
    );
  }

  DataRow _row(RecoveryCustomerRow c) {
    String pay = c.lastPayDate == null
        ? '—'
        : 'Rs ${_fmtMoney.format(c.lastPayAmount ?? 0)}\n${_fmtDate.format(c.lastPayDate!)}';
    String sale = c.lastSaleDate == null
        ? '—'
        : 'Rs ${_fmtMoney.format(c.lastSaleAmount ?? 0)}\n${_fmtDate.format(c.lastSaleDate!)}';
    return DataRow(cells: [
      DataCell(Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600))),
      DataCell(Text('Rs ${_fmtMoney.format(c.balance)}',
          style: const TextStyle(
              color: Colors.red, fontWeight: FontWeight.w700))),
      DataCell(Text(pay)),
      DataCell(Text(sale)),
      DataCell(SizedBox(
          width: 180, child: Text(c.address ?? '—', maxLines: 2,
              overflow: TextOverflow.ellipsis))),
      DataCell(
        c.phone.isEmpty
            ? const Text('—')
            : InkWell(
                onTap: () => _openWhatsApp(c.phone),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.chat, size: 16, color: Color(0xFF25D366)),
                  const SizedBox(width: 4),
                  Text(c.phone,
                      style: const TextStyle(
                          color: Colors.blue,
                          decoration: TextDecoration.underline)),
                ]),
              ),
      ),
      DataCell(Text(c.nextDate == null ? '—' : _fmtDate.format(c.nextDate!))),
      DataCell(TextButton.icon(
        onPressed: () => _schedule(c),
        icon: const Icon(Icons.event_available_outlined, size: 18),
        label: const Text('Schedule'),
      )),
    ]);
  }
}

class _ScheduleDialog extends ConsumerStatefulWidget {
  final RecoveryCustomerRow customer;
  final RecoveryScheduleDatasource ds;
  const _ScheduleDialog({required this.customer, required this.ds});

  @override
  ConsumerState<_ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends ConsumerState<_ScheduleDialog> {
  DateTime? _date;
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_date == null) {
      AppToast.error('Last date select karein');
      return;
    }
    setState(() => _saving = true);
    try {
      final auth = ref.read(authProvider);
      await widget.ds.addSchedule(
        storeId: auth.storeId,
        customer: widget.customer,
        date: _date!,
        note: _note.text.trim(),
        userId: auth.user?.id,
      );
      AppToast.success('Schedule save ho gaya');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      AppToast.error('Save nahi hua: $e');
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Schedule — ${widget.customer.name}'),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          OutlinedButton.icon(
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: DateTime.now().add(const Duration(days: 1)),
                firstDate: DateTime.now().subtract(const Duration(days: 30)),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (d != null) setState(() => _date = d);
            },
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(_date == null ? 'Last date' : _fmtDate.format(_date!)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLines: 3,
            decoration: const InputDecoration(
                labelText: 'Note', border: OutlineInputBorder()),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: _saving ? null : _save, child: const Text('Save')),
      ],
    );
  }
}

class _HistoryDialog extends ConsumerStatefulWidget {
  final RecoveryScheduleDatasource ds;
  const _HistoryDialog({required this.ds});

  @override
  ConsumerState<_HistoryDialog> createState() => _HistoryDialogState();
}

class _HistoryDialogState extends ConsumerState<_HistoryDialog> {
  late Future<List<RecoveryScheduleRow>> _f;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _f = widget.ds.getSchedules(ref.read(authProvider).storeId);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Customer Schedules'),
      content: SizedBox(
        width: 760,
        height: 460,
        child: FutureBuilder<List<RecoveryScheduleRow>>(
          future: _f,
          builder: (_, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            final list = snap.data!;
            if (list.isEmpty) {
              return const Center(child: Text('Abhi koi schedule nahi'));
            }
            return ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final s = list[i];
                final overdue = s.status == 'pending' &&
                    s.scheduledDate.isBefore(DateTime.now()
                        .subtract(const Duration(days: 1)));
                return ListTile(
                  title: Text('${s.customerName}  •  Rs ${_fmtMoney.format(s.balanceAtSchedule)}'),
                  subtitle: Text(
                      'Last date: ${_fmtDate.format(s.scheduledDate)}   (set ${_fmtDate.format(s.createdAt)})\n${s.note}'),
                  isThreeLine: s.note.isNotEmpty,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Chip(
                      label: Text(overdue ? 'overdue' : s.status),
                      backgroundColor: s.status == 'done'
                          ? Colors.green.shade100
                          : overdue
                              ? Colors.red.shade100
                              : Colors.amber.shade100,
                    ),
                    if (s.phone.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.chat, color: Color(0xFF25D366)),
                        onPressed: () => _openWhatsApp(s.phone),
                      ),
                    if (s.status == 'pending')
                      IconButton(
                        tooltip: 'Mark done',
                        icon: const Icon(Icons.check_circle_outline),
                        onPressed: () async {
                          await widget.ds.setStatus(s.id, 'done');
                          setState(_reload);
                        },
                      ),
                  ]),
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close')),
      ],
    );
  }
}
