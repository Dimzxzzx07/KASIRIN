import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/audit_service.dart';
import '../core/services/ledger_service.dart';
import '../core/utils/formatters.dart';
import 'auth_provider.dart';
import 'branch_provider.dart';
import 'expense_provider.dart';

/// Finance: automatic general ledger, cash reconciliation,
/// omzet targets and wallet balances.
class FinanceProvider extends ChangeNotifier {
  List<LedgerEntry> _entries = <LedgerEntry>[];
  List<CashReconciliation> _recons = <CashReconciliation>[];
  List<OmzetTarget> _targets = <OmzetTarget>[];
  double _systemCash = 0;

  List<LedgerEntry> get entries => _entries;
  List<CashReconciliation> get recons => _recons;
  List<OmzetTarget> get targets => _targets;
  double get systemCash => _systemCash;

  Future<void> reload() async {
    _entries = (await DatabaseHelper.instance
            .raw('SELECT * FROM ledgerEntries ORDER BY createdAt DESC LIMIT 300'))
        .map((Map<String, dynamic> m) => LedgerEntry.fromMap(m))
        .toList();
    _recons = (await DatabaseHelper.instance
            .raw('SELECT * FROM cashReconciliations ORDER BY createdAt DESC LIMIT 60'))
        .map((Map<String, dynamic> m) => CashReconciliation.fromMap(m))
        .toList();
    _targets = (await DatabaseHelper.instance.query('targets'))
        .map((Map<String, dynamic> m) => OmzetTarget.fromMap(m))
        .toList();
    _systemCash = await AnalyticsBridge.cashBalance();
    notifyListeners();
  }

  OmzetTarget? targetFor(String period) =>
      _targets.where((OmzetTarget t) => t.period == period).firstOrNull;

  Future<void> setTarget(String period, double amount) async {
    final OmzetTarget? existing = targetFor(period);
    if (existing == null) {
      await DatabaseHelper.instance.insert('targets', OmzetTarget(
        id: const Uuid().v4(),
        period: period,
        amount: amount,
        createdAt: DateTime.now().toIso8601String(),
      ).toMap());
    } else {
      await DatabaseHelper.instance.update('targets',
          {...existing.toMap(), 'amount': amount}, existing.id);
    }
    await AuditService.log('TARGET_SET', 'Target $period = $amount');
    await reload();
  }

  /// Cash reconciliation: compare the system ledger cash with the physical drawer.
  Future<String> reconcile(double physicalCash, String note,
      {required AuthProvider auth, required BranchProvider branch}) async {
    final double system = _systemCash;
    final double diff = physicalCash - system;
    await DatabaseHelper.instance.insert('cashReconciliations', CashReconciliation(
      id: const Uuid().v4(),
      date: DateTime.now().toIso8601String().substring(0, 10),
      systemCash: system,
      physicalCash: physicalCash,
      difference: diff,
      note: note,
      userName: auth.currentUserName,
      createdAt: DateTime.now().toIso8601String(),
    ).toMap());
    await LedgerService.addReconciliation(const Uuid().v4(), diff, branch.activeId);
    await AuditService.log('CASH_RECONCILE',
        'Kas sistem ${Fmt.rp(system)}, fisik ${Fmt.rp(physicalCash)}, selisih ${Fmt.rp(diff)}',
        userName: auth.currentUserName, role: auth.currentRole);
    await reload();
    return diff == 0 ? 'Kas cocok (selisih 0)' : 'Tersimpan. Selisih ${Fmt.rp(diff)}';
  }

  Map<String, double> accountBalances() {
    final Map<String, double> bal = <String, double>{};
    for (final LedgerEntry e in _entries.reversed) {
      bal[e.account] = (bal[e.account] ?? 0) + e.debit - e.credit;
    }
    return bal;
  }

  /// Wallet balances (store vs personal money separation).
  Future<List<Map<String, dynamic>>> walletSummary() async {
    final List<Map<String, dynamic>> rows =
        await DatabaseHelper.instance.query('wallets');
    return rows
        .map((Map<String, dynamic> r) => <String, dynamic>{
              'name': r['name'],
              'type': r['type'],
              'balance': r['balance'],
            })
        .toList();
  }
}

/// Local bridge so FinanceProvider does not depend on analytics service.
class AnalyticsBridge {
  static Future<double> cashBalance() async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
      "SELECT COALESCE(SUM(debit) - SUM(credit), 0) AS bal FROM ledgerEntries WHERE account = 'Kas Toko'");
    return ((rows.first['bal'] ?? 0) as num).toDouble();
  }
}
