import 'package:flutter/material.dart';

import '../core/database/database_helper.dart';

/// Reads/writes the `settings` key-value table with a cached copy.
class SettingsProvider extends ChangeNotifier {
  final Map<String, String> _cache = <String, String>{};
  bool _loaded = false;

  Future<void> load() async {
    final List<Map<String, dynamic>> rows =
        await DatabaseHelper.instance.query('settings');
    _cache
      ..clear()
      ..addEntries(rows.map((Map<String, dynamic> r) =>
          MapEntry<String, String>((r['key'] ?? '') as String, (r['value'] ?? '') as String)));
    _loaded = true;
    notifyListeners();
  }

  bool get loaded => _loaded;

  String get(String key, [String fallback = '']) {
    if (!_loaded) load();
    return _cache[key] ?? fallback;
  }

  String get storeName => get('storeName', 'Warung KASIRIN');
  String get storeAddress => get('storeAddress', '');
  String get storePhone => get('storePhone', '');
  String get receiptFooter => get('receiptFooter', 'Terimakasih atas kunjungan anda!');
  double get ppnPercent => double.tryParse(get('ppnPercent', '0')) ?? 0;
  int get paperSize => int.tryParse(get('paperSize', '58')) ?? 58;
  int get copies => int.tryParse(get('copies', '1')) ?? 1;
  String get printerMac => get('printerMac', '');
  String get printerName => get('printerName', '');
  bool get soundAlert => get('soundAlert', '1') == '1';
  bool get autoLock => get('autoLock', '1') == '1';
  bool get autoBackup => get('autoBackup', '1') == '1';
  String get geminiModel => get('geminiModel', 'gemini-2.0-flash');
  String get syncEndpoint => get('syncEndpoint', '');
  bool get hasGeminiKey => get('geminiKey', '').trim().isNotEmpty;

  Future<void> set(String key, String value) async {
    _cache[key] = value;
    await DatabaseHelper.instance.rawUpdate(
      'INSERT OR REPLACE INTO settings(key, value) VALUES(?, ?)', [key, value]);
    notifyListeners();
  }

  Future<void> setMany(Map<String, String> values) async {
    for (final MapEntry<String, String> e in values.entries) {
      _cache[e.key] = e.value;
      await DatabaseHelper.instance.rawUpdate(
        'INSERT OR REPLACE INTO settings(key, value) VALUES(?, ?)',
        [e.key, e.value]);
    }
    notifyListeners();
  }
}
