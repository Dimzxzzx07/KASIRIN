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
    await R.i.logAudit('APP_START', 'KASIRIN dibuka');
    final onboarded = await R.i.getBool(SK.onboarded, false);
    final lockEnabled = await AuthService.isEnabled();
    Widget next;
    if (!onboarded) {
      next = const OnboardingScreen();
    } else if (lockEnabled) {
      next = const LockScreen();
    } else {
      next = const HomeShell();
    }
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => next), (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),
            Image.asset('assets/images/logo.png', width: 120, height: 120),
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
