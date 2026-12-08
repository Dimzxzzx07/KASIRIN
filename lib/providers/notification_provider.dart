import 'package:flutter/material.dart';

import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/notification_service.dart';
import '../core/services/sound_alert_service.dart';

/// Notification center with unread badge and the low-stock alarm control.
class NotificationProvider extends ChangeNotifier {
  List<AppNotification> _items = <AppNotification>[];
  int _unread = 0;
  final Set<String> _alarmed = <String>{};

  List<AppNotification> get items => _items;
  int get unread => _unread;
  bool get alarmPlaying => SoundAlertService.instance.isPlaying;

  Future<void> refresh() async {
    _items = (await DatabaseHelper.instance
            .query('notifications', orderBy: 'createdAt DESC', limit: 150))
        .map((Map<String, dynamic> m) => AppNotification.fromMap(m))
        .toList();
    _unread = _items.where((AppNotification n) => n.isRead == 0).length;
    notifyListeners();
  }

  /// Runs stock/expiry/debt/supplier checks; plays the 5x "tit" alarm when
  /// any product is at exactly 1 unit left (unless already alarmed recently).
  Future<void> checkAll({bool sound = true}) async {
    await NotificationService.runChecks();
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
      "SELECT id, name FROM products WHERE stock = 1");
    for (final Map<String, dynamic> r in rows) {
      final String id = (r['id'] ?? '') as String;
      if (!_alarmed.contains(id)) {
        _alarmed.add(id);
        if (sound) await SoundAlertService.instance.playAlarm();
        break; // one alarm per sweep
      }
    }
    await refresh();
  }

  Future<void> markAllRead() async {
    await DatabaseHelper.instance.rawUpdate(
        'UPDATE notifications SET isRead = 1 WHERE isRead = 0');
    await refresh();
  }

  Future<void> clearAll() async {
    await DatabaseHelper.instance.rawUpdate('DELETE FROM notifications');
    await refresh();
  }

  Future<void> stopAlarm() => SoundAlertService.instance.stopAlarm();
  Future<void> playAlarm() => SoundAlertService.instance.playAlarm();
}
