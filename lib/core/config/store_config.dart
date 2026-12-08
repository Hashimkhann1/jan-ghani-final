import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:jan_ghani_final/core/widget/responsive.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StoreConfig {
  static late Map<String, dynamic> _config;

  static Future<void> load() async {
    final String content = await rootBundle.loadString('assets/json/branch_config.json');
    _config = jsonDecode(content);
    if (isMobilePlatform) await _loadMobileDbTarget();
  }

  // ─── Mobile: branch PC ka IP ──────────────────────────────
  // Phone par Postgres nahi hota — wo same Wi-Fi par branch PC ke database
  // se connect karta hai. IP app ke andar se set hota hai aur yaad rehta hai.
  static const _kMobileHost = 'lan_stock_host';
  static const _kMobilePort = 'lan_stock_port';
  static const defaultMobileDbHost = '192.168.100.250';

  static String? _hostOverride;
  static int? _portOverride;

  static Future<void> _loadMobileDbTarget() async {
    final p = await SharedPreferences.getInstance();
    _hostOverride = p.getString(_kMobileHost) ?? defaultMobileDbHost;
    _portOverride = p.getInt(_kMobilePort);
  }

  static Future<void> saveMobileDbTarget(String host, int port) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kMobileHost, host.trim());
    await p.setInt(_kMobilePort, port);
    _hostOverride = host.trim();
    _portOverride = port;
  }

  static String get storeId      => _config['store_id'];
  static String get storeCode    => _config['store_code'];
  static String get storeName    => _config['store_name'];
  static String get storeAddress => _config['store_address'];
  static String get storePhone   => _config['store_phone'];

  static String get dbHost     =>
      _hostOverride ?? (_config['db_host'] as String?) ?? 'localhost';
  static int    get dbPort     => _portOverride ?? _config['db_port'] ?? 5432;
  static String get dbName     => _config['db_name'];
  static String get dbUser     => _config['db_user'];
  static String get dbPassword => _config['db_password'];
  // Optional — Backup screen ke liye pg_dump(.exe) ka poora path.
  static String? get pgDumpPath => _config['pg_dump_path'] as String?;

  // ─── Printer ──────────────────────────────────────────────
  // Windows mein installed printer ka naam (ya naam ka hissa, case-insensitive).
  // Dono PCs par printer SAME naam se install hona chahiye.
  // Config mein "printer_name" na ho to purana default 'blackcopper' chalta hai.
  static String get printerName =>
      (_config['printer_name'] as String?)?.trim().isNotEmpty == true
          ? (_config['printer_name'] as String).trim()
          : 'blackcopper';
  static bool get printerNameConfigured =>
      (_config['printer_name'] as String?)?.trim().isNotEmpty == true;

  // ─── Server ───────────────────────────────────────────────
  static int    get serverPort    => _config['server_port'] ?? 8080;
  static String get serverBaseUrl => 'http://localhost:$serverPort';
}