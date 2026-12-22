// customer_ledger_remote_datasource.dart
import 'package:postgres/postgres.dart';

import '../../../../../core/service/db/db_service.dart';
import '../model/customer_ledger_model.dart';

/// Server-side page ka result — sirf current page ke rows, plus poore
/// (filtered) dataset ka total count aur total paid.
class LedgerPage {
  final List<CustomerLedgerModel> rows;
  final int    total;
  final double totalPaid;

  const LedgerPage({
    required this.rows,
    required this.total,
    required this.totalPaid,
  });

  static const empty = LedgerPage(rows: [], total: 0, totalPaid: 0);
}

class CustomerLedgerRemoteDataSource {

  /// `from`/`to` diye jayein to sirf usi date range ka data DB se load
  /// hota hai (poori history nahi) — screen default current month
  /// bhejta hai taake load fast rahe.
  Future<List<CustomerLedgerModel>> getAll(
    String storeId, {
    DateTime? from,
    DateTime? to,
  }) async {
    final conn = await DataBaseService.getConnection();

    final result = await conn.execute(
      Sql.named('''
        SELECT
          cl.id, cl.store_id, cl.customer_id, cl.customer_name,
          cl.counter_id, cl.user_id, cl.previous_amount, cl.pay_amount,
          cl.new_amount, cl.notes, cl.payment_method, cl.created_at, cl.updated_at, cl.deleted_at,
          bu.full_name AS user_full_name
        FROM public.customer_ledger cl
        LEFT JOIN public.branch_users bu ON bu.id = cl.user_id
        WHERE cl.store_id  = @storeId
          AND cl.deleted_at IS NULL
          ${from != null ? 'AND cl.created_at::date >= @fromDate' : ''}
          ${to   != null ? 'AND cl.created_at::date <= @toDate'   : ''}
        ORDER BY cl.created_at DESC
      '''),
      parameters: {
        'storeId': storeId,
        if (from != null) 'fromDate': _dateOnly(from),
        if (to   != null) 'toDate':   _dateOnly(to),
      },
    );

    return result.map((r) => CustomerLedgerModel.fromMap(_toMap(r))).toList();
  }

  static String _dateOnly(DateTime d) => d.toIso8601String().substring(0, 10);

  /// ── SERVER-SIDE PAGINATION ──────────────────────────────────────────
  /// Sirf ek counter ka data, date-range + search filter DB par apply hote
  /// hain, aur sirf `limit` rows (`offset` se) DB se aati hain. `total` /
  /// `totalPaid` poore filtered dataset ke hain (stat cards + pagination
  /// bar ke liye).
  Future<LedgerPage> getPaged(
    String storeId, {
    required String counterId,
    DateTime? from,
    DateTime? to,
    String    search = '',
    required int limit,
    required int offset,
  }) async {
    final conn = await DataBaseService.getConnection();

    final q = search.trim();
    final hasSearch = q.isNotEmpty;

    final whereSql = '''
      WHERE cl.store_id   = @storeId
        AND cl.deleted_at IS NULL
        AND cl.counter_id = @counterId
        ${from != null ? 'AND cl.created_at::date >= @fromDate' : ''}
        ${to   != null ? 'AND cl.created_at::date <= @toDate'   : ''}
        ${hasSearch ? 'AND (cl.customer_name ILIKE @search OR cl.notes ILIKE @search)' : ''}
    ''';

    final params = <String, dynamic>{
      'storeId':   storeId,
      'counterId': counterId,
      if (from != null) 'fromDate': _dateOnly(from),
      if (to   != null) 'toDate':   _dateOnly(to),
      if (hasSearch)    'search':   '%$q%',
    };

    // 1) Count + sum (poore filtered dataset ke)
    final agg = await conn.execute(
      Sql.named('''
        SELECT COUNT(*) AS cnt,
               COALESCE(SUM(cl.pay_amount), 0) AS total_paid
        FROM public.customer_ledger cl
        $whereSql
      '''),
      parameters: params,
    );
    final aggRow    = agg.first.toColumnMap();
    final total     = int.tryParse('${aggRow['cnt']}') ?? 0;
    final totalPaid =
        double.tryParse('${aggRow['total_paid']}') ?? 0.0;

    // 2) Sirf current page ke rows
    final rows = await conn.execute(
      Sql.named('''
        SELECT
          cl.id, cl.store_id, cl.customer_id, cl.customer_name,
          cl.counter_id, cl.user_id, cl.previous_amount, cl.pay_amount,
          cl.new_amount, cl.notes, cl.payment_method, cl.created_at, cl.updated_at, cl.deleted_at,
          bu.full_name AS user_full_name
        FROM public.customer_ledger cl
        LEFT JOIN public.branch_users bu ON bu.id = cl.user_id
        $whereSql
        ORDER BY cl.created_at DESC
        LIMIT @limit OFFSET @offset
      '''),
      parameters: {
        ...params,
        'limit':  limit,
        'offset': offset,
      },
    );

    return LedgerPage(
      rows: rows.map((r) => CustomerLedgerModel.fromMap(_toMap(r))).toList(),
      total: total,
      totalPaid: totalPaid,
    );
  }

