import 'package:uuid/uuid.dart';

import '../database/database_helper.dart';

/// In-app real-time notification center (no external push service needed).
class NotificationService {
  static Future<void> push(String title, String body, String type) async {
    await DatabaseHelper.instance.insert('notifications', {
      'id': const Uuid().v4(),
      'title': title,
      'body': body,
      'type': type,
      'isRead': 0,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  /// Runs all stock / expiry / debt / supplier checks and stores alerts.
  /// Returns the number of NEW notifications created.
  static Future<int> runChecks() async {
    final DatabaseHelper db = DatabaseHelper.instance;
    final DateTime now = DateTime.now();
    int created = 0;

    // ---- Stock checks ----
    final List<Map<String, dynamic>> lowRows = await db.raw(
      "SELECT name, stock, minStock FROM products WHERE stock <= minStock AND stock > 0 ORDER BY stock ASC LIMIT 10");
    for (final Map<String, dynamic> r in lowRows) {
      final double stock = ((r['stock'] ?? 0) as num).toDouble();
      final String name = (r['name'] ?? '') as String;
      final bool critical = stock == 1;
      await push(
        critical ? 'SISA 1: $name' : 'Stok menipis: $name',
        critical
            ? 'Stok $name tersisa 1 pcs. Segera restock!'
            : 'Stok $name tersisa ${stock.toInt()} (min. ${(r['minStock'] ?? 5) as num})',
        'stock',
      );
      created++;
    }
    final List<Map<String, dynamic>> outRows = await db.raw(
      "SELECT name FROM products WHERE stock <= 0 LIMIT 10");
    for (final Map<String, dynamic> r in outRows) {
      await push('Stok habis: ${r['name']}', '${r['name']} sudah habis (0). Nonaktifkan sementara atau segera kulakan.', 'stock');
      created++;
    }

    // ---- Expiry checks ----
    final List<Map<String, dynamic>> expRows = await db.raw(
      "SELECT productName, expiryDate FROM products WHERE expiryDate != '' LIMIT 100");
    for (final Map<String, dynamic> r in expRows) {
      final DateTime? e = DateTime.tryParse((r['expiryDate'] ?? '') as String);
      if (e == null) continue;
      final int diff = e.difference(now).inDays;
      if (diff <= 7) {
        await push(
          diff < 0
              ? 'Kedaluwarsa: ${r['productName']}'
              : 'Mendekati kedaluwarsa: ${r['productName']}',
          diff < 0
              ? '${r['productName']} sudah kedaluwarsa (${e.day}/${e.month}/${e.year}).'
              : '${r['productName']} kedaluwarsa dalam $diff hari.',
          'expiry',
        );
        created++;
      }
    }

    // ---- Customer debts overdue ----
    final List<Map<String, dynamic>> debtRows = await db.raw(
      "SELECT customerName, totalAmount - paidAmount AS sisa, dueDate FROM debts WHERE status = 'active'");
    for (final Map<String, dynamic> r in debtRows) {
      final DateTime? due = DateTime.tryParse((r['dueDate'] ?? '') as String);
      if (due == null) continue;
      final int diff = due.difference(now).inDays;
      final double sisa = ((r['sisa'] ?? 0) as num).toDouble();
      if (diff < 0) {
        await push('Piutang lewat jatuh tempo: ${r['customerName']}',
            'Kasbon ${r['customerName']} lewat jatuh tempo ${-diff} hari. Sisa tagihan Rp${sisa.round()}.', 'debt');
        created++;
      } else if (diff <= 3) {
        await push('Kasbon mendekati jatuh tempo: ${r['customerName']}',
            'Kasbon ${r['customerName']} jatuh tempo dalam $diff hari. Sisa tagihan Rp${sisa.round()}.', 'debt');
        created++;
      }
    }

    // ---- Supplier debts near/over due ----
    final List<Map<String, dynamic>> poRows = await db.raw(
      "SELECT poNumber, supplierName, total - paidAmount AS sisa, dueDate FROM purchaseOrders WHERE paidAmount < total AND status != 'draft'");
    for (final Map<String, dynamic> r in poRows) {
      final DateTime? due = DateTime.tryParse((r['dueDate'] ?? '') as String);
      if (due == null) continue;
      final int diff = due.difference(now).inDays;
      final double sisa = ((r['sisa'] ?? 0) as num).toDouble();
      if (diff < 0) {
        await push('Utang supplier lewat tempo: ${r['supplierName']}',
            '${r['poNumber']} lewat jatuh tempo ${-diff} hari. Sisa Rp${sisa.round()}.', 'supplier');
        created++;
      } else if (diff <= 3) {
        await push('Tagihan supplier mendekati tempo: ${r['supplierName']}',
            '${r['poNumber']} jatuh tempo dalam $diff hari. Sisa Rp${sisa.round()}.', 'supplier');
        created++;
      }
    }

    // ---- Sync queue ----
    final List<Map<String, dynamic>> syncRows =
        await db.raw("SELECT COUNT(*) AS c FROM syncQueue WHERE syncedAt = ''");
    final int pending = (syncRows.first['c'] ?? 0) as int;
    if (pending > 0) {
      await push('Antrean sync menunggu',
          '$pending data menunggu disinkronkan. Hubungkan internet lalu buka Integrasi API > Sinkronkan.', 'sync');
      created++;
    }
    return created;
  }
}
