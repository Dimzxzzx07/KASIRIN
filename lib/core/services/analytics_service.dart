import '../database/database_helper.dart';
import '../utils/formatters.dart';

/// Central analytics engine: aggregates SQLite data for the Command Center,
/// reports, close-store summary, AI context, stock prediction and fraud heuristics.
class AnalyticsService {
  static DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime dayEnd(DateTime d) =>
      DateTime(d.year, d.month, d.day, 23, 59, 59);

  static Future<Map<String, dynamic>> todayStats({String branchId = ''}) async {
    final String start = dayStart(DateTime.now()).toIso8601String();
    final String end = dayEnd(DateTime.now()).toIso8601String();
    final String branchFilter =
        branchId.isEmpty ? '' : 'AND branchId = ?';
    final List<Object?> args = [start, end, if (branchId.isNotEmpty) branchId];

    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
      "SELECT "
      "COUNT(*) AS count, "
      "COALESCE(SUM(CASE WHEN status != 'void' THEN total ELSE 0 END), 0) AS omzet, "
      "COALESCE(SUM(CASE WHEN status != 'void' THEN total - capitalTotal - adminFee ELSE 0 END), 0) AS profit, "
      "COALESCE(SUM(CASE WHEN paymentMethod = 'Tunai' AND status != 'void' THEN total ELSE 0 END), 0) AS cash, "
      "COALESCE(SUM(CASE WHEN paymentMethod = 'QRIS' AND status != 'void' THEN total ELSE 0 END), 0) AS qris, "
      "COALESCE(SUM(CASE WHEN paymentMethod = 'Split (Tunai + QRIS)' AND status != 'void' THEN total ELSE 0 END), 0) AS split, "
      "COALESCE(SUM(CASE WHEN paymentMethod = 'Kasbon' AND status != 'void' THEN total ELSE 0 END), 0) AS debt, "
      "COALESCE(SUM(CASE WHEN status = 'void' THEN 1 ELSE 0 END), 0) AS voidCount "
      "FROM transactions WHERE createdAt >= ? AND createdAt <= ? $branchFilter",
      args,
    );
    final List<Map<String, dynamic>> exp = await DatabaseHelper.instance.raw(
      "SELECT COALESCE(SUM(amount), 0) AS amount FROM expenses WHERE createdAt >= ? AND createdAt <= ? $branchFilter",
      [start, end, if (branchId.isNotEmpty) branchId],
    );

