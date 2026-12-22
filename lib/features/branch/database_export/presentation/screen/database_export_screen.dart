import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';
import 'package:jan_ghani_final/core/config/store_config.dart';
import 'package:jan_ghani_final/core/widget/app_toast.dart';
import 'package:jan_ghani_final/core/widget/branch_ui.dart';
import 'package:jan_ghani_final/features/branch/authentication/presentation/provider/auth_provider.dart';
import 'package:jan_ghani_final/features/branch/permissions/presentation/provider/permissions_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../backup/presentation/widget/sync_tables_section.dart';
import '../../data/cloud_backup_service.dart';
import '../../data/database_export_service.dart';

const _kNumberKey = 'backup_whatsapp_number';

class DatabaseExportScreen extends ConsumerStatefulWidget {
  const DatabaseExportScreen({super.key});

  @override
  ConsumerState<DatabaseExportScreen> createState() => _State();
}

class _State extends ConsumerState<DatabaseExportScreen> {
  ExportType? _running;
  String? _lastFile;
  String? _folder;
  String? _number;
  bool _sending = false;

  bool _uploading = false;

  bool get _busy => _running != null || _sending || _uploading;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      // Purane login wale version ka saved password hata do.
      p.remove('backup_cloud_email');
      p.remove('backup_cloud_password');
      if (mounted) setState(() => _number = p.getString(_kNumberKey));
    });
  }

  /// SQL file banao aur Supabase Storage mein rakho.
  Future<void> _uploadCloud() async {
    setState(() => _uploading = true);
    try {
      final path = await CloudBackupService.upload();
      AppToast.success('Supabase mein save ho gaya: $path');
    } catch (e) {
      AppToast.error('Upload fail: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  /// Number poochho aur yaad rakho. Cancel par null.
  Future<String?> _editNumber() async {
    var input = _number ?? '';
    String? error;
    final number = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) {
          void save() {
            final n = whatsappNumber(input);
            if (n == null) {
              setDialog(() => error = 'Sahi number likhein');
            } else {
              Navigator.pop(context, n);
            }
          }

          return AlertDialog(
            title: const Text('WhatsApp number'),
            content: TextFormField(
              initialValue: input,
              autofocus: true,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                  hintText: '03001234567', errorText: error),
              onChanged: (v) => input = v,
              onFieldSubmitted: (_) => save(),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              FilledButton(onPressed: save, child: const Text('Save')),
            ],
          );
        },
      ),
    );
    if (number == null || !mounted) return null;
    setState(() => _number = number);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kNumberKey, number);
    return number;
  }

  /// Poora backup banao → number ki chat kholo → file folder mein dikhao.
  Future<void> _sendWhatsApp() async {
    final number = _number ?? await _editNumber();
    if (number == null || !mounted) return;
    final folder = _folder ??
        await getDirectoryPath(confirmButtonText: 'Yahan save karein');
    if (folder == null || !mounted) return;

    setState(() {
      _sending = true;
      _folder = folder;
    });
    try {
      final path =
          await DatabaseExportService.export(ExportType.full, folder);
      if (mounted) setState(() => _lastFile = path);
      final opened = await DatabaseExportService.openWhatsApp(
          number, '${StoreConfig.storeName} backup');
      await DatabaseExportService.showFile(path);
      if (opened) {
        AppToast.success('Ab file ko WhatsApp chat mein drag karke Send karein');
      } else {
        AppToast.error('WhatsApp nahi khula. File ban gayi hai.');
      }
    } catch (e) {
      AppToast.error('Backup fail: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _download(ExportType type) async {
    final folder = await getDirectoryPath(
      initialDirectory: _folder,
      confirmButtonText: 'Yahan save karein',
    );
    if (folder == null || !mounted) return;

    setState(() {
      _running = type;
      _folder = folder;
    });
    try {
      final path = await DatabaseExportService.export(type, folder);
      AppToast.success('File save ho gayi');
      if (mounted) setState(() => _lastFile = path);
    } catch (e) {
      AppToast.error('Download fail: $e');
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final canExport = auth.isOwner ||
        ref
            .watch(permissionsProvider)
            .isGranted(auth.userId, auth.role, 'backup.create');

    Widget tile(ExportType type, IconData icon, String title, String detail) =>
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Icon(icon, color: BranchColor.navy),
            title: Text(title,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(detail),
            trailing: _running == type
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5))
                : FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: BranchColor.navy),
                    onPressed: canExport && !_busy
                        ? () => _download(type)
                        : null,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Download'),
                  ),
          ),
        );

    return Scaffold(
      appBar: const BranchAppBar(
        title: 'Backup',
        subtitle: 'Is branch ka PostgreSQL database file mein download karein',
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Local se Supabase sync ka haal: kisi table ka data na ja raha ho to yahan error.
          const SyncTablesSection(),
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: const Icon(Icons.send_rounded, color: Colors.green),
              title: const Text('WhatsApp par bhejein',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(_number == null
                  ? 'Poora backup banega aur chat khulegi — file drag karke Send karein'
                  : '+$_number — file drag karke Send karein'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Number badlein',
                    onPressed: canExport && !_busy ? _editNumber : null,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  _sending
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5))
                      : FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.green.shade700),
                          onPressed:
                              canExport && !_busy ? _sendWhatsApp : null,
                          icon: const Icon(Icons.send_rounded, size: 18),
                          label: const Text('Bhejein'),
                        ),
                ],
              ),
            ),
          ),
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: const Icon(Icons.cloud_upload_outlined,
                  color: BranchColor.navy),
              title: const Text('Supabase mein save karein',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text(
                  'Poori SQL file (.sql.gz) — har dafa nayi file banti hai'),
              trailing: _uploading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2.5))
                  : FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: BranchColor.navy),
                      onPressed: canExport && !_busy ? _uploadCloud : null,
                      icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                      label: const Text('Upload'),
                    ),
            ),
          ),
          tile(ExportType.full, Icons.storage_rounded, 'Poora backup',
              'Schema + data (.backup) — pgAdmin ke Restore se wapas aata hai'),
          tile(ExportType.schema, Icons.account_tree_outlined, 'Sirf schema',
              'Tables, functions, triggers (.sql) — data nahi'),
          tile(ExportType.data, Icons.table_rows_outlined, 'Sirf data',
              'Saari rows INSERT statements mein (.sql)'),
          if (!canExport)
            const Text('Aap ko backup download karne ki permission nahi hai.'),
          if (_lastFile != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.check_circle, color: Colors.green),
                title: const Text('Aakhri download'),
                subtitle: SelectableText(_lastFile!),
                trailing: TextButton(
                  onPressed: () => DatabaseExportService.openFolder(_folder!),
                  child: const Text('Folder kholein'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
