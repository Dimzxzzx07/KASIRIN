import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

import '../core/constants.dart';
import 'notification_service.dart';
import '../data/repo.dart';

/// App lock service.
///
/// IMPORTANT BEHAVIOR (by design):
/// - A FRESH INSTALL HAS NO PASSWORD. The app opens directly into the
///   home screen without any PIN / pattern / biometric prompt.
/// - The owner can later enable and fully customize the lock inside
///   Settings -> Keamanan (PIN 4-8 digits custom, 3x3 pattern custom,
///   biometric fingerprint/face with PIN/pattern fallback).
/// - Once enabled, the lock screen appears on app start and can be
///   locked manually anytime.
class AuthService {
  static final LocalAuthentication _la = LocalAuthentication();
  static int _wrongAttempts = 0;

  static String _hash(String input) {
    final salted = 'kasirin.v1::$input';
    return sha256.convert(utf8.encode(salted)).toString();
  }

  // ---------- State ----------
  static Future<bool> isEnabled() => R.i.getBool(SK.lockEnabled, false);

  static Future<String> method() async =>
      await R.i.getSetting(SK.lockMethod) ?? LockMethods.pin;

  static Future<bool> hasPin() async =>
      (await R.i.getSetting(SK.lockPinHash))?.isNotEmpty ?? false;

  static Future<bool> hasPattern() async =>
      (await R.i.getSetting(SK.lockPatternHash))?.isNotEmpty ?? false;

  static Future<bool> hasCashierPin() async =>
      (await R.i.getSetting(SK.cashierPinHash))?.isNotEmpty ?? false;

  static Future<bool> biometricEnabled() =>
      R.i.getBool(SK.biometricEnabled, false);

  static Future<bool> biometricAvailable() async {
    try {
      final can = await _la.canCheckBiometrics;
      final list = await _la.getAvailableBiometrics();
      return can &&
          (list.contains(BiometricType.strong) ||
              list.contains(BiometricType.fingerprint) ||
              list.contains(BiometricType.face) ||
              list.contains(BiometricType.iris));
    } catch (_) {
      return false;
    }
  }

  // ---------- Setup (custom passwords) ----------
  static Future<void> savePin(String pin) async {
    await R.i.setSetting(SK.lockPinHash, _hash(pin));
    await R.i.setBool(SK.lockSetupConfirmed, true);
    await R.i.logAudit('SECURITY', 'PIN aplikasi diatur/diubah');
  }

  static Future<bool> verifyPin(String pin) async {
    final h = await R.i.getSetting(SK.lockPinHash);
    return h != null && h == _hash(pin);
  }

  static Future<void> savePattern(List<int> pattern) async {
    await R.i.setSetting(SK.lockPatternHash, _hash(pattern.join('-')));
    await R.i.setBool(SK.lockSetupConfirmed, true);
    await R.i.logAudit('SECURITY', 'Pola aplikasi diatur/diubah');
  }

  static Future<bool> verifyPattern(List<int> pattern) async {
    final h = await R.i.getSetting(SK.lockPatternHash);
    return h != null && h == _hash(pattern.join('-'));
  }

  static Future<void> saveCashierPin(String pin) async {
    await R.i.setSetting(SK.cashierPinHash, pin.isEmpty ? '' : _hash(pin));
    await R.i.logAudit('SECURITY', pin.isEmpty ? 'PIN kasir dihapus' : 'PIN kasir diatur');
  }

  static Future<bool> verifyCashierPin(String pin) async {
    final h = await R.i.getSetting(SK.cashierPinHash);
    return h != null && h.isNotEmpty && h == _hash(pin);
  }

  static Future<void> setBiometric(bool enabled) async {
    await R.i.setBool(SK.biometricEnabled, enabled);
    await R.i.logAudit('SECURITY', 'Biometrik ${enabled ? 'diaktifkan' : 'dimatikan'}');
  }

  static Future<void> setMethod(String m) async {
    await R.i.setSetting(SK.lockMethod, m);
    await R.i.logAudit('SECURITY', 'Metode kunci diubah: $m');
  }

  /// Enable / disable the whole lock. Disabled = app opens with no password.
  static Future<void> setEnabled(bool enabled) async {
    await R.i.setBool(SK.lockEnabled, enabled);
    await R.i.logAudit('SECURITY', 'Kunci aplikasi ${enabled ? 'AKTIF' : 'dimatikan (masuk tanpa password)'}');
    await NotificationService.show('security', 'Keamanan KASIRIN',
        enabled ? 'Kunci aplikasi diaktifkan.' : 'Kunci aplikasi dimatikan: masuk tanpa password.');
  }

  /// Enable lock + set method + credentials in one go (setup wizard).
  static Future<void> enableWith({
    required String method,
    String? pin,
    List<int>? pattern,
    bool biometric = false,
  }) async {
    if (method == LockMethods.pin && pin != null) await savePin(pin);
    if (method == LockMethods.pattern && pattern != null) await savePattern(pattern);
    await setMethod(method);
    await setBiometric(biometric);
    await setEnabled(true);
  }

  static Future<void> disableAll() async {
    await R.i.setSetting(SK.lockPinHash, '');
    await R.i.setSetting(SK.lockPatternHash, '');
    await R.i.setSetting(SK.cashierPinHash, '');
    await setBiometric(false);
    await setEnabled(false);
  }

  // ---------- Unlock ----------
  static Future<bool> authenticateBiometric({String reason = 'Buka KASIRIN'}) async {
    try {
      return await _la.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }

  static int get wrongAttempts => _wrongAttempts;
  static void resetAttempts() => _wrongAttempts = 0;
  static Future<void> registerFailure() async {
    _wrongAttempts++;
    if (_wrongAttempts >= 5) {
      await R.i.logAudit('SECURITY_ALERT', '5x percobaan kunci gagal');
      await NotificationService.show('security', 'KASIRIN - Percobaan gagal',
          'Ada 5 percobaan membuka kunci yang salah. Periksa perangkat Anda.');
    }
  }
}