    return {
      'count': (rows.first['count'] ?? 0) as int,
      'omzet': (rows.first['omzet'] ?? 0) as num,
      'profit': (rows.first['profit'] ?? 0) as num,
      'cash': (rows.first['cash'] ?? 0) as num,
      'qris': (rows.first['qris'] ?? 0) as num,
      'split': (rows.first['split'] ?? 0) as num,
      'debt': (rows.first['debt'] ?? 0) as num,
      'voidCount': (rows.first['voidCount'] ?? 0) as int,
      'expenses': (exp.first['amount'] ?? 0) as num,
    };
  }

  static Future<double> expensesBetween(DateTime a, DateTime b,
      {String branchId = ''}) async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
      'SELECT COALESCE(SUM(amount), 0) AS amount FROM expenses WHERE createdAt >= ? AND createdAt <= ?',
      [a.toIso8601String(), b.toIso8601String()],
    );
    return ((rows.first['amount'] ?? 0) as num).toDouble();
  }

  /// Daily omzet/profit series for the last [days] days.
  static Future<List<Map<String, dynamic>>> dailySeries(int days,
      {String branchId = ''}) async {
    final List<Map<String, dynamic>> out = [];
    for (int i = days - 1; i >= 0; i--) {
      final DateTime d = DateTime.now().subtract(Duration(days: i));
      final DateTime s = dayStart(d);
      final DateTime e = dayEnd(d);
      final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
        "SELECT COALESCE(SUM(CASE WHEN status != 'void' THEN total ELSE 0 END), 0) AS omzet, "
        "COALESCE(SUM(CASE WHEN status != 'void' THEN total - capitalTotal - adminFee ELSE 0 END), 0) AS profit, "
        "COUNT(*) AS count FROM transactions WHERE createdAt >= ? AND createdAt <= ?",
        [s.toIso8601String(), e.toIso8601String()],
      );
      final List<Map<String, dynamic>> exp = await DatabaseHelper.instance.raw(
        'SELECT COALESCE(SUM(amount), 0) AS amount FROM expenses WHERE createdAt >= ? AND createdAt <= ?',
        [s.toIso8601String(), e.toIso8601String()],
      );
      out.add({
        'date': s,
        'label': Fmt.shortDate(s),
        'omzet': ((rows.first['omzet'] ?? 0) as num).toDouble(),
        'profit': ((rows.first['profit'] ?? 0) as num).toDouble(),
        'count': (rows.first['count'] ?? 0) as int,
        'expenses': ((exp.first['amount'] ?? 0) as num).toDouble(),
      });
    }
    return out;
  }

  static Future<List<Map<String, dynamic>>> topProducts(int days, int limit,
      {String branchId = ''}) async {
    final DateTime s = dayStart(DateTime.now().subtract(Duration(days: days)));
    return DatabaseHelper.instance.raw(
      'SELECT ti.productName AS name, SUM(ti.qty) AS qty, SUM(ti.subtotal) AS revenue, '
      'SUM(ti.subtotal - ti.capitalPrice * ti.qty) AS profit '
      'FROM transactionItems ti JOIN transactions t ON t.id = ti.transactionId '
      "WHERE t.createdAt >= ? AND t.status != 'void' GROUP BY ti.productName "
      'ORDER BY qty DESC LIMIT $limit',
      [s.toIso8601String()],
    );
  }

  static Future<List<Map<String, dynamic>>> categoryMix(int days) async {
    final DateTime s = dayStart(DateTime.now().subtract(Duration(days: days)));
    return DatabaseHelper.instance.raw(
      'SELECT p.category AS category, SUM(ti.subtotal) AS revenue '
      'FROM transactionItems ti JOIN transactions t ON t.id = ti.transactionId '
      'LEFT JOIN products p ON p.id = ti.productId '
      "WHERE t.createdAt >= ? AND t.status != 'void' GROUP BY p.category "
      'ORDER BY revenue DESC',
      [s.toIso8601String()],
    );
  }

  static Future<List<Map<String, dynamic>>> paymentMix(int days) async {
    final DateTime s = dayStart(DateTime.now().subtract(Duration(days: days)));
    return DatabaseHelper.instance.raw(
      "SELECT paymentMethod AS method, SUM(total) AS amount, COUNT(*) AS count "
      "FROM transactions WHERE createdAt >= ? AND status != 'void' "
      'GROUP BY paymentMethod ORDER BY amount DESC',
      [s.toIso8601String()],
    );
  }

  static Future<List<Map<String, dynamic>>> lowStock({int limit = 20}) =>
      DatabaseHelper.instance.raw(
        'SELECT * FROM products WHERE stock <= minStock ORDER BY stock ASC LIMIT $limit');

  static Future<List<Map<String, dynamic>>> expiringSoon({int days = 7}) {
    final DateTime until = DateTime.now().add(Duration(days: days));
    return DatabaseHelper.instance.raw(
      "SELECT * FROM products WHERE expiryDate != '' AND expiryDate <= ? ORDER BY expiryDate ASC LIMIT 30",
      [until.toIso8601String()],
    );
  }

  /// Smart stock prediction: velocity-based days-to-stockout per product.
  static Future<List<Map<String, dynamic>>> stockPredictions() async {
    final DateTime s =
        dayStart(DateTime.now().subtract(const Duration(days: 14)));
    final List<Map<String, dynamic>> sold = await DatabaseHelper.instance.raw(
      'SELECT productId, SUM(qty) AS sold FROM transactionItems ti '
      'JOIN transactions t ON t.id = ti.transactionId '
      "WHERE t.createdAt >= ? AND t.status != 'void' GROUP BY productId",
      [s.toIso8601String()],
    );
    final Map<String, num> velocity = {
      for (final Map<String, dynamic> r in sold)
        (r['productId'] ?? '') as String: ((r['sold'] ?? 0) as num) / 14.0,
    };
    final List<Map<String, dynamic>> products = await DatabaseHelper.instance
        .raw('SELECT id, name, stock, minStock FROM products');
    final List<Map<String, dynamic>> out = [];
    for (final Map<String, dynamic> p in products) {
      final String id = (p['id'] ?? '') as String;
      final double stock = ((p['stock'] ?? 0) as num).toDouble();
      final double v = (velocity[id] ?? 0).toDouble();
      if (v <= 0) continue;
      final double daysLeft = stock / v;
      out.add({
        'id': id,
        'name': (p['name'] ?? '') as String,
        'stock': stock,
        'velocity': v,
        'daysLeft': daysLeft,
        'status': daysLeft < 3 ? 'kritis' : (daysLeft < 7 ? 'perhatian' : 'aman'),
        'suggestion': (v * 14 - stock).ceil(),
      });
    }
    out.sort((Map<String, dynamic> a, Map<String, dynamic> b) =>
        ((a['daysLeft'] ?? 99) as num).compareTo((b['daysLeft'] ?? 99) as num));
    return out;
  }

  /// Anti-fraud heuristics over recent activity.
  static Future<List<Map<String, dynamic>>> fraudSignals() async {
    final List<Map<String, dynamic>> signals = [];
    final DateTime s7 =
        dayStart(DateTime.now().subtract(const Duration(days: 7)));

    // 1) Repeated voids by the same cashier
    final List<Map<String, dynamic>> voids = await DatabaseHelper.instance.raw(
      "SELECT cashierName, COUNT(*) AS c FROM transactions WHERE status = 'void' "
      'AND createdAt >= ? GROUP BY cashierName HAVING c >= 2',
      [s7.toIso8601String()],
    );
    for (final Map<String, dynamic> r in voids) {
      signals.add({
        'severity': 'tinggi',
        'title': 'Pembatalan transaksi berulang',
        'detail': '${r['cashierName']} membatalkan ${(r['c'] ?? 0) as int} transaksi dalam 7 hari terakhir.',
      });
    }

    // 2) Cash reconciliation differences
    final List<Map<String, dynamic>> diffs = await DatabaseHelper.instance.raw(
      "SELECT date, difference FROM cashReconciliations WHERE ABS(difference) >= 20000 AND date >= ? ORDER BY date DESC",
      [s7.toIso8601String().substring(0, 10)],
    );
    for (final Map<String, dynamic> r in diffs) {
      signals.add({
        'severity': 'tinggi',
        'title': 'Selisih kas terdeteksi',
        'detail': 'Rekonsiliasi ${r['date']} selisih Rp${((r['difference'] ?? 0) as num).round()}.',
      });
    }

    // 3) Large manual discounts
    final List<Map<String, dynamic>> discounts = await DatabaseHelper.instance.raw(
      "SELECT invoiceNo, cashierName, subtotal, discount FROM transactions WHERE discount > subtotal * 0.3 AND createdAt >= ? AND status != 'void'",
      [s7.toIso8601String()],
    );
    for (final Map<String, dynamic> r in discounts) {
      signals.add({
        'severity': 'sedang',
        'title': 'Diskon besar tidak wajar',
        'detail': 'Invoice ${r['invoiceNo']} (${r['cashierName']}) diskon Rp${((r['discount'] ?? 0) as num).round()} dari subtotal Rp${((r['subtotal'] ?? 0) as num).round()}.',
      });
    }

    // 4) Frequent stock adjustments in a short window (possible shrinkage)
    final List<Map<String, dynamic>> adjusts = await DatabaseHelper.instance.raw(
      "SELECT userName, COUNT(*) AS c FROM auditLogs WHERE action = 'STOCK_ADJUST' AND createdAt >= ? GROUP BY userName HAVING c >= 5",
      [s7.toIso8601String()],
    );
    for (final Map<String, dynamic> r in adjusts) {
      signals.add({
        'severity': 'sedang',
        'title': 'Penyesuaian stok berulang',
        'detail': '${r['userName']} melakukan ${(r['c'] ?? 0) as int} penyesuaian stok dalam 7 hari terakhir.',
      });
    }

    // 5) Transactions at unusual hours
    final List<Map<String, dynamic>> night = await DatabaseHelper.instance.raw(
      "SELECT cashierName, COUNT(*) AS c FROM transactions WHERE "
      "CAST(strftime('%H', createdAt) AS INT) >= 23 OR CAST(strftime('%H', createdAt) AS INT) < 5",
    );
    if (night.isNotEmpty && ((night.first['c'] ?? 0) as int) >= 1) {
      signals.add({
        'severity': 'rendah',
        'title': 'Transaksi di luar jam operasional',
        'detail': '${night.first['c']} transaksi terjadi antara jam 23.00-05.00.',
      });
    }
    return signals;
  }

  /// Compact JSON-style context for the Gemini AI (grounded on real data).
  static Future<Map<String, dynamic>> buildAiContext() async {
    final Map<String, dynamic> today = await todayStats();
    final List<Map<String, dynamic>> series = await dailySeries(14);
    final List<Map<String, dynamic>> top = await topProducts(30, 8);
    final List<Map<String, dynamic>> mix = await categoryMix(30);
    final List<Map<String, dynamic>> pay = await paymentMix(30);
    final List<Map<String, dynamic>> low = await lowStock(limit: 8);
    final List<Map<String, dynamic>> expiring = await expiringSoon(days: 10);
    final List<Map<String, dynamic>> preds = await stockPredictions();
    final List<Map<String, dynamic>> debts = await DatabaseHelper.instance.raw(
      "SELECT customerName, totalAmount - paidAmount AS sisa FROM debts WHERE status = 'active' LIMIT 5");
    final List<Map<String, dynamic>> targets =
        await DatabaseHelper.instance.raw('SELECT * FROM targets');
    final List<Map<String, dynamic>> branches =
        await DatabaseHelper.instance.raw('SELECT name FROM branches');
    final List<Map<String, dynamic>> customers = await DatabaseHelper.instance.raw(
      'SELECT name, points, totalSpent FROM customers ORDER BY totalSpent DESC LIMIT 5');

    return {
      'store': {
        'today': today,
        'last14Days': series
            .map((Map<String, dynamic> r) => {
                  'date': Fmt.shortDate(r['date'] as DateTime),
                  'omzet': (r['omzet'] as num).round(),
                  'profit': (r['profit'] as num).round(),
                  'expenses': (r['expenses'] as num).round(),
                })
            .toList(),
        'topProducts30d': top
            .map((Map<String, dynamic> r) => {
                  'name': r['name'],
                  'qty': (r['qty'] ?? 0) as num,
                  'revenue': (r['revenue'] ?? 0) as num,
                })
            .toList(),
        'categoryMix30d': mix,
        'paymentMix30d': pay,
        'lowStock': low
            .map((Map<String, dynamic> r) => {
                  'name': r['name'],
                  'stock': r['stock'],
                  'minStock': r['minStock'],
                })
            .toList(),
        'expiringSoon': expiring
            .map((Map<String, dynamic> r) => {
                  'name': r['name'],
                  'expiryDate': r['expiryDate'],
                })
            .toList(),
        'stockPredictions': preds.take(6).toList(),
        'activeDebts': debts,
        'targets': targets,
        'branches': branches.map((Map<String, dynamic> b) => b['name']).toList(),
        'topCustomers': customers,
      },
    };
  }

  /// Cash drawer balance from the ledger (Kas Toko account).
  static Future<double> systemCashBalance() async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
      "SELECT COALESCE(SUM(debit) - SUM(credit), 0) AS bal FROM ledgerEntries WHERE account = 'Kas Toko'");
    return ((rows.first['bal'] ?? 0) as num).toDouble();
  }

  /// Close-store daily summary (owner only).
  static Future<Map<String, dynamic>> closeStoreSummary() async {
    final Map<String, dynamic> t = await todayStats();
    final double systemCash = await systemCashBalance();
    return {
      ...t,
      'systemCash': systemCash,
      'closedAt': DateTime.now().toIso8601String(),
    };
  }
}
