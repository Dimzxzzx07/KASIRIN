import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/audit_service.dart';
import '../core/services/ledger_service.dart';
import '../core/services/sync_service.dart';
import 'auth_provider.dart';
import 'branch_provider.dart';

/// Expenses with store-vs-personal wallet separation (uang pribadi vs toko).
class ExpenseProvider extends ChangeNotifier {
  List<Expense> _expenses = <Expense>[];
  List<Wallet> _wallets = <Wallet>[];

  List<Expense> get expenses => _expenses;
  List<Wallet> get wallets => _wallets;

  Future<void> reload() async {
    _expenses = (await DatabaseHelper.instance
            .raw('SELECT * FROM expenses ORDER BY createdAt DESC LIMIT 300'))
        .map((Map<String, dynamic> m) => Expense.fromMap(m))
        .toList();
    _wallets = (await DatabaseHelper.instance.query('wallets'))
        .map((Map<String, dynamic> m) => Wallet.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<String> addExpense(String category, String description, double amount,
      String wallet,
      {required AuthProvider auth, required BranchProvider branch}) async {
    if (amount <= 0) return 'Nominal harus lebih dari 0';
    final String nowIso = DateTime.now().toIso8601String();
    final Expense e = Expense(
      id: const Uuid().v4(),
      category: category,
      description: description.trim().isEmpty ? category : description.trim(),
      amount: amount,
      wallet: wallet,
      userName: auth.currentUserName,
      branchId: branch.activeId,
      createdAt: nowIso,
    );
    await DatabaseHelper.instance.insert('expenses', e.toMap());
    await LedgerService.addExpense(e.id, e.description, amount, wallet, branch.activeId);
    await SyncService.enqueue('expense',
        {'refId': e.id, 'amount': amount, 'category': category});
    await AuditService.log('EXPENSE_ADD',
        '${e.description} ${amount} (${wallet})',
        userName: auth.currentUserName, role: auth.currentRole);
    await reload();
    return 'ok';
  }

  Future<void> deleteExpense(Expense e,
      {required AuthProvider auth, required BranchProvider branch}) async {
    if (!auth.isOwner) return;
    await DatabaseHelper.instance.delete('expenses', e.id);
    await AuditService.log('EXPENSE_DELETE',
        '${e.description} ${e.amount} dihapus',
        userName: auth.currentUserName, role: auth.currentRole);
    await reload();
  }

  /// Transfer between wallets (e.g. owner takes store cash to personal).
  Future<String> transfer(Wallet from, Wallet to, double amount,
      {required AuthProvider auth, required BranchProvider branch}) async {
    if (amount <= 0) return 'Nominal harus lebih dari 0';
    if (from.id == to.id) return 'Dompet asal dan tujuan sama';
    if (amount > from.balance) return 'Saldo dompet asal tidak cukup';
    final DatabaseHelper db = DatabaseHelper.instance;
    await db.rawUpdate('UPDATE wallets SET balance = balance - ?, updatedAt = ? WHERE id = ?',
        [amount, DateTime.now().toIso8601String(), from.id]);
    await db.rawUpdate('UPDATE wallets SET balance = balance + ?, updatedAt = ? WHERE id = ?',
        [amount, DateTime.now().toIso8601String(), to.id]);
    final String desc =
        'Transfer ${from.name} -> ${to.name} oleh ${auth.currentUserName}';
    await LedgerService.addExpense(const Uuid().v4(), desc, 0, 'Kas Toko', branch.activeId);
    await AuditService.log('WALLET_TRANSFER', desc + ' ' + amount.toString(),
        userName: auth.currentUserName, role: auth.currentRole);
    await reload();
    return 'ok';
  }

  double get todayTotal {
    final String today = DateTime.now().toIso8601String().substring(0, 10);
    return _expenses
        .where((Expense e) => e.createdAt.substring(0, 10) == today)
        .fold<double>(0, (double s, Expense e) => s + e.amount);
  }

  double get monthTotal {
    final String month = DateTime.now().toIso8601String().substring(0, 7);
    return _expenses
        .where((Expense e) => e.createdAt.substring(0, 7) == month)
        .fold<double>(0, (double s, Expense e) => s + e.amount);
  }

  Wallet? walletByName(String name) =>
      _wallets.where((Wallet w) => w.name == name).firstOrNull;
}
