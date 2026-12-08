import 'package:flutter/foundation.dart';

/// Global application state shared across screens.
class AppState extends ChangeNotifier {
  String themeMode = 'system'; // system | light | dark
  String role = 'owner'; // owner | kasir
  int unreadNotifs = 0;
  Map<String, String?> settingsCache = {};

  bool get isOwner => role == 'owner';
  bool get isCashier => role == 'kasir';

  void setThemeMode(String mode) {
    themeMode = mode;
    notifyListeners();
  }

  void setRole(String r) {
    role = r;
    notifyListeners();
  }

  void setUnread(int n) {
    unreadNotifs = n;
    notifyListeners();
  }

  void cacheSettings(Map<String, String?> map) {
    settingsCache = map;
    notifyListeners();
  }

  String? setting(String key) => settingsCache[key];
}
