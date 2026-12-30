import 'package:supabase_flutter/supabase_flutter.dart';

/// Ek customer ki row: balance + last payment + last sale + contact.
class RecoveryCustomerRow {
  final String id, name, phone;
  final String? address;
  final double balance;
  final double? lastPayAmount;
  final DateTime? lastPayDate;
  final double? lastSaleAmount;
  final DateTime? lastSaleDate;
  final DateTime? nextDate; // sab se qareebi pending schedule

  const RecoveryCustomerRow({
    required this.id,
    required this.name,
    required this.phone,
    this.address,
    required this.balance,
    this.lastPayAmount,
    this.lastPayDate,
    this.lastSaleAmount,
    this.lastSaleDate,
    this.nextDate,
  });
}

class RecoveryScheduleRow {
  final String id, customerId, customerName, phone, note, status;
  final double balanceAtSchedule;
  final DateTime scheduledDate, createdAt;

  const RecoveryScheduleRow({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.phone,
    required this.note,
    required this.status,
    required this.balanceAtSchedule,
    required this.scheduledDate,
    required this.createdAt,
  });
}

class RecoveryScheduleDatasource {
  final _sb = Supabase.instance.client;

  static double? _d(dynamic v) =>
      v == null ? null : double.tryParse(v.toString());
  static DateTime? _t(dynamic v) =>
      v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

  /// Schedule "done" tab maana jata hai jab customer ki koi payment
  /// (customer_ledger.pay_amount > 0) schedule set hone ki date se le kar
  /// last date (us din tak) ke andar aayi ho. Warna pending hi rehta hai.
  /// [rows] raw schedule maps hain; wapas un ki ids ka set jo paid hain.
  static Future<Set<String>> paidScheduleIds(
      SupabaseClient sb, List<Map<String, dynamic>> rows) async {
    final pend = rows.where((m) => m['status'] == 'pending').toList();
    if (pend.isEmpty) return {};
    DateTime day(dynamic v) {
      final d = DateTime.tryParse('$v')?.toLocal() ?? DateTime.now();
      return DateTime(d.year, d.month, d.day);
    }

    final ids = pend.map((m) => '${m['customer_id']}').toSet().toList();
    final from = pend
        .map((m) => day(m['created_at']))
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final pays = <Map<String, dynamic>>[];
    for (var i = 0; i < ids.length; i += 200) {
      final res = await sb
          .from('customer_ledger')
          .select('customer_id, created_at')
          .inFilter(
              'customer_id', ids.sublist(i, (i + 200).clamp(0, ids.length)))
          .gt('pay_amount', 0)
          .isFilter('deleted_at', null)
          .gte('created_at', from.toUtc().toIso8601String())
          .limit(10000);
      pays.addAll(List<Map<String, dynamic>>.from(res as List));
    }
    final byCust = <String, List<DateTime>>{};
    for (final p in pays) {
      final t = DateTime.tryParse('${p['created_at']}')?.toLocal();
      if (t != null) (byCust['${p['customer_id']}'] ??= []).add(t);
    }
    final out = <String>{};
    for (final m in pend) {
      final start = day(m['created_at']);
      final end = day(m['scheduled_date']).add(const Duration(days: 1));
      final list = byCust['${m['customer_id']}'] ?? const [];
      if (list.any((t) => !t.isBefore(start) && t.isBefore(end))) {
        out.add('${m['id']}');
      }
    }
    return out;
  }

  /// Jin customers ka balance [min]..[max] ke darmiyan hai (Supabase RPC).
  Future<List<RecoveryCustomerRow>> getCustomers(
    String storeId, {
    double? min,
    double? max,
  }) async {
    final res = await _sb.rpc('get_recovery_customers', params: {
      'p_store_id': storeId,
      'p_min': min ?? 0,
      'p_max': max ?? 1e15,
    });
    return (res as List).map((m) {
      return RecoveryCustomerRow(
        id: m['id'].toString(),
        name: m['name']?.toString() ?? '',
        phone: m['phone']?.toString() ?? '',
        address: m['address']?.toString(),
        balance: _d(m['balance']) ?? 0,
        lastPayAmount: _d(m['last_pay_amount']),
        lastPayDate: _t(m['last_pay_date']),
        lastSaleAmount: _d(m['last_sale_amount']),
        lastSaleDate: _t(m['last_sale_date']),
        nextDate: _t(m['next_date']),
      );
    }).toList();
  }

  Future<void> addSchedule({
    required String storeId,
    required RecoveryCustomerRow customer,
    required DateTime date,
    required String note,
    String? userId,
  }) async {
    await _sb.from('customer_recovery_schedule').insert({
      'store_id': storeId,
      'customer_id': customer.id,
      'customer_name': customer.name,
      'phone': customer.phone,
      'balance_at_schedule': customer.balance,
      'scheduled_date': date.toIso8601String().substring(0, 10),
      'note': note,
      if (userId != null) 'user_id': userId,
    });
  }

  Future<List<RecoveryScheduleRow>> getSchedules(String storeId,
      {String? customerId}) async {
    var q = _sb
        .from('customer_recovery_schedule')
        .select()
        .eq('store_id', storeId)
        .isFilter('deleted_at', null);
    if (customerId != null) q = q.eq('customer_id', customerId);
    final res = await q
        .order('scheduled_date', ascending: false)
        .order('created_at', ascending: false);
    final raw = List<Map<String, dynamic>>.from(res as List);
    final paid = await paidScheduleIds(_sb, raw);
    return raw.map((m) {
      return RecoveryScheduleRow(
        id: m['id'].toString(),
        customerId: m['customer_id'].toString(),
        customerName: m['customer_name']?.toString() ?? '',
        phone: m['phone']?.toString() ?? '',
        note: m['note']?.toString() ?? '',
        status: paid.contains('${m['id']}')
            ? 'done'
            : (m['status']?.toString() ?? 'pending'),
        balanceAtSchedule: _d(m['balance_at_schedule']) ?? 0,
        scheduledDate: _t(m['scheduled_date']) ?? DateTime.now(),
        createdAt: _t(m['created_at']) ?? DateTime.now(),
      );
    }).toList();
  }

  Future<void> setStatus(String id, String status) async {
    await _sb.from('customer_recovery_schedule').update({
      'status': status,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }
}
