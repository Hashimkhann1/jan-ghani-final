import 'package:flutter/material.dart';

import '../../../../../core/color/branch_color.dart';
import '../../../../../core/service/sync/sync_service.dart';

/// Sidebar wali Backup screen ka "Supabase sync" card (sabse upar).
///
/// Sirf table ke NAAM dikhata hai. Jis table ki local se Supabase tak sync
/// fail hui ho, uske saath laal nishan + chhota wajah-text aata hai; kisi
/// bhi naam par dabane se dialog khulta hai jis mein poori wajah hoti hai.
/// Ye widget Supabase ka data padhta/badalta nahi — sirf SyncService ka
/// maujooda status (`SyncStatus`) dikhata hai.
class SyncTablesSection extends StatelessWidget {
  const SyncTablesSection({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<SyncStatus>(
      stream: SyncService().statusStream,
      initialData: SyncService().currentStatus,
      builder: (context, snap) {
        final status = snap.data ?? const SyncStatus();
        final tables = SyncConfig.tables;
        final failed =
            tables.where((t) => status.tableErrors.containsKey(t)).length;
        final connErr = status.tableErrors['connection'];

        final hasProblem = failed > 0 || connErr != null;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
                color: hasProblem ? Colors.red.shade300 : Colors.transparent,
                width: 1.4),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              // Error aaye to list khud khul jaye (key badalne se dobara build).
              key: ValueKey('sync-tables-$hasProblem'),
              initiallyExpanded: hasProblem,
              tilePadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              leading: Icon(
                hasProblem
                    ? Icons.warning_amber_rounded
                    : Icons.cloud_done_rounded,
                color: hasProblem ? Colors.red.shade600 : Colors.green.shade600,
              ),
              title: Text(
                'Supabase sync — ${tables.length} tables',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                connErr != null
                    ? 'Sync chal hi nahi saki — data Supabase tak nahi ja raha'
                    : failed > 0
                        ? '$failed table(s) ka data local se Supabase tak nahi ja raha'
                        : 'Koi sync error nahi',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color:
                      hasProblem ? Colors.red.shade700 : Colors.grey.shade600,
                ),
              ),
              children: [
                if (connErr != null)
                  _Banner(
                    text:
                        'Sync shuru hi nahi ho saki — ${explainSyncError(connErr)}',
                  ),
                if (connErr != null) const SizedBox(height: 8),
                for (final t in tables)
                  _TableNameRow(
                    table: t,
                    error: status.tableErrors[t],
                    onTap: () => _showTableDialog(context, t),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TableNameRow extends StatelessWidget {
  final String table;
  final String? error;
  final VoidCallback onTap;

  const _TableNameRow({
    required this.table,
    required this.error,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = error != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              hasError ? Icons.error_rounded : Icons.table_rows_rounded,
              size: 16,
              color: hasError ? Colors.red.shade600 : Colors.grey.shade500,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    table,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: hasError ? Colors.red.shade700 : Colors.black87,
                    ),
                  ),
                  if (hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        'Local se Supabase tak sync nahi hui: ${explainSyncError(error!)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11.5, color: Colors.red.shade400),
                      ),
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 18, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final String text;
  const _Banner({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.red.shade100),
        ),
        child: Text(text,
            style: TextStyle(fontSize: 12, color: Colors.red.shade700)),
      );
}

// ── Dialog ──────────────────────────────────────────────────────────────────
void _showTableDialog(BuildContext context, String table) {
  showDialog<void>(
    context: context,
    builder: (_) => StreamBuilder<SyncStatus>(
      stream: SyncService().statusStream,
      initialData: SyncService().currentStatus,
      builder: (ctx, snap) {
        final st = snap.data ?? const SyncStatus();
        final error = st.tableErrors[table] ?? st.tableErrors['connection'];
        final at = st.tableErrorAt[table] ?? st.tableErrorAt['connection'];
        final connErr = st.tableErrors['connection'];
        final ok = error == null && connErr == null;

        String statusText;
        if (connErr != null && error == null) {
          statusText = 'Sync chal hi nahi saki — ${explainSyncError(connErr)}';
        } else if (!ok) {
          statusText = 'Sync nahi hui';
        } else if (st.tableStatus[table] != null) {
          statusText = 'Sync theek hai (${st.tableStatus[table]!.replaceAll('✅ ', '')})';
        } else if (!st.hasInternet) {
          statusText = 'Abhi sync nahi hui — internet nahi';
        } else if (st.isSyncing) {
          statusText = 'Sync chal rahi hai...';
        } else {
          statusText = 'Abhi tak is app session mein sync nahi chali';
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Row(children: [
            Icon(ok ? Icons.table_rows_rounded : Icons.error_rounded,
                color: ok ? BranchColor.navy : Colors.red.shade600, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(table,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ]),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _kv('Status', statusText,
                      color: ok ? Colors.black87 : Colors.red.shade700),
                  if (st.lastSyncTime != null)
                    _kv('Aakhri poori sync', _fmt(st.lastSyncTime!)),
                  if (!ok) ...[
                    const SizedBox(height: 10),
                    _kv('Wajah', explainSyncError(error!)),
                    if (at != null) _kv('Error ka waqt', _fmt(at)),
                    const SizedBox(height: 10),
                    Text('Technical error',
                        style: TextStyle(
                            fontSize: 11.5, color: Colors.grey.shade600)),
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(error,
                          style: TextStyle(
                              fontSize: 12, color: Colors.red.shade800)),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Jab tak ye error rahega, is table ka naya local data '
                      'Supabase tak nahi ja raha.',
                      style: TextStyle(
                          fontSize: 12, color: Colors.red.shade700),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          actionsAlignment: MainAxisAlignment.end,
          actions: [
            // App theme buttons ko poori chaurai de deta hai — yahan chhota,
            // barabar size ka jorha chahiye.
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(110, 42),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                foregroundColor: Colors.black87,
                side: BorderSide(color: Colors.grey.shade400),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Band karein'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(150, 42),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                backgroundColor: BranchColor.navy,
                disabledBackgroundColor: Colors.grey.shade300,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: st.isSyncing ? null : () => SyncService().syncNow(),
              icon: st.isSyncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.sync_rounded, size: 18),
              label: Text(st.isSyncing ? 'Sync chal rahi hai...' : 'Dobara sync'),
            ),
          ],
        );
      },
    ),
  );
}

Widget _kv(String k, String v, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(k,
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600)),
          ),
          Expanded(
            child: Text(v,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color ?? Colors.black87)),
          ),
        ],
      ),
    );

