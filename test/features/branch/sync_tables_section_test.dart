import 'package:flutter_test/flutter_test.dart';
import 'package:jan_ghani_final/core/service/sync/sync_service.dart';
import 'package:jan_ghani_final/features/branch/backup/presentation/widget/sync_tables_section.dart';

void main() {
  test('explainSyncError maps common causes to a plain reason', () {
    expect(explainSyncError('SocketException: Failed host lookup'), contains('Internet'));
    expect(explainSyncError('PostgrestException(code: 42501, message: new row violates row-level security policy)'), contains('RLS'));
    expect(explainSyncError('PostgrestException(code: PGRST205, message: Could not find the table)'), contains('maujood nahi'));
    expect(explainSyncError('PostgrestException(code: 23503, foreign key)'), contains('Parent'));
    expect(explainSyncError('something odd'), 'something odd');
  });

  test('SyncStatus.copyWith keeps per-table errors unless replaced', () {
    final s = const SyncStatus(tableErrors: {'customer': 'boom'});
    expect(s.copyWith(isSyncing: true, lastError: null).tableErrors, {'customer': 'boom'});
    expect(s.copyWith(tableErrors: {}).tableErrors, isEmpty);
  });
}