  // ── GET BY CUSTOMER ───────────────────────────────────────
  Future<List<CustomerLedgerModel>> getByCustomer(String customerId) async {
    final conn = await DataBaseService.getConnection();

    final result = await conn.execute(
      Sql.named('''
        SELECT
          cl.id, cl.store_id, cl.customer_id, cl.customer_name,
          cl.counter_id, cl.user_id, cl.previous_amount, cl.pay_amount,
          cl.new_amount, cl.notes, cl.payment_method, cl.created_at, cl.updated_at, cl.deleted_at,
          bu.full_name AS user_full_name
        FROM public.customer_ledger cl
        LEFT JOIN public.branch_users bu ON bu.id = cl.user_id
        WHERE cl.customer_id = @customerId
          AND cl.deleted_at  IS NULL
        ORDER BY cl.created_at DESC
      '''),
      parameters: {'customerId': customerId},
    );

    return result.map((r) => CustomerLedgerModel.fromMap(_toMap(r))).toList();
  }

  // ── ADD ───────────────────────────────────────────────────
  Future<CustomerLedgerModel> add(CustomerLedgerModel ledger) async {
    final conn = await DataBaseService.getConnection();

    final result = await conn.execute(
      Sql.named('''
      INSERT INTO public.customer_ledger (
        store_id, customer_id, customer_name,
        counter_id, user_id, pay_amount, notes, payment_method
      )
      VALUES (
        @storeId, @customerId, @customerName,
        @counterId, @userId, @payAmount, @notes, @paymentMethod
      )
      RETURNING id
    '''),
      parameters: {
        'storeId':      ledger.storeId,
        'customerId':   ledger.customerId,
        'customerName': ledger.customerName,
        'counterId':    ledger.counterId,
        'userId':       ledger.userId,
        'payAmount':    ledger.payAmount,
        'notes':        ledger.notes,
        'paymentMethod': ledger.paymentMethod,
      },
    );

    final newId = result.first.toColumnMap()['id'].toString();

    // user_full_name ke saath fresh record fetch karo
    final fresh = await conn.execute(
      Sql.named('''
        SELECT
          cl.id, cl.store_id, cl.customer_id, cl.customer_name,
          cl.counter_id, cl.user_id, cl.previous_amount, cl.pay_amount,
          cl.new_amount, cl.notes, cl.payment_method, cl.created_at, cl.updated_at, cl.deleted_at,
          bu.full_name AS user_full_name
        FROM public.customer_ledger cl
        LEFT JOIN public.branch_users bu ON bu.id = cl.user_id
        WHERE cl.id = @id
      '''),
      parameters: {'id': newId},
    );

    return CustomerLedgerModel.fromMap(_toMap(fresh.first));
  }

