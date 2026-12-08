// Local Postgres (branch DB) ko pg_dump se file mein download karta hai.
import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:jan_ghani_final/core/config/store_config.dart';
import 'package:jan_ghani_final/core/service/db/pg_dump_locator.dart';
import 'package:url_launcher/url_launcher.dart';

enum ExportType {
  full('full', 'backup', ['-Fc']),
  schema('schema', 'sql', ['--schema-only']),
  // INSERT statements — pgAdmin Query Tool mein bhi chal jati hain.
  data('data', 'sql',
      ['--data-only', '--column-inserts', '--rows-per-insert=500']),
  // Supabase Storage ke liye: poori SQL, gzip (free plan ki file limit 50 MB).
  cloud('cloud', 'sql.gz', ['--no-owner', '--no-privileges', '-Z', '6']);

  const ExportType(this.suffix, this.extension, this.args);
  final String suffix;
  final String extension;
  final List<String> args;
}

String exportFileName(String storeCode, ExportType type, DateTime now) {
  final code  = storeCode.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  final stamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(now);
  return '${code}_${type.suffix}_$stamp.${type.extension}';
}

/// '0300-1234567' / '+92 300 1234567' → '923001234567'. Galat ho to null.
String? whatsappNumber(String input) {
  var n = input.replaceAll(RegExp(r'[\s\-()]'), '');
  if (n.startsWith('+')) {
    n = n.substring(1);
  } else if (n.startsWith('00')) {
    n = n.substring(2);
  } else if (n.startsWith('0')) {
    n = '92${n.substring(1)}';
  }
  return RegExp(r'^[1-9]\d{10,14}$').hasMatch(n) ? n : null;
}

class DatabaseExportService {
  /// File ka poora path return karta hai. Fail par adhoori file mita kar throw.
  static Future<String> export(ExportType type, String folder) async {
    final pgDump = await PgDumpLocator.find(
        configuredPath: StoreConfig.pgDumpPath);
    final path = '$folder${Platform.pathSeparator}'
        '${exportFileName(StoreConfig.storeCode, type, DateTime.now())}';

    try {
      final result = await Process.run(
        pgDump,
        [
          '-h', StoreConfig.dbHost,
          '-p', '${StoreConfig.dbPort}',
          '-U', StoreConfig.dbUser,
          '-d', StoreConfig.dbName,
          '--no-password',
          ...type.args,
          '-f', path,
        ],
        // Password env var se — command line mein nahi.
        environment: {'PGPASSWORD': StoreConfig.dbPassword},
        stderrEncoding: utf8,
      );
      if (result.exitCode != 0) {
        throw Exception(result.stderr.toString().trim());
      }
      return path;
    } catch (_) {
      final file = File(path);
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }

  /// File ko Explorer / Finder mein select karke dikhao (drag karne ke liye).
  static Future<void> showFile(String path) async {
    if (Platform.isWindows) {
      await Process.run('explorer', ['/select,', path]);
    } else if (Platform.isMacOS) {
      await Process.run('open', ['-R', path]);
    } else {
      await openFolder(File(path).parent.path);
    }
  }

  /// Number ki chat kholo — WhatsApp app, warna WhatsApp Web.
  /// File attach nahi ho sakti; user khud drag karta hai.
  static Future<bool> openWhatsApp(String number, String text) async {
    final query = 'phone=$number&text=${Uri.encodeComponent(text)}';
    for (final url in [
      'whatsapp://send?$query',
      'https://web.whatsapp.com/send?$query',
    ]) {
      try {
        if (await launchUrl(Uri.parse(url),
            mode: LaunchMode.externalApplication)) {
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  static Future<void> openFolder(String path) => Process.run(
      Platform.isWindows
          ? 'explorer'
          : Platform.isMacOS
              ? 'open'
              : 'xdg-open',
      [path]);
}
