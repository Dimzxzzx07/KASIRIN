import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// System notifications for: low stock, expiry, kasbon due, supplier debt,
/// receivables, sync/backup queue and security alerts.
class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready || !(defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)) {
      return;
    }
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(const InitializationSettings(android: android, iOS: ios));
    _ready = true;
  }

  /// Test hook: widget tests share statics across testWidgets cases, so a
  /// test that needs init() to run again must reset this flag first.
  static void resetForTest() => _ready = false;

  static Future<void> show(String type, String title, String body) async {
    if (!_ready) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kasirin_alerts', 'KASIRIN Alerts',
        channelDescription: 'Low stock, expiry, kasbon, security alerts',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
      ),
      iOS: DarwinNotificationDetails(presentSound: true),
    );
    try {
      await _plugin.show(DateTime.now().millisecondsSinceEpoch ~/ 1000 % 100000, title, body, details);
    } catch (_) {
      // Notifications are best-effort; never crash the app because of them.
    }
  }
}
