import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/audit_service.dart';
import '../core/services/ledger_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/sync_service.dart';
import 'auth_provider.dart';
import 'branch_provider.dart';

/// Customer CRM + loyalty + kasbon (debt) with installment payments
/// and automatic overdue reminders.
class CustomerProvider extends ChangeNotifier {
  List<Customer> _customers = <Customer>[];
  List<Debt> _debts = <Debt>[];
  List<DebtPayment> _payments = <DebtPayment>[];

  List<Customer> get customers => _customers;
  List<Debt> get debts => _debts;
  List<DebtPayment> get payments => _payments;

  Future<void> reload() async {
    _customers = (await DatabaseHelper.instance
            .query('customers', orderBy: 'totalSpent DESC'))
        .map((Map<String, dynamic> m) => Customer.fromMap(m))
        .toList();
    _debts = (await DatabaseHelper.instance
            .raw("SELECT * FROM debts ORDER BY status ASC, dueDate ASC"))
        .map((Map<String, dynamic> m) => Debt.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<void> loadPayments(String debtId) async {
    _payments = (await DatabaseHelper.instance.query('debtPayments',
            where: 'debtId = ?', whereArgs: [debtId], orderBy: 'paidAt DESC'))
        .map((Map<String, dynamic> m) => DebtPayment.fromMap(m))
        .toList();
    notifyListeners();
  }

  Customer? byId(String id) =>
      _customers.where((Customer c) => c.id == id).firstOrNull;
  Customer? byName(String name) => _customers
      .where((Customer c) => c.name.toLowerCase() == name.toLowerCase())
      .firstOrNull;

  Future<void> addCustomer(String name, String phone, String address) async {
    await DatabaseHelper.instance.insert('customers', Customer(
      id: const Uuid().v4(),
      name: name.trim(),
      phone: phone,
      address: address,
      createdAt: DateTime.now().toIso8601String(),
    ).toMap());
    await reload();
  }

  Future<void> updateCustomer(Customer c, Map<String, dynamic> patch) async {
    await DatabaseHelper.instance
        .update('customers', {...c.toMap(), ...patch}, c.id);
    await reload();
  }

  Future<void> deleteCustomer(Customer c) async {
    await DatabaseHelper.instance.delete('customers', c.id);
    await reload();
  }

  Future<List<Sale>> purchaseHistory(Customer c) async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
      "SELECT * FROM transactions WHERE customerId = ? AND status != 'void' ORDER BY createdAt DESC LIMIT 30",
      [c.id]);
    return rows.map((Map<String, dynamic> m) => Sale.fromMap(m)).toList();
  }

  Future<String> preferencesOf(Customer c) async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
      'SELECT p.category AS cat, SUM(ti.qty) AS qty FROM transactionItems ti '
      'JOIN transactions t ON t.id = ti.transactionId '
      'LEFT JOIN products p ON p.id = ti.productId '
      'WHERE t.customerId = ? GROUP BY p.category ORDER BY qty DESC LIMIT 3',
      [c.id]);
    return rows.map((Map<String, dynamic> r) => '${r['cat'] ?? 'Lainnya'}').join(', ');
  }

  /// Manual kasbon entry (outside a POS transaction).
  Future<void> addDebt(String customerName, double amount, DateTime due,
      {required String userName, required String branchId}) async {
    final String id = const Uuid().v4();
    await DatabaseHelper.instance.insert('debts', Debt(
      id: id,
      customerName: customerName.trim(),
      totalAmount: amount,
      dueDate: due.toIso8601String(),
      note: 'Kasbon manual',
      createdAt: DateTime.now().toIso8601String(),
    ).toMap());
    await AuditService.log('DEBT_ADD',
        'Kasbon manual $customerName ${amount} tempo ${due.toIso8601String().substring(0, 10)}',
        userName: userName);
    await NotificationService.runChecks();
    await reload();
  }

  /// Installment payment (cicilan kasbon).
  Future<String> payDebt(Debt debt, double amount, String method,
      {required AuthProvider auth, required BranchProvider branch}) async {
    if (debt.status == 'settled') return 'Kasbon sudah lunas';
    if (amount <= 0) return 'Nominal harus lebih dari 0';
    if (amount > debt.remaining + 0.001) return 'Nominal melebihi sisa tagihan';
    final DatabaseHelper db = DatabaseHelper.instance;
    final String nowIso = DateTime.now().toIso8601String();
    await db.insert('debtPayments', DebtPayment(
      id: const Uuid().v4(),
      debtId: debt.id,
      amount: amount,
      method: method,
      userName: auth.currentUserName,
      paidAt: nowIso,
    ).toMap());

    final double newPaid = debt.paidAmount + amount;
    final bool settled = newPaid >= debt.totalAmount - 0.001;
    await db.rawUpdate('UPDATE debts SET paidAmount = ?, status = ? WHERE id = ?',
        [newPaid, settled ? 'settled' : 'active', debt.id]);

    await LedgerService.addDebtPayment(debt.id, debt.customerName, amount, method,
        branch.activeId);
    await SyncService.enqueue('debt_payment',
        {'refId': debt.id, 'amount': amount, 'customer': debt.customerName});
    await AuditService.log('DEBT_PAY',
        'Cicilan kasbon ${debt.customerName} ${amount} (${method})',
        userName: auth.currentUserName, role: auth.currentRole);
    if (settled) {
      await NotificationService.push('Kasbon lunas',
          'Kasbon ${debt.customerName} sudah lunas.', 'debt');
    }
    await reload();
    return 'ok';
  }

  int get activeDebtCount =>
      _debts.where((Debt d) => d.status == 'active').length;
  int get overdueCount => _debts.where((Debt d) => d.isOverdue).length;
  double get totalOutstanding => _debts
      .where((Debt d) => d.status == 'active')
      .fold<double>(0, (double s, Debt d) => s + d.remaining);
}
