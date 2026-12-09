import '../core/utils.dart';
import '../data/database.dart';
import '../data/models.dart';

/// Command Center global search across products, customers, invoices,
/// transactions and suppliers — one field, everything.
class GlobalSearch {
  static Future<Map<String, List<dynamic>>> search(String q) async {
    final result = <String, List<dynamic>>{
      'products': <Product>[],
      'customers': <Customer>[],
      'invoices': <Txn>[],
      'suppliers': <Map<String, dynamic>>[],
    };
    if (q.trim().isEmpty) return result;
    final db = DBHelper.db;
    final like = '%$q%';

    result['products'] = (await db.query('products',
            where: 'name LIKE ? OR barcode LIKE ?', whereArgs: [like, '$q%'], limit: 8))
        .map(Product.fromMap)
        .toList();

    result['customers'] = (await db.query('customers',
            where: 'name LIKE ? OR phone LIKE ?', whereArgs: [like, like], limit: 6))
        .map(Customer.fromMap)
        .toList();

    result['invoices'] = (await db.query('transactions',
            where: 'invoice_no LIKE ? AND status=?', whereArgs: ['$q%', 'ok'], limit: 6))
        .map(Txn.fromMap)
        .toList();

    final supplierRows = await db.query('suppliers', where: 'name LIKE ?', whereArgs: [like], limit: 6);
    result['suppliers'] = supplierRows.toList();

    // Numeric queries also try to find amount matches on invoices.
    if (isNumeric(q)) {
      final amount = double.tryParse(q);
      if (amount != null && result['invoices']!.isEmpty) {
        final rows = await db.rawQuery(
            "SELECT * FROM transactions WHERE status='ok' AND total BETWEEN ? AND ? ORDER BY created_at DESC LIMIT 6",
            [amount * 0.995, amount * 1.005]);
        result['invoices'] = rows.map(Txn.fromMap).toList();
      }
    }
    return result;
  }
}