  /// Ledger entry edit. `newAmount` sirf purane signature ke liye hai aur
  /// IGNORE hota hai: balance ab delta se badalta hai (client ki absolute
  /// value se nahi), aur ledger ka new_amount DB ke previous_amount se banta hai.
  Future<CustomerLedgerModel> update({
    required String  id,
    required double  payAmount,
    required double  newAmount,
    String?          notes,
  }) async {
    final conn = await DataBaseService.getConnection();

    await conn.runTx((tx) async {
      // 1. Ledger row lock + purani values
      final ledgerResult = await tx.execute(
        Sql.named('''
        SELECT customer_id, previous_amount, new_amount, deleted_at
        FROM public.customer_ledger WHERE id = @id FOR UPDATE
      '''),
        parameters: {'id': id},
      );
      if (ledgerResult.isEmpty) throw StateError('Ledger entry nahi mili');
      final row = ledgerResult.first.toColumnMap();
      if (row['deleted_at'] != null) {
        throw StateError('Delete ki hui ledger entry edit nahi ho sakti');
      }
      final customerId = row['customer_id'].toString();

      // Trigger ne jin rows ko skip kiya ('Sale Invoice:%') unka balance par
      // koi asar nahi — sirf pay_amount / notes update karo.
      if (row['previous_amount'] == null || row['new_amount'] == null) {
        await tx.execute(
          Sql.named('''
          UPDATE public.customer_ledger
          SET pay_amount = @payAmount, notes = @notes, updated_at = NOW()
          WHERE id = @id
        '''),
          parameters: {'id': id, 'payAmount': payAmount, 'notes': notes},
        );
        return;
      }
      final previous   = double.parse(row['previous_amount'].toString());
      final oldNew     = double.parse(row['new_amount'].toString());

      // 2. Customer row lock + fresh balance
      final balResult = await tx.execute(
        Sql.named('SELECT balance FROM public.customer '
            'WHERE id = @customerId FOR UPDATE'),
        parameters: {'customerId': customerId},
      );
      final balance =
          double.parse(balResult.first.toColumnMap()['balance'].toString());

      final calc = computeLedgerEdit(
        previousAmount: previous,
        oldNewAmount:   oldNew,
        newPayAmount:   payAmount,
        currentBalance: balance,
      );

      // 3. Ledger update (new_amount DB ke previous_amount se)
      await tx.execute(
        Sql.named('''
        UPDATE public.customer_ledger
        SET pay_amount  = @payAmount,
            new_amount  = @newAmount,
            notes       = @notes,
            updated_at  = NOW()
        WHERE id = @id
      '''),
        parameters: {
          'id':        id,
          'payAmount': payAmount,
          'newAmount': calc.ledgerNewAmount,
          'notes':     notes,
        },
      );

      // 4. Customer balance: delta (absolute overwrite nahi)
      await tx.execute(
        Sql.named('''
        UPDATE public.customer
        SET balance    = @balance,
            updated_at = NOW()
        WHERE id = @customerId
      '''),
        parameters: {
          'customerId': customerId,
          'balance':    calc.customerBalance,
        },
      );
    });


    // Fresh record (joined)
    final result = await conn.execute(
      Sql.named('''
      SELECT
        cl.id, cl.store_id, cl.customer_id, cl.customer_name,
        cl.counter_id, cl.user_id, cl.previous_amount, cl.pay_amount,
        cl.new_amount, cl.notes, cl.payment_method, cl.created_at, cl.updated_at, cl.deleted_at,
        bu.full_name AS user_full_name
      FROM public.customer_ledger cl
      LEFT JOIN public.branch_users bu ON bu.id = cl.user_id
      WHERE cl.id = @id
    '''),
      parameters: {'id': id},
    );

    return CustomerLedgerModel.fromMap(_toMap(result.first));
  }

  // ── SOFT DELETE ───────────────────────────────────────────
  Future<void> delete(String id) async {
    final conn = await DataBaseService.getConnection();

    await conn.execute(
      Sql.named('''
        UPDATE public.customer_ledger
        SET deleted_at = NOW(), updated_at = NOW()
        WHERE id = @id
      '''),
      parameters: {'id': id},
    );
  }

  /// Ledger edit ka hisaab (pure function, test ho sakta hai).
  ///
  /// Purani entry ne balance `previous - oldNew` kam kiya tha; nayi entry
  /// `previous - max(previous - pay, 0)` kam karegi. Farq current (fresh)
  /// balance par lagta hai; balance kabhi negative nahi.
  static ({double ledgerNewAmount, double customerBalance}) computeLedgerEdit({
    required double previousAmount,
    required double oldNewAmount,
    required double newPayAmount,
    required double currentBalance,
  }) {
    final newNew = (previousAmount - newPayAmount) < 0
        ? 0.0
        : previousAmount - newPayAmount;
    final oldApplied = previousAmount - oldNewAmount;
    final newApplied = previousAmount - newNew;
    final bal = currentBalance + oldApplied - newApplied;
    return (ledgerNewAmount: newNew, customerBalance: bal < 0 ? 0.0 : bal);
  }

  // ── ROW → MAP ─────────────────────────────────────────────
  Map<String, dynamic> _toMap(ResultRow row) {
    final m = row.toColumnMap();
    return {
      'id':              m['id']?.toString()              ?? '',
      'store_id':        m['store_id']?.toString()        ?? '',
      'customer_id':     m['customer_id']?.toString()     ?? '',
      'customer_name':   m['customer_name']?.toString()   ?? '',
      'counter_id':      m['counter_id']?.toString(),
      'user_id':         m['user_id']?.toString(),
      'user_full_name':  m['user_full_name']?.toString(),   // ← new
      'previous_amount': m['previous_amount'],
      'pay_amount':      m['pay_amount'],
      'new_amount':      m['new_amount'],
      'notes':           m['notes']?.toString(),
      'payment_method':  m['payment_method']?.toString(),
      'created_at':      m['created_at']?.toString()     ?? DateTime.now().toIso8601String(),
      'updated_at':      m['updated_at']?.toString()     ?? DateTime.now().toIso8601String(),
      'deleted_at':      m['deleted_at']?.toString(),
    };
  }
}