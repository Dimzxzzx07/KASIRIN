import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/audit_service.dart';
import '../core/services/ledger_service.dart';
import '../core/utils/formatters.dart';
import 'auth_provider.dart';
import 'branch_provider.dart';
import 'product_provider.dart';

/// Sales history, daily stats and owner-only void with stock restore.
class TransactionProvider extends ChangeNotifier {
  List<Sale> _sales = <Sale>[];
  List<SaleItem> _items = <SaleItem>[];
  String _filter = 'Hari ini';
  String _search = '';

  List<Sale> get sales => _sales;
  List<SaleItem> get items => _items;
  String get filter => _filter;
  String get search => _search;

  void setFilter(String f) {
    _filter = f;
    notifyListeners();
  }

  void setSearch(String v) {
    _search = v;
    notifyListeners();
  }

  Future<void> reload({String branchId = ''}) async {
    final DateTime now = DateTime.now();
    String where = '1=1';
    final List<Object?> args = <Object?>[];
    if (branchId.isNotEmpty) {
      where += ' AND branchId = ?';
      args.add(branchId);
    }
    if (_filter == 'Hari ini') {
      where += ' AND date(createdAt) = date(?)';
      args.add(now.toIso8601String());
    } else if (_filter == '7 Hari') {
      where += ' AND createdAt >= ?';
      args.add(now.subtract(const Duration(days: 7)).toIso8601String());
    } else if (_filter == '30 Hari') {
      where += ' AND createdAt >= ?';
      args.add(now.subtract(const Duration(days: 30)).toIso8601String());
    }
    if (_search.trim().isNotEmpty) {
      where += ' AND (invoiceNo LIKE ? OR customerName LIKE ? OR cashierName LIKE ?)';
      final String like = '%${_search.trim()}%';
      args..add(like)..add(like)..add(like);
    }
    _sales = (await DatabaseHelper.instance
            .raw('SELECT * FROM transactions WHERE $where ORDER BY createdAt DESC LIMIT 300', args))
        .map((Map<String, dynamic> m) => Sale.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<void> loadItems(String saleId) async {
    _items = (await DatabaseHelper.instance.query('transactionItems',
            where: 'transactionId = ?', whereArgs: [saleId]))
        .map((Map<String, dynamic> m) => SaleItem.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<List<SaleItem>> itemsOf(String saleId) async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
        .query('transactionItems', where: 'transactionId = ?', whereArgs: [saleId]);
    return rows.map((Map<String, dynamic> m) => SaleItem.fromMap(m)).toList();
  }

  Future<Sale?> saleByInvoice(String invoiceNo) async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
        .raw('SELECT * FROM transactions WHERE invoiceNo = ?', [invoiceNo]);
    return rows.isEmpty ? null : Sale.fromMap(rows.first);
  }

  /// Owner-only void: restores stock, reverses the ledger, logs the audit trail.
  Future<String> voidSale(Sale sale,
      {required AuthProvider auth,
      required BranchProvider branch,
      required ProductProvider products}) async {
    if (!auth.isOwner) return 'Hanya Pemilik yang dapat membatalkan transaksi';
    if (sale.status == 'void') return 'Transaksi sudah dibatalkan';
    final DatabaseHelper db = DatabaseHelper.instance;
    await db.rawUpdate("UPDATE transactions SET status = 'void' WHERE id = ?", [sale.id]);

    final List<Map<String, dynamic>> rows = await db.query('transactionItems',
        where: 'transactionId = ?', whereArgs: [sale.id]);
    for (final Map<String, dynamic> r in rows) {
      final String pid = (r['productId'] ?? '') as String;
      final double qty = ((r['qty'] ?? 0) as num).toDouble();
      if (pid.isNotEmpty && qty > 0) {
        await db.rawUpdate(
          'UPDATE products SET stock = stock + ? WHERE id = ?', [qty, pid]);
      }
    }
    await LedgerService.reverseSale(sale.id, sale.invoiceNo, sale.paymentMethod,
        sale.total, branch.activeId);
    await AuditService.log(
        'SALE_VOID', '${sale.invoiceNo} dibatalkan (${Fmt.rp(sale.total)}), stok dikembalikan',
        userName: auth.currentUserName, role: auth.currentRole);
    products.reload();
    await reload(branchId: branch.activeId);
    return 'ok';
  }

  /// Prints the special invoice placeholder (kept for compat).
  static String invoiceTag(Sale s) => s.invoiceNo;
}
