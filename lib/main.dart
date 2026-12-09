import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/app_state.dart';
import 'core/constants.dart';
import 'core/theme.dart';
import 'data/database.dart';
import 'data/repo.dart';
import 'features/about_screen.dart';
import 'features/ai/ai_charts_screen.dart';
import 'features/ai/ai_hub_screen.dart';
import 'features/customers/customers_screen.dart';
import 'features/expenses/expenses_screen.dart';
import 'features/home/home_screen.dart';
import 'features/menu/level_menu.dart';
import 'features/pos/pos_screen.dart';
import 'features/products/inventory_screen.dart';
import 'features/products/product_list_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/settings/ai_settings_screen.dart';
import 'features/settings/backup_screen.dart';
import 'features/settings/qris_settings_screen.dart';
import 'features/settings/security_settings_screen.dart';
import 'features/settings/settings_hub_screen.dart';
import 'features/settings/store_screen.dart';
import 'features/settings/printer_settings_screen.dart';
import 'features/splash_screen.dart';
import 'features/suppliers/supplier_screen.dart';
import 'features/transactions/transactions_screen.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';

void main() {
  // CRITICAL (anti white-screen): nothing is awaited before runApp().
  // The UI renders first; the database & services initialize inside the
  // widget tree with a visible error screen + retry button if something
  // fails. A startup error can never leave a blank white screen again.
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      debugPrint('KASIRIN framework error: ${details.exception}');
    };
    runApp(const KasirinBootstrap());
  }, (e, s) {
    debugPrint('KASIRIN uncaught error: $e');
  });
}

enum _BootPhase { loading, ready, error }

class KasirinBootstrap extends StatefulWidget {
  const KasirinBootstrap({super.key});
  @override
  State<KasirinBootstrap> createState() => _KasirinBootstrapState();
}

class _KasirinBootstrapState extends State<KasirinBootstrap> {
  _BootPhase _phase = _BootPhase.loading;
  String _error = '';
  AppState? _state;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _phase = _BootPhase.loading;
      _error = '';
    });
    try {
      await DBHelper.init();
      await NotificationService.init();
      final state = AppState();
      final settings = await R.i.allSettings();
      state.cacheSettings(settings);
      state.themeMode = settings[SK.themeMode] ?? 'system';
      await _upgradeMigration(settings);
      if (!mounted) return;
      setState(() {
        _state = state;
        _phase = _BootPhase.ready;
      });
    } catch (e) {
      debugPrint('KASIRIN boot error: $e');
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _phase = _BootPhase.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (_phase) {
      case _BootPhase.loading:
        return _shell(
          const Scaffold(
            backgroundColor: Color(0xFF4E342E),
            body: SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _BootLogo(),
                  SizedBox(height: 18),
                  Text('KASIRIN',
                      style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 3,
                          color: Color(0xFFFBC02D))),
                  SizedBox(height: 24),
                  SizedBox(
                      width: 30,
                      height: 30,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Color(0xFFFBC02D))),
                ],
              ),
            ),
          ),
        );
      case _BootPhase.error:
        return _shell(
          Scaffold(
            backgroundColor: const Color(0xFF4E342E),
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.error_outline,
                        color: Color(0xFFFBC02D), size: 56),
                    const SizedBox(height: 14),
                    const Text('Gagal menyiapkan data',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    const SizedBox(height: 8),
                    Text(
                      _error,
                      textAlign: TextAlign.center,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFF9A825),
                          foregroundColor: const Color(0xFF3E2723)),
                      onPressed: _start,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba Lagi'),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
      case _BootPhase.ready:
        return _shell(
          MultiProvider(
            providers: [ChangeNotifierProvider.value(value: _state!)],
            child: const KasirinApp(),
          ),
        );
    }
  }

  Widget _shell(Widget child) {
    return MaterialApp(
      title: App.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: child,
    );
  }
}

/// Logo with a graceful fallback so a missing asset can never blank the UI.
class _BootLogo extends StatelessWidget {
  const _BootLogo();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo.png',
      width: 110,
      height: 110,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.point_of_sale,
        size: 96,
        color: Color(0xFFFBC02D),
      ),
    );
  }
}

/// One-time migration on app start.
///
/// Upgrading from a pre-1.1.1 install: any app lock that was NOT explicitly
/// configured by the user inside Settings -> Keamanan is removed. Older
/// builds could leave `lock_enabled` on with a PIN the owner never chose,
/// which locked them out of their own app after an update.
Future<void> _upgradeMigration(Map<String, String?> settings) async {
  final stored = settings[SK.appVersion];
  if (stored == App.version) return;
  final lockOn = settings[SK.lockEnabled] == '1' || settings[SK.lockEnabled] == 'true';
  final userConfigured = settings[SK.lockSetupConfirmed] == '1' || settings[SK.lockSetupConfirmed] == 'true';
  if (lockOn && !userConfigured) {
    await AuthService.setEnabled(false);
    await R.i.logAudit('SECURITY_HEAL',
        'Kunci dimatikan otomatis saat upgrade ($stored -> ${App.version}): kunci tidak pernah diatur oleh pengguna');
    await NotificationService.show(
        'security', 'Keamanan KASIRIN', 'Masuk tanpa password. Atur PIN/pola/biometrik di Pengaturan > Keamanan jika ingin mengunci.');
  }
  await R.i.setSetting(SK.appVersion, App.version);
}

class KasirinApp extends StatelessWidget {
  const KasirinApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return MaterialApp(
      title: App.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: switch (state.themeMode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      home: const SplashScreen(),
      routes: {
        '/home': (_) => const HomeShell(),
        '/menu': (_) => const LevelMenuScreen(),
        '/pos': (_) => const PosScreen(),
        '/products': (_) => const ProductListScreen(),
        '/inventory': (_) => const InventoryScreen(),
        '/transactions': (_) => const TransactionsScreen(),
        '/customers': (_) => const CustomersScreen(),
        '/expenses': (_) => const ExpensesScreen(),
        '/reports': (_) => const ReportsScreen(),
        '/suppliers': (_) => const SupplierScreen(),
        '/ai': (_) => const AiHubScreen(),
        '/ai/charts': (_) => const AiChartsScreen(),
        '/stores': (_) => const StoreScreen(),
        '/settings': (_) => const SettingsHubScreen(),
        '/settings/security': (_) => const SecuritySettingsScreen(),
        '/settings/printer': (_) => const PrinterSettingsScreen(),
        '/settings/backup': (_) => const BackupScreen(),
        '/settings/ai': (_) => const AiSettingsScreen(),
        '/settings/qris': (_) => const QrisSettingsScreen(),
        '/about': (_) => const AboutScreen(),
      },
    );
  }
}
