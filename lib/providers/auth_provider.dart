import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/audit_service.dart';
import '../core/services/auth_service.dart';

/// Lock-screen state. No email/password login page exists: the app opens
/// directly on the Lock Screen and auto-locks when minimized.
class AuthProvider extends ChangeNotifier {
  List<AppUser> _users = <AppUser>[];
  AppUser? _selectedUser;
  bool _locked = true;
  int _failedAttempts = 0;
  DateTime _lastFail = DateTime.fromMillisecondsSinceEpoch(0);

  List<AppUser> get users => _users;
  AppUser? get selectedUser => _selectedUser;
  bool get locked => _locked;
  int get failedAttempts => _failedAttempts;
  bool get isOwner => _selectedUser?.role == AppConstants.roleOwner;
  String get currentUserName => _selectedUser?.name ?? '';
  String get currentRole => _selectedUser?.role ?? '';

  Duration get lockoutRemaining {
    if (_failedAttempts < 3) return Duration.zero;
    final Duration need = Duration(seconds: _failedAttempts * 2);
    final DateTime until = _lastFail.add(need);
    final Duration left = until.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  Future<void> load() async {
    _users = (await DatabaseHelper.instance.query('users', orderBy: 'role ASC'))
        .map((Map<String, dynamic> m) => AppUser.fromMap(m))
        .toList();
    _selectedUser ??= _users.firstWhere(
      (AppUser u) => u.role == AppConstants.roleOwner,
      orElse: () => _users.first,
    );
    notifyListeners();
  }

  void selectUser(AppUser user) {
    _selectedUser = user;
    _failedAttempts = 0;
    notifyListeners();
  }

  void selectUserById(String id) {
    final AppUser? u = _users.where((AppUser u) => u.id == id).firstOrNull;
    if (u != null) selectUser(u);
  }

  Future<bool> unlockWithPin(String pin) async {
    if (lockoutRemaining > Duration.zero) return false;
    final AppUser? user = _selectedUser;
    if (user == null) return false;
    if (AuthService.hashPin(pin) == user.pinHash) {
      return _grantAccess();
    }
    return _fail();
  }

  Future<bool> unlockWithPattern(List<int> pattern) async {
    if (lockoutRemaining > Duration.zero) return false;
    final AppUser? user = _selectedUser;
    if (user == null) return false;
    if (AuthService.patternMatches(user.pattern, pattern)) {
      return _grantAccess();
    }
    return _fail();
  }

  /// Biometric unlock (fingerprint / face) with PIN-pattern fallback already
  /// available on the same screen.
  Future<bool> unlockWithBiometric() async {
    final AppUser? user = _selectedUser;
    if (user == null || user.biometricEnabled != 1) return false;
    final bool ok = await AuthService.authenticateBiometric(
        'Buka kunci KASIRIN sebagai ${user.name}');
    if (!ok) return false;
    return _grantAccess();
  }

  Future<bool> _grantAccess() async {
    _locked = false;
    _failedAttempts = 0;
    notifyListeners();
    await AuditService.log(
        'UNLOCK', 'Membuka aplikasi (mode ${_selectedUser?.role})',
        userName: _selectedUser?.name ?? '?', role: _selectedUser?.role ?? '?');
    return true;
  }

  Future<bool> _fail() async {
    _failedAttempts++;
    _lastFail = DateTime.now();
    notifyListeners();
    await AuditService.log('UNLOCK_FAILED',
        'Percobaan buka kunci gagal (attempt $_failedAttempts)',
        userName: _selectedUser?.name ?? '?', role: _selectedUser?.role ?? '?');
    return false;
  }

  void lock() {
    _locked = true;
    notifyListeners();
  }

  // ---------- Credential management (owner) ----------
  Future<void> changePin(String newPin) async {
    final AppUser? user = _selectedUser;
    if (user == null) return;
    final Map<String, dynamic> patch = <String, dynamic>{
      'pinHash': AuthService.hashPin(newPin),
    };
    await DatabaseHelper.instance
        .rawUpdate('UPDATE users SET pinHash = ? WHERE id = ?', [patch['pinHash'], user.id]);
    await load();
  }

  Future<void> changePattern(List<int> pattern) async {
    final AppUser? user = _selectedUser;
    if (user == null) return;
    final String stored = pattern.join('-');
    await DatabaseHelper.instance
        .rawUpdate('UPDATE users SET pattern = ? WHERE id = ?', [stored, user.id]);
    await load();
  }

  Future<void> setBiometric(bool enabled) async {
    final AppUser? user = _selectedUser;
    if (user == null) return;
    await DatabaseHelper.instance.rawUpdate(
        'UPDATE users SET biometricEnabled = ? WHERE id = ?',
        [enabled ? 1 : 0, user.id]);
    await load();
  }

  Future<AppUser?> addUser(String name, String role, String pin) async {
    final AppUser user = AppUser(
      id: const Uuid().v4(),
      name: name,
      role: role,
      pinHash: AuthService.hashPin(pin),
      pattern: AppConstants.defaultCashierPattern,
      biometricEnabled: 0,
      createdAt: DateTime.now().toIso8601String(),
    );
    await DatabaseHelper.instance.insert('users', user.toMap());
    await load();
    return user;
  }

  Future<void> deleteUser(String id) async {
    final AppUser? user = _users.where((AppUser u) => u.id == id).firstOrNull;
    if (user == null) return;
    final int ownerCount =
        _users.where((AppUser u) => u.role == AppConstants.roleOwner).length;
    if (user.role == AppConstants.roleOwner && ownerCount <= 1) return;
    await DatabaseHelper.instance.delete('users', id);
    if (_selectedUser?.id == id) {
      _selectedUser = _users.first;
      if (_selectedUser != null) await load();
    } else {
      await load();
    }
  }
}
