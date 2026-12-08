// Mobile app: branch PC ka IP badalne ka dialog.
import 'package:flutter/material.dart';
import 'package:jan_ghani_final/core/color/app_color.dart';
import 'package:jan_ghani_final/core/config/store_config.dart';
import 'package:jan_ghani_final/core/service/db/db_service.dart';

/// IP save ho jaye to `true` — caller dobara connect kare.
Future<bool> showDbHostDialog(BuildContext context) async {
  final host = TextEditingController(text: StoreConfig.dbHost);
  final port = TextEditingController(text: '${StoreConfig.dbPort}');
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Branch PC ka IP'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Mobile aur branch PC dono same Wi-Fi par hon.',
                style: TextStyle(fontSize: 13, color: AppColor.textMuted)),
            const SizedBox(height: 12),
            TextField(
              controller: host,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                  labelText: 'IP address', hintText: '192.168.100.250'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: port,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Port'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save & Connect')),
      ],
    ),
  );
  if (ok != true || host.text.trim().isEmpty) return false;
  await StoreConfig.saveMobileDbTarget(
      host.text, int.tryParse(port.text.trim()) ?? 5432);
  await DataBaseService.close();
  return true;
}
