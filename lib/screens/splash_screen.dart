import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../providers/ai_provider.dart';
import '../providers/audit_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/branch_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/product_provider.dart';
import '../providers/promo_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/supplier_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import 'lock_screen.dart';
import 'main_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => SplashScreenState();
}

class SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  Future<void> _boot() async {
    final SettingsProvider settings = context.read<SettingsProvider>();
    final ThemeProvider theme = context.read<ThemeProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final BranchProvider branch = context.read<BranchProvider>();
    try {
      await AppBootstrap.init();
      await settings.load();
      await theme.load(settings);
      await auth.load();
      await branch.load();
      await context.read<ProductProvider>().reload(branchId: branch.activeId);
      await context.read<CustomerProvider>().reload();
      await context.read<SupplierProvider>().reload();
      await context.read<ExpenseProvider>().reload();
      await context.read<FinanceProvider>().reload();
      await context.read<NotificationProvider>().refresh();
      await context.read<AuditProvider>().reload();
      await context.read<PromoProvider>().reload();
      await context.read<TransactionProvider>().reload(branchId: branch.activeId);
      await context.read<AiProvider>().loadHistory();
    } catch (e) {
      debugPrint('boot error: $e');
    }
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (BuildContext c) => const SplashScreenGate()));
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return Scaffold(
      backgroundColor: c.primaryDeep,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withOpacity(0.15)),
              ),
              child: Image.asset('assets/images/logo_ambalan.png',
                  width: 110, height: 110),
            ),
            const SizedBox(height: 18),
            const Text(
              'KASIRIN',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFBC02D),
                letterSpacing: 4,
              ),
            ),
            const SizedBox(height: 4),
            Text(AppConstants.appTagline,
                style: TextStyle(color: Colors.white.withOpacity(0.8),
                    fontSize: 13)),
            const SizedBox(height: 26),
            const CircularProgressIndicator(color: Color(0xFFFBC02D)),
            const SizedBox(height: 30),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Text(
                AppConstants.sponsorFull,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: Colors.white.withOpacity(0.75),
                    height: 1.5),
              ),
            ),
            const SizedBox(height: 10),
            Text('v${AppConstants.appVersion}',
                style: TextStyle(color: Colors.white.withOpacity(0.5),
                    fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

/// Gate: decides between Lock Screen and the main shell.
class SplashScreenGate extends StatelessWidget {
  const SplashScreenGate({super.key});

  @override
  Widget build(BuildContext context) {
    return const LockGate();
  }
}

/// Global gate used at app root: shows the Lock Screen whenever the app is
/// locked (including auto-lock after minimizing), otherwise the main shell.
class LockGate extends StatelessWidget {
  const LockGate({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: auth.locked
          ? const LockScreen(key: ValueKey<String>('lock'))
          : const MainShell(key: ValueKey<String>('shell')),
    );
  }
}
