import 'dart:convert' show jsonEncode;

import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../core/utils.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../services/notification_service.dart';

/// Central repository over the local SQLite database.
class R {
  R._();
  static final R i = R._();

  // ---------------- Settings ----------------
  Future<Map<String, String?>> allSettings() async {
    final rows = await DBHelper.db.query('settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String?};
  }

  Future<String?> getSetting(String key) async {
    final rows = await DBHelper.db.query('settings', where: 'key=?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    await DBHelper.db.insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> getInt(String key, int def) async {
    final v = await getSetting(key);
    return v == null ? def : int.tryParse(v) ?? def;
  }

  Future<double> getDouble(String key, double def) async {
    final v = await getSetting(key);
    return v == null ? def : double.tryParse(v) ?? def;
  }

  Future<bool> getBool(String key, bool def) async {
    final v = await getSetting(key);
    if (v == null) return def;
    return v == '1' || v == 'true';
  }

  Future<void> setBool(String key, bool v) => setSetting(key, v ? '1' : '0');

  // ---------------- Stores ----------------
  Future<List<StoreModel>> stores() async {
    final rows = await DBHelper.db.query('stores', orderBy: 'id');
    return rows.map(StoreModel.fromMap).toList();
  }

  Future<StoreModel?> activeStore() async {
    final rows = await DBHelper.db.query('stores', where: 'is_active=1', limit: 1);
    return rows.isEmpty ? null : StoreModel.fromMap(rows.first);
  }

  Future<int> addStore(StoreModel s) => DBHelper.db.insert('stores', s.toMap());

  Future<void> activateStore(int id) async {
    final batch = DBHelper.db.batch();
    batch.update('stores', {'is_active': 0});
    batch.update('stores', {'is_active': 1}, where: 'id=?', whereArgs: [id]);
    await batch.commit(noResult: true);
  }

  Future<void> updateStore(StoreModel s) async {
    await DBHelper.db.update('stores', {'name': s.name, 'address': s.address, 'phone': s.phone},
        where: 'id=?', whereArgs: [s.id]);
  }

  // ---------------- Categories ----------------
  Future<List<Map<String, dynamic>>> categories() async =>
      await DBHelper.db.query('categories', orderBy: 'name');

  Future<int> addCategory(String name) async {
    final id = await DBHelper.db.insert('categories', {'name': name},
        conflictAlgorithm: ConflictAlgorithm.ignore);
    if (id == 0) {
      final rows = await DBHelper.db.query('categories', where: 'name=?', whereArgs: [name]);
      return (rows.first['id'] as int?) ?? 0;
    }
    return id;
  }

  // ---------------- Products ----------------
  Future<List<Product>> products({String query = '', int? categoryId, bool lowOnly = false}) async {
    final where = <String>[];
    final args = <dynamic>[];
    if (query.isNotEmpty) {
      where.add('(name LIKE ? OR barcode LIKE ?)');
      args.addAll(['%$query%', '$query%']);
    }
    if (categoryId != null) {
      where.add('category_id=?');
      args.add(categoryId);
    }
    if (lowOnly) {
      where.add('stock <= min_stock');
    }
    final rows = await DBHelper.db.query('products',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args.isEmpty ? null : args,
        orderBy: 'name');
    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> productByBarcode(String barcode) async {
    final rows = await DBHelper.db.query('products', where: 'barcode=?', whereArgs: [barcode], limit: 1);
    return rows.isEmpty ? null : Product.fromMap(rows.first);
  }

  Future<Product?> productById(int id) async {
    final rows = await DBHelper.db.query('products', where: 'id=?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Product.fromMap(rows.first);
  }

  Future<int> saveProduct(Product p) async {
    if (p.id == null) return await DBHelper.db.insert('products', p.toMap());
    await DBHelper.db.update('products', p.toMap(), where: 'id=?', whereArgs: [p.id]);
    return p.id!;
  }

  Future<void> deleteProduct(int id) async {
    await DBHelper.db.delete('products', where: 'id=?', whereArgs: [id]);
  }

  Future<void> adjustStock(int productId, int delta, String type, String ref) async {
    final p = await productById(productId);
    if (p == null) return;
    final newStock = p.stock + delta;
    await DBHelper.db.update('products', {'stock': newStock, 'updated_at': DateTime.now().toIso8601String()},
        where: 'id=?', whereArgs: [productId]);
    await DBHelper.db.insert('stock_movements', {
      'product_id': productId, 'type': type, 'qty': delta, 'ref': ref,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> recordPriceChange(int productId, double os, double ns, double oc, double nc) async {
    await DBHelper.db.insert('price_changes', {
      'product_id': productId, 'old_sell': os, 'new_sell': ns,
      'old_cost': oc, 'new_cost': nc, 'changed_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> priceHistory(int productId) async =>
      await DBHelper.db.query('price_changes', where: 'product_id=?', whereArgs: [productId], orderBy: 'changed_at DESC');

  Future<List<Product>> lowStock() => products(lowOnly: true);

  Future<List<Product>> expiring(int withinDays) async {
    final limit = DateTime.now().add(Duration(days: withinDays));
    final rows = await DBHelper.db.rawQuery(
        "SELECT * FROM products WHERE expiry_date IS NOT NULL AND expiry_date != '' AND date(expiry_date) <= ? ORDER BY expiry_date",
        [dateKey(limit)]);
    return rows.map(Product.fromMap).toList();
  }

  Future<double> stockValue() async {
    final rows = await DBHelper.db.rawQuery('SELECT SUM(stock*cost_price) v FROM products');
    return (rows.first['v'] as num?)?.toDouble() ?? 0;
  }

  Future<int> productCount() async {
    final rows = await DBHelper.db.rawQuery('SELECT COUNT(*) c FROM products');
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<int> nextProductSeq() async {
    final rows = await DBHelper.db.rawQuery('SELECT COUNT(*) c FROM products');
    return ((rows.first['c'] as int?) ?? 0) + 1;
  }

  // ---------------- Transactions ----------------
  /// Creates a complete transaction: items, stock decrement, movements,
  /// customer loyalty update, kasbon record, audit + low-stock checks.
  Future<Map<String, dynamic>> createTransaction({
    required Txn txn,
    required List<CartItem> cart,
    Kasbon? kasbon,
    String user = 'owner',
  }) async {
    final db = DBHelper.db;
    final now = DateTime.now().toIso8601String();
    final pointRate = await getDouble('point_rate', 10000);
    int txnId = 0;
    await db.transaction((t) async {
      txnId = await t.insert('transactions', txn.toMap());
      for (final c in cart) {
        await t.insert('transaction_items', {
          'transaction_id': txnId, 'product_id': c.product.id,
          'name': c.product.name, 'qty': c.qty, 'price': c.manualPrice,
          'cost': c.product.costPrice, 'subtotal': c.subtotal,
        });
        if (c.product.id != null) {
          await t.update('products', {'stock': c.product.stock - c.qty, 'updated_at': now},
              where: 'id=?', whereArgs: [c.product.id]);
          await t.insert('stock_movements', {
            'product_id': c.product.id, 'type': 'out', 'qty': -c.qty,
            'ref': txn.invoiceNo, 'created_at': now,
          });
        }
      }
      if (kasbon != null) {
        await t.insert('kasbon', {...kasbon.toMap(), 'transaction_id': txnId});
      }
      if (txn.customerId != null) {
        final rows = await t.query('customers', where: 'id=?', whereArgs: [txn.customerId], limit: 1);
        if (rows.isNotEmpty) {
          final c = Customer.fromMap(rows.first);
          final earned = pointRate > 0 ? (txn.total / pointRate).floor() : 0;
          await t.update('customers', {
            'total_spent': c.totalSpent + txn.total,
            'visit_count': c.visitCount + 1,
            'points': c.points + earned,
            'last_visit': now,
          }, where: 'id=?', whereArgs: [txn.customerId]);
        }
      }
    });
    await logAudit('TRANSACTION', '${txn.invoiceNo} ${rp(txn.total)} ${txn.paymentType}', user: user);
    // Low stock checks -> notifications (sound is triggered by caller).
    final lows = <Product>[];
    for (final c in cart) {
      final fresh = c.product.id != null ? await productById(c.product.id!) : null;
      if (fresh != null && fresh.isLow) lows.add(fresh);
    }
    for (final p in lows) {
      await pushNotif('low_stock', 'Stok menipis: ${p.name}',
          'Sisa ${p.stock} ${p.unit} (min ${p.minStock}). Segera restock.');
    }
    return {'id': txnId, 'invoice': txn.invoiceNo, 'low': lows};
  }

  Future<List<Txn>> transactions({int limit = 200, String? paymentType, String? date, String? query}) async {
    final where = <String>["status='ok'"];
    final args = <dynamic>[];
    if (paymentType != null && paymentType.isNotEmpty) {
      where.add('payment_type=?');
      args.add(paymentType);
    }
    if (date != null && date.isNotEmpty) {
      where.add("date(created_at)=?");
      args.add(date);
    }
    if (query != null && query.isNotEmpty) {
      where.add('(invoice_no LIKE ? OR cashier LIKE ?)');
      args.addAll(['%$query%', '%$query%']);
    }
    final rows = await DBHelper.db.query('transactions',
        where: where.join(' AND '), whereArgs: args, orderBy: 'created_at DESC', limit: limit);
    return rows.map(Txn.fromMap).toList();
  }

  Future<List<TxnItem>> txnItems(int txnId) async {
    final rows = await DBHelper.db.query('transaction_items', where: 'transaction_id=?', whereArgs: [txnId]);
    return rows.map(TxnItem.fromMap).toList();
  }

  Future<Txn?> txnById(int id) async {
    final rows = await DBHelper.db.query('transactions', where: 'id=?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Txn.fromMap(rows.first);
  }

  /// Void (owner only): restores stock, marks transaction void.
  Future<void> voidTransaction(int txnId, String user) async {
    final txn = await txnById(txnId);
    if (txn == null) return;
    final items = await txnItems(txnId);
    final now = DateTime.now().toIso8601String();
    final batch = DBHelper.db.batch();
    batch.update('transactions', {'status': 'void'}, where: 'id=?', whereArgs: [txnId]);
    for (final it in items) {
      if (it.productId != null) {
        batch.rawUpdate('UPDATE products SET stock = stock + ?, updated_at=? WHERE id=?',
            [it.qty, now, it.productId]);
        batch.insert('stock_movements', {
          'product_id': it.productId, 'type': 'in', 'qty': it.qty,
          'ref': 'VOID-${txn.invoiceNo}', 'created_at': now,
        });
      }
    }
    await batch.commit(noResult: true);
    await logAudit('VOID_TXN', 'Void ${txn.invoiceNo} ${rp(txn.total)}', user: user);
  }

  Future<Map<String, double>> statsRange(String startKey, String endKey) async {
    final db = DBHelper.db;
    final txns = await db.rawQuery(
        "SELECT payment_type, SUM(total) t, COUNT(*) c FROM transactions WHERE status='ok' AND date(created_at)>=? AND date(created_at)<=? GROUP BY payment_type",
        [startKey, endKey]);
    double revenue = 0, cash = 0, qris = 0, kasbon = 0, mixed = 0;
    int count = 0;
    for (final r in txns) {
      final t = (r['t'] as num?)?.toDouble() ?? 0;
      final c = (r['c'] as int?) ?? 0;
      revenue += t;
      count += c;
      final pt = r['payment_type'] as String? ?? '';
      if (pt == 'tunai') cash += t;
      if (pt == 'qris') qris += t;
      if (pt == 'kasbon') kasbon += t;
      if (pt == 'campuran') mixed += t;
    }
    final profitRows = await db.rawQuery(
        "SELECT SUM((i.price-i.cost)*i.qty) p FROM transaction_items i JOIN transactions t ON t.id=i.transaction_id WHERE t.status='ok' AND date(t.created_at)>=? AND date(t.created_at)<=?",
        [startKey, endKey]);
    final profit = (profitRows.first['p'] as num?)?.toDouble() ?? 0;
    final exp = await db.rawQuery(
        'SELECT SUM(amount) e FROM expenses WHERE date(created_at)>=? AND date(created_at)<=?',
        [startKey, endKey]);
    final expense = (exp.first['e'] as num?)?.toDouble() ?? 0;
    return {
      'revenue': revenue, 'cash': cash, 'qris': qris, 'kasbon': kasbon,
      'mixed': mixed, 'profit': profit, 'expense': expense, 'count': count.toDouble(),
    };
  }

  Future<List<Map<String, dynamic>>> dailySales(int days) async {
    final rows = await DBHelper.db.rawQuery(
        "SELECT date(created_at) d, SUM(total) t, SUM(CASE WHEN payment_type='tunai' THEN total ELSE 0 END) cash, SUM(CASE WHEN payment_type='qris' THEN total ELSE 0 END) qris FROM transactions WHERE status='ok' AND date(created_at) >= date('now', ?) GROUP BY d ORDER BY d",
        ['-${days} days']);
    return rows;
  }

  Future<List<Map<String, dynamic>>> profitTrend(int days) async {
    final rows = await DBHelper.db.rawQuery(
        "SELECT date(t.created_at) d, SUM((i.price-i.cost)*i.qty) p FROM transaction_items i JOIN transactions t ON t.id=i.transaction_id WHERE t.status='ok' AND date(t.created_at) >= date('now', ?) GROUP BY d ORDER BY d",
        ['-${days} days']);
    return rows;
  }

  Future<List<Map<String, dynamic>>> topProducts(int days, {int limit = 10}) async {
    return await DBHelper.db.rawQuery(
        "SELECT i.name, SUM(i.qty) qty, SUM(i.subtotal) sales FROM transaction_items i JOIN transactions t ON t.id=i.transaction_id WHERE t.status='ok' AND date(t.created_at) >= date('now', ?) GROUP BY i.name ORDER BY sales DESC LIMIT $limit",
        ['-${days} days']);
  }

  Future<Map<String, double>> categorySales(int days) async {
    final rows = await DBHelper.db.rawQuery(
        "SELECT COALESCE(c.name,'Lainnya') cat, SUM(i.subtotal) s FROM transaction_items i JOIN transactions t ON t.id=i.transaction_id LEFT JOIN products p ON p.id=i.product_id LEFT JOIN categories c ON c.id=p.category_id WHERE t.status='ok' AND date(t.created_at) >= date('now', ?) GROUP BY cat",
        ['-${days} days']);
    return {for (final r in rows) (r['cat'] as String? ?? '?'): (r['s'] as num?)?.toDouble() ?? 0};
  }

  Future<Map<String, double>> paymentMix(int days) async {
    final rows = await DBHelper.db.rawQuery(
        "SELECT payment_type pt, SUM(total) s FROM transactions WHERE status='ok' AND date(created_at) >= date('now', ?) GROUP BY pt",
        ['-${days} days']);
    return {for (final r in rows) (r['pt'] as String? ?? '?'): (r['s'] as num?)?.toDouble() ?? 0};
  }

  Future<List<Map<String, dynamic>>> salesVelocity() async {
    return await DBHelper.db.rawQuery(
        "SELECT p.id, p.name, p.stock, p.min_stock, COALESCE(SUM(i.qty),0) sold FROM products p LEFT JOIN transaction_items i ON i.product_id=p.id LEFT JOIN transactions t ON t.id=i.transaction_id AND t.status='ok' AND date(t.created_at) >= date('now','-30 days') GROUP BY p.id ORDER BY sold DESC");
  }

  // ---------------- Holds ----------------
  Future<int> saveHold(String label, List<CartItem> cart, String? promo, double discount) async {
    final items = cart.map((c) => {
          'pid': c.product.id, 'name': c.product.name, 'qty': c.qty,
          'price': c.manualPrice,
        }).toList();
    return await DBHelper.db.insert('holds', {
      'label': label,
      'items_json': jsonEncode(items),
      'promo': promo,
      'discount': discount,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> holds() async =>
      await DBHelper.db.query('holds', orderBy: 'created_at DESC');

  Future<void> deleteHold(int id) async =>
      await DBHelper.db.delete('holds', where: 'id=?', whereArgs: [id]);

  // ---------------- Kasbon ----------------
  Future<List<Kasbon>> kasbonList({String? status}) async {
    final rows = await DBHelper.db.query('kasbon',
        where: status == null ? null : 'status=?', whereArgs: status == null ? null : [status],
        orderBy: 'created_at DESC');
    return rows.map(Kasbon.fromMap).toList();
  }

  Future<List<Kasbon>> overdueKasbon() async {
    final rows = await DBHelper.db.rawQuery(
        "SELECT * FROM kasbon WHERE status='open' AND due_date IS NOT NULL AND due_date != '' AND date(due_date) < date('now')");
    return rows.map(Kasbon.fromMap).toList();
  }

  Future<void> payKasbon(int id, double amount, String user) async {
    final rows = await DBHelper.db.query('kasbon', where: 'id=?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return;
    final k = Kasbon.fromMap(rows.first);
    final paid = (k.paidAmount + amount).clamp(0, k.amount).toDouble();
    final status = paid >= k.amount ? 'paid' : 'partial';
    final now = DateTime.now().toIso8601String();
    await DBHelper.db.update('kasbon', {'paid_amount': paid, 'status': status}, where: 'id=?', whereArgs: [id]);
    await DBHelper.db.insert('kasbon_payments', {'kasbon_id': id, 'amount': amount, 'created_at': now});
    await logAudit('KASBON_PAY', '${k.name} bayar ${rp(amount)} (sisa ${rp(k.amount - paid)})', user: user);
    if (status == 'paid') {
      await pushNotif('kasbon', 'Kasbon lunas', '${k.name} telah melunasi ${rp(k.amount)}.');
    }
  }

  // ---------------- Customers ----------------
  Future<List<Customer>> customers({String query = ''}) async {
    final rows = await DBHelper.db.query('customers',
        where: query.isEmpty ? null : '(name LIKE ? OR phone LIKE ?)',
        whereArgs: query.isEmpty ? null : ['%$query%', '%$query%'],
        orderBy: 'total_spent DESC');
    return rows.map(Customer.fromMap).toList();
  }

  Future<int> saveCustomer(Customer c) async {
    if (c.id == null) return await DBHelper.db.insert('customers', c.toMap());
    await DBHelper.db.update('customers', c.toMap(), where: 'id=?', whereArgs: [c.id]);
    return c.id!;
  }

  Future<Customer?> customerByName(String name) async {
    final rows = await DBHelper.db.query('customers', where: 'name=? COLLATE NOCASE', whereArgs: [name], limit: 1);
    return rows.isEmpty ? null : Customer.fromMap(rows.first);
  }

  Future<List<Txn>> customerHistory(int customerId) async {
    final rows = await DBHelper.db.query('transactions',
        where: "customer_id=? AND status='ok'", whereArgs: [customerId], orderBy: 'created_at DESC', limit: 50);
    return rows.map(Txn.fromMap).toList();
  }

  // ---------------- Promos ----------------
  Future<List<Promo>> promos() async =>
      (await DBHelper.db.query('promos', orderBy: 'created_at DESC')).map(Promo.fromMap).toList();

  Future<int> savePromo(Promo p) async =>
      await DBHelper.db.insert('promos', p.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> togglePromo(int id, bool active) async =>
      await DBHelper.db.update('promos', {'active': active ? 1 : 0}, where: 'id=?', whereArgs: [id]);

  Future<void> deletePromo(int id) async =>
      await DBHelper.db.delete('promos', where: 'id=?', whereArgs: [id]);

  Future<Promo?> promoByCode(String code) async {
    final rows = await DBHelper.db.query('promos', where: 'code=? AND active=1', whereArgs: [code], limit: 1);
    return rows.isEmpty ? null : Promo.fromMap(rows.first);
  }

  // ---------------- Expenses ----------------
  Future<List<Expense>> expenses({String? category}) async {
    final rows = await DBHelper.db.query('expenses',
        where: category == null ? null : 'category=?', whereArgs: category == null ? null : [category],
        orderBy: 'created_at DESC', limit: 300);
    return rows.map(Expense.fromMap).toList();
  }

  Future<int> saveExpense(Expense e) async => await DBHelper.db.insert('expenses', e.toMap());

  Future<void> deleteExpense(int id) async =>
      await DBHelper.db.delete('expenses', where: 'id=?', whereArgs: [id]);

  Future<double> expenseTotal(String startKey, String endKey, {bool includePrivate = true}) async {
    final rows = await DBHelper.db.rawQuery(
        'SELECT SUM(amount) e FROM expenses WHERE date(created_at)>=? AND date(created_at)<=? ${includePrivate ? '' : 'AND is_private=0'}',
        [startKey, endKey]);
    return (rows.first['e'] as num?)?.toDouble() ?? 0;
  }

  Future<Map<String, double>> expenseByCategory(String startKey, String endKey) async {
    final rows = await DBHelper.db.rawQuery(
        'SELECT category, SUM(amount) s FROM expenses WHERE date(created_at)>=? AND date(created_at)<=? GROUP BY category',
        [startKey, endKey]);
    return {for (final r in rows) (r['category'] as String? ?? '?'): (r['s'] as num?)?.toDouble() ?? 0};
  }

  // ---------------- Audit log (who did what, when) ----------------
  Future<void> logAudit(String action, String detail, {String user = 'owner'}) async {
    await DBHelper.db.insert('audit_logs', {
      'user': user, 'action': action, 'detail': detail,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<AuditLog>> auditList({int limit = 200}) async {
    final rows = await DBHelper.db.query('audit_logs', orderBy: 'created_at DESC', limit: limit);
    return rows.map(AuditLog.fromMap).toList();
  }

  // ---------------- Notification center ----------------
  Future<void> pushNotif(String type, String title, String body) async {
    await DBHelper.db.insert('notifications', {
      'type': type, 'title': title, 'body': body, 'is_read': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
    await NotificationService.show(type, title, body);
  }

  Future<List<AppNotification>> notifList({int limit = 60, bool unreadOnly = false}) async {
    final rows = await DBHelper.db.query('notifications',
        where: unreadOnly ? 'is_read=0' : null,
        orderBy: 'created_at DESC', limit: limit);
    return rows.map(AppNotification.fromMap).toList();
  }

  Future<int> unreadCount() async {
    final rows = await DBHelper.db.rawQuery('SELECT COUNT(*) c FROM notifications WHERE is_read=0');
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<void> markAllRead() async =>
      await DBHelper.db.update('notifications', {'is_read': 1});

  Future<void> markRead(int id) async =>
      await DBHelper.db.update('notifications', {'is_read': 1}, where: 'id=?', whereArgs: [id]);
}
