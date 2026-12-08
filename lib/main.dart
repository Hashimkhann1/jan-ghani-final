import 'package:jan_ghani_final/core/config/supabase_keys.dart';
// NOTE: Warehouse app ka entry point lib/main_warehouse.dart mein hai
// (flutter run -t lib/main_warehouse.dart). Yeh file (main.dart) sirf
// Branch/Accountant app ke liye hai — is file mein warehouse ka code
// kabhi paste mat karna. CI targets:
//   - Web (Accountant)  : flutter build web     -t lib/main.dart
//   - Windows (Branch)   : flutter build windows -t lib/main.dart
//   - Windows (Warehouse): flutter build windows -t lib/main_warehouse.dart

import 'dart:io' if (dart.library.html) 'package:jan_ghani_final/core/stub/io_stub.dart';
import 'package:toastification/toastification.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';
import 'package:jan_ghani_final/core/theme/light_theme.dart';
import 'package:jan_ghani_final/features/branch/backup/presentation/screen/branch_backup_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import '../features/branch/authentication/presentation/provider/auth_provider.dart';
import 'core/config/store_config.dart';
import 'core/service/db/db_service.dart';
import 'core/service/sync/sync_service.dart';
import 'core/widget/db_host_dialog.dart';
import 'core/widget/responsive.dart';
import 'core/widget/sidebar/branch_sidebar_widget.dart';
import 'core/routes/accountant_router.dart';
import 'features/branch/authentication/presentation/screen/login_screen.dart';

final supabase = Supabase.instance.client;

void main() async{
  WidgetsFlutterBinding.ensureInitialized();
  // Web URLs bina '#' ke: /login, /dashboard, /branches ... (non-web par no-op)
  usePathUrlStrategy();
  await Supabase.initialize(
    url: SupabaseKeys.url,
    anonKey: SupabaseKeys.anonKey,
    realtimeClientOptions: const RealtimeClientOptions(
      logLevel: RealtimeLogLevel.info,
    ),
  );
  await SharedPreferences.getInstance();

  await StoreConfig.load();
  if (!kIsWeb) {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      SyncService().start();
      DataBaseService.getConnection();
    }
  }
  if (isMobilePlatform) {
    // Phone background mein jaye to Wi-Fi socket mar sakta hai — connection
    // band kar do, agli query nayi connection kholegi.
    AppLifecycleListener(onPause: () => DataBaseService.close());
  }
  // Wrapper: AppToast bina context ke upar daayein message dikha sake.
  runApp(ProviderScope(child: ToastificationWrapper(child: MyApp())));

}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Website → Accountant (go_router, har screen ka apna URL —
    // lib/core/routes/accountant_router.dart). Desktop (Windows/Mac) aur
    // Mobile (Android/iOS) → Branch (Warehouse ka apna alag entry point hai:
    // lib/main_warehouse.dart). Mobile branch PC ke Postgres se Wi-Fi par judta hai.
    if (kIsWeb) {
      return MaterialApp.router(
        title: 'Jan Ghani',
        debugShowCheckedModeBanner: false,
        // Page title left par, har screen mein ek jagah.
        theme: LightTheme.theme.copyWith(
          appBarTheme:
              LightTheme.theme.appBarTheme.copyWith(centerTitle: false),
        ),
        routerConfig: ref.watch(accountantRouterProvider),
      );
    }
    return MaterialApp(
      title: 'Jan Ghani',
      debugShowCheckedModeBanner: false,
      theme: BranchColor.theme(LightTheme.theme),
      builder: (context, child) {
        if (!context.isMobileWidth) return child!;
        // Phone: dialogs ko zyada chaudai mile (default 40px har taraf).
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(
            dialogTheme: theme.dialogTheme.copyWith(
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            ),
          ),
          child: child!,
        );
      },
      home: const _BranchHome(),
    );
  }
}

// ── Desktop / Mobile: Branch ──────────────────────────────────────────────
class _BranchHome extends ConsumerWidget {
  const _BranchHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);

    // ── Loading / checking ──
    if (auth.isLoading || (auth.hasBranch == null && !auth.checkFailed)) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Mobile: IP badal kar dobara connect.
    Future<void> changeHost() async {
      if (await showDbHostDialog(context)) {
        ref.read(authProvider.notifier).retryInit();
      }
    }

    // ── DB reachable nahi — retry, warna setup screen pe mat bhejo ──
    if (auth.checkFailed) {
      return Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 48),
              const SizedBox(height: 12),
              const Text('Database se connect nahi ho saka'),
              const SizedBox(height: 8),
              Text('DB host: ${StoreConfig.dbHost}:${StoreConfig.dbPort}'),
              if (DataBaseService.lastError != null) ...[
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: SelectableText(
                    'Error: ${DataBaseService.lastError}',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () =>
                    ref.read(authProvider.notifier).retryInit(),
                child: const Text('Retry'),
              ),
              if (isMobilePlatform) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: changeHost,
                  icon: const Icon(Icons.lan_outlined),
                  label: const Text('Branch PC ka IP badlein'),
                ),
              ],
            ],
          ),
          ),
        ),
      );
    }

    // ── Branch nahi hai local DB mein ──
    if (!auth.hasBranch!) {
      // Setup / restore sirf branch PC par — phone se PC ka DB na chherein.
      if (isMobilePlatform) {
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.storefront_outlined, size: 48),
                  const SizedBox(height: 12),
                  const Text(
                    'Is database mein branch setup nahi hai. '
                    'Pehle branch PC par setup karein, ya sahi IP daalein.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () =>
                        ref.read(authProvider.notifier).retryInit(),
                    child: const Text('Retry'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: changeHost,
                    child: const Text('Branch PC ka IP badlein'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return const BackupScreen();
    }

    // ── Branch user logged in ──
    if (auth.isLoggedIn) {
      return const BranchSideBar();
    }

    // ── Koi nahi logged in ──
    return const LoginScreen();
  }
}


// Release banane ke liye tag push karo:
//   Branch + Accountant : git tag v1.2.5   && git push origin v1.2.5
//   Warehouse           : git tag wh-v1.2.5 && git push origin wh-v1.2.5
