import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../data/repo.dart';
import '../services/auth_service.dart';
import '../widgets/common.dart';
import 'home/home_screen.dart';
import 'lock/lock_screen.dart';
import 'onboarding_screen.dart';

/// Splash: sponsor branding + route decision.
/// Fresh install -> Onboarding (NO password). Lock only if the owner
/// enabled it in Settings -> Keamanan.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _decide();
  }

  Future<void> _decide() async {
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    // Safe default: go straight to the app. Any routing error must never
    // leave the user stuck on a blank screen.
    Widget next = const HomeShell();
    try {
      await R.i.logAudit('APP_START', 'KASIRIN dibuka');
      final onboarded = await R.i.getBool(SK.onboarded, false);
      if (!onboarded) {
        // FRESH INSTALL: no password at all, straight to setup.
        next = const OnboardingScreen();
      } else if (await _lockReachable()) {
        next = const LockScreen();
      }
    } catch (e) {
      debugPrint('Splash routing error (fallback to home): $e');
    }
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => next), (r) => false);
  }

  /// SAFETY NET: the lock screen may only appear when there is actually a
  /// working way to unlock. If the lock flag is on but every credential is
  /// missing/unusable (stale config from an old install, broken biometric
  /// hardware, etc.) the flag is healed to OFF so the user can NEVER be
  /// trapped behind a password prompt.
  Future<bool> _lockReachable() async {
    if (!await AuthService.isEnabled()) return false;
    final hasPin = await AuthService.hasPin();
    final hasPattern = await AuthService.hasPattern();
    final bioOk = await AuthService.biometricEnabled() && await AuthService.biometricAvailable();
    if (hasPin || hasPattern || bioOk) return true;
    // Nothing verifiable -> auto-disable the lock and log it.
    await AuthService.setEnabled(false);
    await R.i.logAudit('SECURITY_HEAL', 'Kunci dimatikan otomatis: tidak ada PIN/pola/biometrik yang bisa dipakai');
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),
            Image.asset('assets/images/logo.png', width: 120, height: 120,
                errorBuilder: (_, __, ___) => const Icon(Icons.point_of_sale, size: 104, color: Color(0xFFF9A825))),
            const SizedBox(height: 18),
            Text(App.name, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 3)),
            Text(App.tagline, style: TextStyle(color: Theme.of(context).hintColor)),
            const Spacer(),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 24), child: SponsorFooter()),
            const SizedBox(height: 12),
            Text('v${App.version}', style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
