import 'dart:convert';

import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../core/utils.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../data/repo.dart';

/// Extended repository: suppliers, debts, purchase orders, stock opname,
/// consignment, daily closings, AI data queries and fraud scan.
extension RExt on R {
  Map<String, dynamic> decodeHoldItems(String json) => jsonDecode(json) as Map<String, dynamic>;
  // ---------------- Suppliers ----------------
  Future<List<Supplier>> suppliers() async =>
      (await DBHelper.db.query('suppliers', orderBy: 'name')).map(Supplier.fromMap).toList();

  Future<int> saveSupplier(Supplier s) async {
    if (s.id == null) return await DBHelper.db.insert('suppliers', s.toMap());
    await DBHelper.db.update('suppliers', s.toMap(), where: 'id=?', whereArgs: [s.id]);
    return s.id!;
  }

  Future<void> deleteSupplier(int id) async =>
      await DBHelper.db.delete('suppliers', where: 'id=?', whereArgs: [id]);

  /// Cross-supplier price comparison for one product name.
  /// Returns rows: supplier, cost, cheapest flag, diff vs cheapest (%).
  Future<List<Map<String, dynamic>>> comparePrices(String productName) async {
    final rows = await DBHelper.db.rawQuery(
        "SELECT s.id sid, s.name sname, s.term_days, p.cost_price, p.name pname "
        "FROM products p JOIN suppliers s ON s.id=p.supplier_id "
        "WHERE p.name LIKE ? AND p.cost_price > 0 ORDER BY p.cost_price ASC",
        ['%$productName%']);
    if (rows.isEmpty) return rows;
    final cheapest = (rows.first['cost_price'] as num).toDouble();
    for (final r in rows) {
      final c = (r['cost_price'] as num).toDouble();
      r['diff'] = c - cheapest;
      r['diff_pct'] = cheapest > 0 ? ((c - cheapest) / cheapest * 100) : 0;
      r['cheapest'] = (c <= cheapest) ? 1 : 0;
    }
    return rows;
  }

  // ---------------- Supplier debts (piutang/hutang supplier) ----------------
  Future<List<Map<String, dynamic>>> supplierDebts({int? supplierId, String? status}) async {
    final where = <String>[];
    final args = <dynamic>[];
    if (supplierId != null) {
      where.add('d.supplier_id=?');
      args.add(supplierId);
    }
    if (status != null) {
      where.add('d.status=?');
      args.add(status);
    }
    return await DBHelper.db.rawQuery(
        "SELECT d.*, s.name sname FROM supplier_debts d LEFT JOIN suppliers s ON s.id=d.supplier_id "
        "${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'} "
        "ORDER BY d.due_date ASC",
        args);
  }

  Future<int> addSupplierDebt(SupplierDebt d) async =>
      await DBHelper.db.insert('supplier_debts', d.toMap());

