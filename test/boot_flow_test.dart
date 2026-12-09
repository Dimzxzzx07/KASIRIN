// KASIRIN startup verification tests.
//
// These tests exercise the REAL boot path (KasirinBootstrap -> SplashScreen)
// with a real SQLite database (sqflite FFI) and produce golden PNG
// screenshots under test/goldens so the rendering can be verified visually.
//
// Key behaviour under test (user requirements):
//  1. Fresh install: NO password / lock screen. Straight to onboarding.
//  2. Lock only appears if the owner enabled it in Settings -> Keamanan.
//  3. A startup failure must render a visible error screen + retry button
//     (never a blank white screen).
//
// NOTE: widget tests run under a FakeAsync clock. Real SQLite I/O cannot
// complete there, so the database is pre-warmed inside tester.runAsync().
// KasirinBootstrap's own DBHelper.init() then returns the already-open,
// single-instance connection instantly (no I/O) and the boot proceeds on
// the fake clock, exactly like the real app flow.
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirin/core/constants.dart';
import 'package:kasirin/data/database.dart';
import 'package:kasirin/data/repo.dart';
import 'package:kasirin/features/lock/lock_screen.dart';
import 'package:kasirin/features/onboarding_screen.dart';
import 'package:kasirin/features/splash_screen.dart';
import 'package:kasirin/main.dart';
import 'package:kasirin/services/auth_service.dart';
import 'package:kasirin/services/notification_service.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadRealFont() async {
  final bytes = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf')
      .readAsBytesSync();
  final loader = FontLoader('Roboto')
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void _mockNotifications() {
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async => true);
}

void _breakNotifications() {
  // Simulate a real plugin init failure (deterministic on the FakeAsync
  // clock): the platform channel handler throws during boot.
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
    throw PlatformException(code: 'test_fail', message: 'Simulated init failure');
  });
}

/// Pre-warm the SQLite database in REAL async time so the boot flow can
/// proceed on the FakeAsync test clock.
Future<void> prepareDb(WidgetTester tester,
    {required bool onboarded, String? pin}) async {
  await tester.runAsync(() async {
    DBHelper.ffiNoIsolate = true; // required for widget tests (FakeAsync)
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfiNoIsolate;
    await DBHelper.close();
    final dir = await sqflite.getDatabasesPath();
    final base = p.join(dir, 'kasirin.db');
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final f = File('$base$suffix');
      if (f.existsSync()) await f.delete();
    }
    await DBHelper.init(); // fresh DB (creates schema + seeds)
    if (onboarded) await R.i.setBool(SK.onboarded, true);
    if (pin != null) {
      await AuthService.enableWith(method: LockMethods.pin, pin: pin);
    }
  });
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadRealFont();
  });
  setUp(() {
    _mockNotifications();
  });
  tearDown(() {
    // real-zone cleanup happens in the next test's prepareDb()
  });

  Future<void> pumpBoot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const KasirinBootstrap());
    // Advance past the loading spinner and the 1.4s splash delay with
    // explicit pumps: the spinner animates forever so pumpAndSettle would
    // hang on the loading phase.
    await tester.pump(const Duration(milliseconds: 800)); // async init done
    await tester.pump(const Duration(seconds: 2)); // splash -> route change
    try {
      await tester.pumpAndSettle(const Duration(milliseconds: 300),
          EnginePhase.sendSemanticsUpdate, const Duration(seconds: 6));
    } catch (_) {
      // settle timeout is acceptable (e.g. animated screens)
    }
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('1. FRESH INSTALL -> onboarding, NO password/lock screen',
      (tester) async {
    await prepareDb(tester, onboarded: false);
    await pumpBoot(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget,
        reason: 'Fresh install must open the onboarding (no password)');
    expect(find.byType(LockScreen), findsNothing,
        reason: 'Fresh install must NOT show any lock/password screen');
    expect(find.text('Selamat datang di KASIRIN'), findsOneWidget);
    expect(find.textContaining('Tidak ada password saat pertama install'),
        findsOneWidget);

    await expectLater(find.byType(OnboardingScreen),
        matchesGoldenFile('goldens/1_fresh_onboarding.png'));
  });

  testWidgets(
      '2. ONBOARDED + LOCK DISABLED -> straight into home (no password)',
      (tester) async {
    await prepareDb(tester, onboarded: true);
    await pumpBoot(tester);

    expect(find.byType(LockScreen), findsNothing,
        reason: 'Lock disabled -> app opens with no password');
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(SplashScreen), findsNothing);

    await expectLater(find.byType(KasirinBootstrap),
        matchesGoldenFile('goldens/2_home_no_password.png'));
  });

  testWidgets(
      '3. LOCK ENABLED (PIN set in Keamanan) -> lock screen shows',
      (tester) async {
    await prepareDb(tester, onboarded: true, pin: '1234');
    await pumpBoot(tester);

    expect(find.byType(LockScreen), findsOneWidget,
        reason: 'Lock enabled -> lock screen must appear at start');

    await expectLater(find.byType(LockScreen),
        matchesGoldenFile('goldens/3_lock_enabled.png'));
  });

  testWidgets(
      '4. STARTUP FAILURE -> visible error screen + retry (never white)',
      (tester) async {
    await prepareDb(tester, onboarded: false);
    NotificationService.resetForTest(); // force init() to run again
    _breakNotifications(); // NotificationService.init will throw

    await pumpBoot(tester);
    expect(find.text('Gagal menyiapkan data'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);

    await expectLater(find.byType(KasirinBootstrap),
        matchesGoldenFile('goldens/4_error_screen.png'));
  });
}
