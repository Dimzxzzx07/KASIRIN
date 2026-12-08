import 'package:flutter/material.dart';

import '../core/database/database_helper.dart';
import 'settings_provider.dart';

/// Theme switching: warm yellow-brown light theme and matching dark mode.
class ThemeProvider extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  Future<void> load(SettingsProvider settings) async {
    final String v = settings.get('themeMode', 'system');
    _mode = switch (v) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode, SettingsProvider settings) async {
    _mode = mode;
    const Map<ThemeMode, String> names = {
      ThemeMode.light: 'light',
      ThemeMode.dark: 'dark',
      ThemeMode.system: 'system',
    };
    await settings.set('themeMode', names[mode] ?? 'system');
    notifyListeners();
  }

  Future<void> toggleDark(SettingsProvider settings) async {
    final ThemeMode next =
        _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await setMode(next, settings);
  }
}