  Future<void> paySupplierDebt(int id, double amount, {String user = 'owner'}) async {
    final rows = await DBHelper.db.query('supplier_debts', where: 'id=?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return;
    final d = SupplierDebt.fromMap(rows.first);
    final paid = (d.paidAmount + amount).clamp(0, d.amount).toDouble();
    await DBHelper.db.update('supplier_debts', {'paid_amount': paid, 'status': paid >= d.amount ? 'paid' : 'partial'},
        where: 'id=?', whereArgs: [id]);
    await logAudit('SUPPLIER_DEBT_PAY', '${d.ref} bayar ${rp(amount)}', user: user);
  }

  Future<List<Map<String, dynamic>>> overdueSupplierDebts() async {
    return await DBHelper.db.rawQuery(
        "SELECT d.*, s.name sname FROM supplier_debts d LEFT JOIN suppliers s ON s.id=d.supplier_id "
        "WHERE d.status != 'paid' AND d.due_date IS NOT NULL AND d.due_date != '' "
        "AND date(d.due_date) <= date('now','+3 days') ORDER BY d.due_date");
  }

  // ---------------- Purchase Orders (draft -> dipesan -> sebagian -> selesai) ----------------
  Future<int> createPO({
    required int supplierId,
    required List<PoItem> items,
    String? expectedAt,
    String user = 'owner',
  }) async {
    final poNo = genCode('PO');
    final total = items.fold<double>(0, (s, e) => s + e.qty * e.cost);
    final poId = await DBHelper.db.insert('purchase_orders', {
      'po_no': poNo, 'supplier_id': supplierId, 'status': 'draft',
      'total': total, 'expected_at': expectedAt, 'created_at': DateTime.now().toIso8601String(),
    });
    final batch = DBHelper.db.batch();
    for (final it in items) {
      batch.insert('po_items', {...it.toMap(), 'po_id': poId});
    }
    await batch.commit(noResult: true);
    await logAudit('PO_CREATE', '$poNo ${rp(total)}', user: user);
    return poId;
  }

  Future<List<PurchaseOrder>> poList({String? status}) async {
    final rows = await DBHelper.db.query('purchase_orders',
        where: status == null ? null : 'status=?', whereArgs: status == null ? null : [status],
        orderBy: 'created_at DESC');
    return rows.map(PurchaseOrder.fromMap).toList();
  }

  Future<List<PoItem>> poItems(int poId) async =>
      (await DBHelper.db.query('po_items', where: 'po_id=?', whereArgs: [poId])).map(PoItem.fromMap).toList();

  Future<void> updatePOStatus(int poId, String status, {String user = 'owner'}) async {
    await DBHelper.db.update('purchase_orders', {'status': status}, where: 'id=?', whereArgs: [poId]);
    final rows = await DBHelper.db.query('purchase_orders', where: 'id=?', whereArgs: [poId], limit: 1);
    await logAudit('PO_STATUS', '${rows.first['po_no']} -> $status', user: user);
  }

  /// Receive goods (partial or full). Adds stock + movements and, when the
  /// supplier uses credit terms, records an automatic supplier debt.
  Future<String> receivePO({
    required int poId,
    required Map<int, int> received, // productId -> qty received this step
    required String user,
  }) async {
    final rows = await DBHelper.db.query('purchase_orders', where: 'id=?', whereArgs: [poId], limit: 1);
    if (rows.isEmpty) return 'PO tidak ditemukan';
    final po = PurchaseOrder.fromMap(rows.first);
    final items = await poItems(poId);
    double receivedValue = 0;
    bool allFull = true;
    final now = DateTime.now().toIso8601String();
    for (final it in items) {
      final recv = received[it.productId] ?? 0;
      if (recv > 0) {
        receivedValue += recv * it.cost;
        await DBHelper.db.update('po_items', {'qty_received': it.qtyReceived + recv},
            where: 'id=?', whereArgs: [it.id]);
        if (it.productId != null) {
          await adjustStock(it.productId!, recv, 'in', 'PO-${po.poNo}');
        }
      }
      if (it.qtyReceived + recv < it.qty) allFull = false;
    }
    await updatePOStatus(poId, allFull ? 'selesai' : 'sebagian', user: user);
    // Credit purchase -> auto debt with due date based on supplier term.
    if (receivedValue > 0) {
      final sup = (await DBHelper.db.query('suppliers', where: 'id=?', whereArgs: [po.supplierId], limit: 1));
      final term = sup.isEmpty ? 0 : (sup.first['term_days'] as int?) ?? 0;
      if (term > 0) {
        final due = DateTime.now().add(Duration(days: term));
        await addSupplierDebt(SupplierDebt(
          supplierId: po.supplierId, ref: 'PO-${po.poNo}', amount: receivedValue,
          dueDate: dateKey(due),
        ));
        await pushNotif('supplier_debt', 'Hutang supplier baru',
            'PO ${po.poNo}: ${rp(receivedValue)} jatuh tempo ${fmtDate(due)}.');
      }
    }
    await logAudit('PO_RECEIVE', '${po.poNo} diterima ${rp(receivedValue)}', user: user);
    return allFull ? 'PO ${po.poNo} selesai diterima' : 'PO ${po.poNo} diterima sebagian';
  }

  // ---------------- Stock Opname ----------------
  Future<int> createOpname({String note = '', String user = 'owner'}) async {
    final code = genCode('OPN');
    final id = await DBHelper.db.insert('stock_opnames', {
      'code': code, 'status': 'open', 'note': note, 'created_at': DateTime.now().toIso8601String(),
    });
    await logAudit('OPNAME_START', code, user: user);
    return id;
  }

  Future<List<Opname>> opnameList() async =>
      (await DBHelper.db.query('stock_opnames', orderBy: 'created_at DESC')).map(Opname.fromMap).toList();

  Future<List<OpnameItem>> opnameItems(int opnameId) async =>
      (await DBHelper.db.query('stock_opname_items', where: 'opname_id=?', whereArgs: [opnameId]))
          .map(OpnameItem.fromMap)
          .toList();

  Future<void> addOpnameItem(int opnameId, Product p, int actual, String reason) async {
    await DBHelper.db.insert('stock_opname_items', {
      'opname_id': opnameId, 'product_id': p.id, 'name': p.name,
      'system_stock': p.stock, 'actual_stock': actual, 'diff': actual - p.stock,
      'reason': reason,
    });
  }

  /// Finalize: applies diffs to product stock, records movements, closes.
  Future<String> finalizeOpname(int opnameId, {String user = 'owner'}) async {
    final items = await opnameItems(opnameId);
    for (final it in items) {
      if (it.diff != 0 && it.productId != null) {
        final p = await productById(it.productId!);
        if (p != null) {
          await DBHelper.db.update('products', {'stock': it.actualStock, 'updated_at': DateTime.now().toIso8601String()},
              where: 'id=?', whereArgs: [it.productId]);
          await DBHelper.db.insert('stock_movements', {
            'product_id': it.productId, 'type': 'opname', 'qty': it.diff,
            'ref': 'OPN#$opnameId ${it.reason}', 'created_at': DateTime.now().toIso8601String(),
          });
        }
      }
    }
    await DBHelper.db.update('stock_opnames', {'status': 'closed', 'closed_at': DateTime.now().toIso8601String()},
        where: 'id=?', whereArgs: [opnameId]);
    await logAudit('OPNAME_CLOSE', 'Opname #$opnameId (${items.length} item)', user: user);
    return 'Opname selesai: ${items.length} item disesuaikan';
  }

  // ---------------- Consignment (Konsinyasi) ----------------
  /// Goods stored by suppliers in our shop. Stock stays flagged
  /// is_consignment; payable = value of consignment goods sold, minus
  /// amounts already settled to that supplier.
  Future<List<Map<String, dynamic>>> consignmentStock() async {
    return await DBHelper.db.rawQuery(
        "SELECT p.*, s.name sname FROM products p LEFT JOIN suppliers s ON s.id=p.supplier_id "
        "WHERE p.is_consignment=1 ORDER BY s.name, p.name");
  }

  Future<Map<String, double>> consignmentPayable() async {
    final sold = await DBHelper.db.rawQuery(
        "SELECT p.supplier_id sid, SUM(i.qty * i.cost) val FROM transaction_items i "
        "JOIN transactions t ON t.id=i.transaction_id AND t.status='ok' "
        "JOIN products p ON p.id=i.product_id WHERE p.is_consignment=1 GROUP BY sid");
    final settled = await DBHelper.db.rawQuery(
        "SELECT supplier_id sid, SUM(paid_amount) val FROM supplier_debts WHERE ref LIKE 'KONS-%' GROUP BY sid");
    final map = <String, double>{};
    for (final r in sold) {
      map['${r['sid']}'] = (r['val'] as num?)?.toDouble() ?? 0;
    }
    for (final r in settled) {
      final sid = '${r['sid']}';
      map[sid] = (map[sid] ?? 0) - ((r['val'] as num?)?.toDouble() ?? 0);
    }
    return map;
  }

  /// Settle consignment payable for a supplier (records a settlement debt row).
  Future<void> settleConsignment(int supplierId, double amount, {String user = 'owner'}) async {
    await addSupplierDebt(SupplierDebt(
      supplierId: supplierId,
      ref: 'KONS-SETTLE-$supplierId-${dateKey(DateTime.now())}',
      amount: amount, paidAmount: amount, status: 'paid',
    ));
    await logAudit('KONS_SETTLE', 'Supplier #$supplierId ${rp(amount)}', user: user);
  }

  // ---------------- Daily closing / tutup buku ----------------
  Future<Map<String, dynamic>> computeClosing(String dateKeyStr) async {
    final stats = await statsRange(dateKeyStr, dateKeyStr);
    final expectedCash = (stats['cash'] ?? 0) - (stats['expense'] ?? 0);
    return {
      'date': dateKeyStr,
      'revenue': stats['revenue'] ?? 0,
      'cash': stats['cash'] ?? 0,
      'qris': stats['qris'] ?? 0,
      'kasbon': stats['kasbon'] ?? 0,
      'expense': stats['expense'] ?? 0,
      'profit': stats['profit'] ?? 0,
      'count': stats['count'] ?? 0,
      'expected_cash': expectedCash,
    };
  }

  Future<void> saveClosing(Map<String, dynamic> c, double countedCash, String note, {String user = 'owner'}) async {
    final expected = (c['expected_cash'] as num?)?.toDouble() ?? 0;
    await DBHelper.db.insert('daily_closings', {
      'date': c['date'], 'revenue': c['revenue'], 'cash_total': c['cash'],
      'qris_total': c['qris'], 'kasbon_total': c['kasbon'],
      'expense_total': c['expense'], 'profit': c['profit'],
      'expected_cash': expected, 'counted_cash': countedCash,
      'cash_diff': countedCash - expected, 'note': note,
      'created_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await logAudit('CLOSING', 'Tutup buku ${c['date']}: selisih ${rp(countedCash - expected)}', user: user);
  }

  Future<List<Map<String, dynamic>>> closingsList({int limit = 30}) async =>
      await DBHelper.db.query('daily_closings', orderBy: 'date DESC', limit: limit);

  /// Automatic general ledger: journal of cash/QRIS/kasbon/expense entries.
  Future<List<Map<String, dynamic>>> ledger(String dateKeyStr) async {
    final out = <Map<String, dynamic>>[];
    final txns = await DBHelper.db.rawQuery(
        "SELECT * FROM transactions WHERE status='ok' AND date(created_at)=? ORDER BY created_at", [dateKeyStr]);
    for (final t in txns) {
      final total = (t['total'] as num?)?.toDouble() ?? 0;
      final pt = t['payment_type'] as String? ?? '';
      out.add({
        'time': (t['created_at'] as String).substring(11, 16),
        'desc': 'Penjualan ${t['invoice_no']}',
        'debit': pt == 'kasbon' ? 'Piutang Kasbon' : 'Kas / Bank',
        'credit': 'Pendapatan Penjualan',
        'amount': total,
      });
      if (pt == 'qris' || pt == 'campuran') {
        final fee = (t['admin_fee'] as num?)?.toDouble() ?? 0;
        if (fee > 0) {
          out.add({
            'time': (t['created_at'] as String).substring(11, 16),
            'desc': 'Biaya admin QRIS ${t['invoice_no']}',
            'debit': 'Beban Admin QRIS', 'credit': 'Kas / Bank', 'amount': fee,
          });
        }
      }
    }
    final exp = await DBHelper.db.rawQuery(
        "SELECT * FROM expenses WHERE date(created_at)=? ORDER BY created_at", [dateKeyStr]);
    for (final e in exp) {
      out.add({
        'time': (e['created_at'] as String).substring(11, 16),
        'desc': 'Pengeluaran: ${e['description']} (${e['category']}${(e['is_private'] as int? ?? 0) == 1 ? ', pribadi' : ''})',
        'debit': 'Beban ${e['category']}', 'credit': 'Kas', 'amount': (e['amount'] as num?)?.toDouble() ?? 0,
      });
    }
    return out;
  }

  // ---------------- AI / fraud / forecast support ----------------
  Future<List<Map<String, dynamic>>> fraudScan({String user = 'owner'}) async {
    final findings = <Map<String, dynamic>>[];
    final voids = await DBHelper.db.rawQuery(
        "SELECT COUNT(*) c, SUM(total) v FROM transactions WHERE status='void' AND date(created_at) >= date('now','-7 days')");
    final voidCount = (voids.first['c'] as int?) ?? 0;
    if (voidCount >= 3) {
      findings.add({
        'level': 'HIGH', 'title': 'Banyak transaksi dibatalkan',
        'detail': '$voidCount transaksi di-void dalam 7 hari terakhir (nilai ${rp((voids.first['v'] as num?)?.toDouble() ?? 0)}).',
        'advice': 'Periksa audit log: siapa yang void, apakah ada pola kasir tertentu.',
      });
    }
    final bigDiscount = await DBHelper.db.rawQuery(
        "SELECT COUNT(*) c FROM transactions WHERE status='ok' AND discount > total * 0.3 AND date(created_at) >= date('now','-7 days')");
    if (((bigDiscount.first['c'] as int?) ?? 0) > 0) {
      findings.add({
        'level': 'MEDIUM', 'title': 'Diskon tidak wajar',
        'detail': '${bigDiscount.first['c']} transaksi dengan diskon >30% dalam 7 hari.',
        'advice': 'Cek invoice terkait dan batasi hak diskon kasir.',
      });
    }
    const qKasbon = "SELECT name, SUM(amount) v, COUNT(*) c FROM kasbon WHERE status='open' AND date(created_at) >= date('now','-7 days') GROUP BY name ORDER BY v DESC LIMIT 1";
    final topKasbon = await DBHelper.db.rawQuery(qKasbon);
    if (topKasbon.isNotEmpty && ((topKasbon.first['v'] as num?)?.toDouble() ?? 0) > 500000) {
      findings.add({
        'level': 'MEDIUM', 'title': 'Kasbon menumpuk',
        'detail': '${topKasbon.first['name']} memiliki kasbon baru ${rp((topKasbon.first['v'] as num?)?.toDouble() ?? 0)} minggu ini.',
        'advice': 'Tetapkan batas maksimal kasbon per orang.',
      });
    }
    final negStock = await DBHelper.db.rawQuery('SELECT COUNT(*) c FROM products WHERE stock < 0');
    if (((negStock.first['c'] as int?) ?? 0) > 0) {
      findings.add({
        'level': 'HIGH', 'title': 'Stok minus terdeteksi',
        'detail': '${negStock.first['c']} produk dengan stok minus (kemungkinan pencatatan tidak konsisten).',
        'advice': 'Jalankan Stock Opname untuk mengoreksi stok.',
      });
    }
    await logAudit('AI_FRAUD_SCAN', '${findings.length} temuan', user: user);
    return findings;
  }

  /// Smart restock forecast: sales velocity -> days-to-stockout -> order qty.
  Future<List<Map<String, dynamic>>> restockForecast() async {
    final rows = await salesVelocity();
    final out = <Map<String, dynamic>>[];
    for (final r in rows) {
      final sold30 = (r['sold'] as num?)?.toDouble() ?? 0;
      final stock = (r['stock'] as int?) ?? 0;
      final minS = (r['min_stock'] as int?) ?? 5;
      final velocity = sold30 / 30; // units per day
      if (velocity <= 0) continue;
      final daysLeft = velocity > 0 ? stock / velocity : 999;
      if (daysLeft <= 14 || stock <= minS) {
        out.add({
          'id': r['id'], 'name': r['name'], 'stock': stock, 'velocity': velocity,
          'days_left': daysLeft,
          'suggested_qty': (velocity * 14 + minS - stock).ceil().clamp(1, 999),
        });
      }
    }
    out.sort((a, b) => (a['days_left'] as double).compareTo(b['days_left'] as double));
    return out.take(20).toList();
  }

  /// Compact snapshot of the store for Gemini AI context.
  Future<Map<String, dynamic>> aiSnapshot() async {
    final today = dateKey(DateTime.now());
    final monthStart = dateKey(DateTime.now().subtract(const Duration(days: 30)));
    return {
      'today': await statsRange(today, today),
      'last30': await statsRange(monthStart, today),
      'top_products': (await topProducts(30, limit: 5)),
      'payment_mix': await paymentMix(30),
      'low_stock': (await lowStock()).map((p) => {'name': p.name, 'stock': p.stock}).toList(),
      'kasbon_open': (await kasbonList(status: 'open')).length,
      'product_count': await productCount(),
      'stock_value': await stockValue(),
    };
  }

  // ---------------- Export helpers ----------------
  Future<String> exportLedgerCsv(String dateKeyStr) async {
    final rows = await ledger(dateKeyStr);
    final buf = StringBuffer('jam;deskripsi;debit;kredit;jumlah\n');
    for (final r in rows) {
      buf.writeln('${r['time']};${r['desc']};${r['debit']};${r['credit']};${r['amount']}');
    }
    return buf.toString();
  }
}
