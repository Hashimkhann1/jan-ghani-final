import 'package:flutter_test/flutter_test.dart';
import 'package:jan_ghani_final/features/branch/database_export/data/cloud_backup_service.dart';
import 'package:jan_ghani_final/features/branch/database_export/data/database_export_service.dart';

void main() {
  test('whatsappNumber ko international format mein badalta hai', () {
    expect(whatsappNumber('0300-1234567'), '923001234567');
    expect(whatsappNumber('+92 300 1234567'), '923001234567');
    expect(whatsappNumber('00923001234567'), '923001234567');
    expect(whatsappNumber('923001234567'), '923001234567');
    expect(whatsappNumber('0300'), isNull);
    expect(whatsappNumber('abc'), isNull);
  });

  test('export file ka naam', () {
    expect(
      exportFileName('STORE 01', ExportType.full, DateTime(2026, 12, 8, 9, 5)),
      'STORE_01_full_2026-12-08_09-05-00.backup',
    );
  });

  test('har branch ka apna folder aur har upload ki nayi file', () {
    final at = DateTime(2026, 12, 8, 14, 13, 5);
    expect(cloudBackupPath('STORE-01', at),
        'STORE-01/STORE-01_cloud_2026-12-08_14-13-05.sql.gz');
    expect(cloudBackupPath('a/../b', at), startsWith('a____b/a____b_cloud_'));
  });
}
