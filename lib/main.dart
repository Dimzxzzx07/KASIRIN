import 'package:flutter/material.dart';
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
import 'features/lock/lock_screen.dart';
import 'features/menu/level_menu.dart';
import 'features/onboarding_screen.dart';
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
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DBHelper.init();
  await NotificationService.init();
  final state = AppState();
  final settings = await R.i.allSettings();
  state.cacheSettings(settings);
  state.themeMode = settings[SK.themeMode] ?? 'system';
  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider.value(value: state)],
      child: const KasirinApp(),
    ),
  );
}

class KasirinApp extends StatefulWidget {
  const KasirinApp({super.key});
  @override
  State<KasirinApp> createState() => _KasirinAppState();
}

class _KasirinAppState extends State<KasirinApp> {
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