String _fmt(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}-${two(d.month)}-${d.year}  ${two(d.hour)}:${two(d.minute)}';
}

/// Technical error ko Roman Urdu mein seedhi wajah mein badalta hai.
/// Pehchaan na ho to original error hi wajah rehta hai.
String explainSyncError(String error) {
  final e = error.toLowerCase();
  if (e.contains('socketexception') ||
      e.contains('failed host lookup') ||
      e.contains('clientexception') ||
      e.contains('connection closed') ||
      e.contains('network is unreachable')) {
    return 'Internet ya Supabase tak pahunch nahi ho rahi.';
  }
  if (e.contains('timeout') || e.contains('timed out')) {
    return 'Supabase ne waqt par jawab nahi diya (timeout).';
  }
  if (e.contains('connection refused') || e.contains('local branch')) {
    return 'Local database se connection/branch ka masla hai.';
  }
  if (e.contains('42501') || e.contains('row-level security') || e.contains('rls')) {
    return 'Supabase ki permission (RLS) is table mein likhne nahi de rahi.';
  }
  if (e.contains('pgrst205') ||
      e.contains('could not find the table') ||
      (e.contains('relation') && e.contains('does not exist'))) {
    return 'Ye table Supabase mein maujood nahi hai.';
  }
  if (e.contains('pgrst204') ||
      e.contains('could not find the') && e.contains('column') ||
      (e.contains('column') && e.contains('does not exist'))) {
    return 'Supabase table mein koi column missing hai (local aur Supabase ka structure alag).';
  }
  if (e.contains('23503') || e.contains('foreign key')) {
    return 'Parent record Supabase mein nahi hai (pehle parent table sync honi chahiye).';
  }
  if (e.contains('23505') || e.contains('duplicate key')) {
    return 'Supabase mein pehle se same key wali row maujood hai (duplicate).';
  }
  if (e.contains('23502') || e.contains('not-null') || e.contains('null value')) {
    return 'Kisi zaroori column ki value khali hai.';
  }
  if (e.contains('401') || e.contains('jwt') || e.contains('invalid api key')) {
    return 'Supabase API key/login ka masla hai.';
  }
  if (e.contains('row(s) sync nahi hui')) {
    return 'Kuch rows Supabase ne qubool nahi kiin (neeche technical error dekhein).';
  }
  return error.length > 120 ? '${error.substring(0, 120)}…' : error;
}
