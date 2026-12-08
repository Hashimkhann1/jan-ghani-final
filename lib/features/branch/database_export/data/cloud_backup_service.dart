// Branch DB ki SQL file Supabase Storage ke private bucket mein rakhta hai.
// Login nahi chahiye: bucket "sirf upload" hai (SQL:
// supabase/migrations/2026_12_08_db_backups_bucket.sql). App ki key se koi
// file padh, download, badal ya mita nahi sakta — warna koi bhi poora
// database le jata. Is liye har upload ki nayi file banti hai.
import 'dart:io';

import 'package:jan_ghani_final/core/config/store_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database_export_service.dart';

const backupBucket = 'db-backups';

/// `<store_code>/<store_code>_cloud_<tareekh_waqt>.sql.gz`
String cloudBackupPath(String storeCode, DateTime now) {
  final folder = storeCode.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  return '$folder/${exportFileName(storeCode, ExportType.cloud, now)}';
}

class CloudBackupService {
  static Future<String> upload() async {
    final temp = await Directory.systemTemp.createTemp('jg_backup');
    try {
      final file =
          await DatabaseExportService.export(ExportType.cloud, temp.path);

      final path = cloudBackupPath(StoreConfig.storeCode, DateTime.now());
      await Supabase.instance.client.storage.from(backupBucket).uploadBinary(
            path,
            await File(file).readAsBytes(),
            fileOptions: const FileOptions(contentType: 'application/gzip'),
          );
      return path;
    } finally {
      await temp.delete(recursive: true);
    }
  }
}
