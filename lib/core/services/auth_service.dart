import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

/// Local authentication: PIN, 3x3 pattern and biometrics.
/// There is NO email/password login page in KASIRIN - the app opens
/// directly on the Lock Screen. All credentials live in local SQLite.
class AuthService {
  static final LocalAuthentication _localAuth = LocalAuthentication();

  static String hashPin(String pin) =>
      sha256.convert(utf8.encode('kasirin::${pin.trim()}')).toString();

  static String hashPattern(List<int> pattern) =>
      sha256.convert(utf8.encode('kasirin-pattern::${pattern.join('-')}')).toString();

  static bool patternMatches(String stored, List<int> pattern) {
    if (stored.trim().isEmpty) return false;
    return stored == pattern.join('-') || stored == hashPattern(pattern);
  }

  static Future<bool> deviceSupportsBiometric() async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final bool can = await _localAuth.canCheckBiometrics;
        final bool supported = await _localAuth.isDeviceSupported();
        return can || supported;
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  static Future<bool> authenticateBiometric(String reason) async {
    try {
      if (!(Platform.isAndroid || Platform.isIOS)) return false;
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  static Future<List<String>> availableBiometrics() async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final List<BiometricType> list = await _localAuth.getAvailableBiometrics();
        return list.map((BiometricType t) => t.toString()).toList();
      }
    } catch (_) {}
    return [];
  }
}
