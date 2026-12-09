import 'dart:io' show Platform;

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Local SQLite database. Works on Android, iOS and all desktop platforms
/// (sqlite3 FFI). All primary data is stored on-device, fully offline.
class DBHelper {
  static Database? _db;

  /// Widget tests must set this to true: sqflite's ffi isolate-based factory
  /// communicates via port messages that FakeAsync cannot process. The
  /// no-isolate factory runs SQLite in the calling isolate instead
  /// (officially recommended for testWidgets). Production code never
  /// touches this flag.
  static bool ffiNoIsolate = false;

  static Future<void> init() async {
    // IMPORTANT: use the FFI factory ONLY on desktop platforms.
    // On Android/iOS the sqflite native implementation (bundled with the
    // sqflite plugin) must be used — forcing FFI on mobile crashed the app
    // before the first frame rendered (blank white screen), because the
    // sqlite3 shared library is not loadable that way on mobile devices.
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory =
          ffiNoIsolate ? databaseFactoryFfiNoIsolate : databaseFactoryFfi;
    }
    final dir = await sqflite.getDatabasesPath();
    _db = await sqflite.openDatabase(
      p.join(dir, 'kasirin.db'),
      version: 1,
      onCreate: _onCreate,
    );
  }

  static Database get db => _db!;

  /// Close and release the current connection (used by tests and backup
  /// restore). The next [init] call re-opens the database.
  static Future<void> close() async {
    final d = _db;
    _db = null;
    try {
      await d?.close();
    } catch (_) {}
  }

  static Future<void> _onCreate(Database db, int version) async {
    const tables = [
      '''CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)''',
      '''CREATE TABLE stores(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, address TEXT, phone TEXT, is_active INTEGER DEFAULT 0, created_at TEXT)''',
      '''CREATE TABLE categories(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT UNIQUE)''',
      '''CREATE TABLE products(id INTEGER PRIMARY KEY AUTOINCREMENT, barcode TEXT UNIQUE, name TEXT, category_id INTEGER, cost_price REAL, sell_price REAL, stock INTEGER, min_stock INTEGER DEFAULT 5, unit TEXT DEFAULT 'pcs', image_url TEXT, supplier_id INTEGER, is_consignment INTEGER DEFAULT 0, expiry_date TEXT, expiry_alert_days INTEGER DEFAULT 7, created_at TEXT, updated_at TEXT)''',
      '''CREATE TABLE price_changes(id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER, old_sell REAL, new_sell REAL, old_cost REAL, new_cost REAL, changed_at TEXT)''',
      '''CREATE TABLE customers(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, phone TEXT, points INTEGER DEFAULT 0, total_spent REAL DEFAULT 0, visit_count INTEGER DEFAULT 0, last_visit TEXT, created_at TEXT)''',
      '''CREATE TABLE transactions(id INTEGER PRIMARY KEY AUTOINCREMENT, invoice_no TEXT UNIQUE, store_id INTEGER, cashier TEXT, customer_id INTEGER, subtotal REAL, discount REAL, tax REAL, admin_fee REAL, total REAL, payment_type TEXT, paid REAL, change_amount REAL, qris_status TEXT, note TEXT, status TEXT DEFAULT 'ok', created_at TEXT)''',
      '''CREATE TABLE transaction_items(id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER, product_id INTEGER, name TEXT, qty INTEGER, price REAL, cost REAL, subtotal REAL)''',
      '''CREATE TABLE holds(id INTEGER PRIMARY KEY AUTOINCREMENT, label TEXT, items_json TEXT, promo TEXT, discount REAL, created_at TEXT)''',
      '''CREATE TABLE kasbon(id INTEGER PRIMARY KEY AUTOINCREMENT, transaction_id INTEGER, name TEXT, phone TEXT, amount REAL, paid_amount REAL, due_date TEXT, status TEXT DEFAULT 'open', created_at TEXT)''',
      '''CREATE TABLE kasbon_payments(id INTEGER PRIMARY KEY AUTOINCREMENT, kasbon_id INTEGER, amount REAL, created_at TEXT)''',
      '''CREATE TABLE promos(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT UNIQUE, name TEXT, type TEXT, value REAL, min_purchase REAL, active INTEGER DEFAULT 1, start_date TEXT, end_date TEXT, created_at TEXT)''',
      '''CREATE TABLE expenses(id INTEGER PRIMARY KEY AUTOINCREMENT, category TEXT, description TEXT, amount REAL, is_private INTEGER DEFAULT 0, created_at TEXT)''',
      '''CREATE TABLE suppliers(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, phone TEXT, address TEXT, term_days INTEGER DEFAULT 0, created_at TEXT)''',
      '''CREATE TABLE supplier_debts(id INTEGER PRIMARY KEY AUTOINCREMENT, supplier_id INTEGER, ref TEXT, amount REAL, paid_amount REAL, due_date TEXT, status TEXT DEFAULT 'open', created_at TEXT)''',
      '''CREATE TABLE purchase_orders(id INTEGER PRIMARY KEY AUTOINCREMENT, po_no TEXT, supplier_id INTEGER, status TEXT DEFAULT 'draft', total REAL, expected_at TEXT, created_at TEXT)''',
      '''CREATE TABLE po_items(id INTEGER PRIMARY KEY AUTOINCREMENT, po_id INTEGER, product_id INTEGER, name TEXT, qty INTEGER, qty_received INTEGER DEFAULT 0, cost REAL)''',
      '''CREATE TABLE stock_opnames(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT, status TEXT DEFAULT 'open', note TEXT, created_at TEXT, closed_at TEXT)''',
      '''CREATE TABLE stock_opname_items(id INTEGER PRIMARY KEY AUTOINCREMENT, opname_id INTEGER, product_id INTEGER, name TEXT, system_stock INTEGER, actual_stock INTEGER, diff INTEGER, reason TEXT)''',
      '''CREATE TABLE stock_movements(id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER, type TEXT, qty INTEGER, ref TEXT, created_at TEXT)''',
      '''CREATE TABLE audit_logs(id INTEGER PRIMARY KEY AUTOINCREMENT, user TEXT, action TEXT, detail TEXT, created_at TEXT)''',
      '''CREATE TABLE notifications(id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT, title TEXT, body TEXT, is_read INTEGER DEFAULT 0, created_at TEXT)''',
      '''CREATE TABLE daily_closings(id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT UNIQUE, revenue REAL, cash_total REAL, qris_total REAL, kasbon_total REAL, expense_total REAL, profit REAL, expected_cash REAL, counted_cash REAL, cash_diff REAL, note TEXT, created_at TEXT)''',
    ];
    for (final t in tables) {
      await db.execute(t);
    }
    await _seed(db);
  }

  static Future<void> _seed(Database db) async {
    final now = DateTime.now().toIso8601String();
    await db.insert('stores', {'name': 'Toko KASIRIN', 'address': '', 'phone': '', 'is_active': 1, 'created_at': now});
    final cats = ['Makanan', 'Minuman', 'Snack', 'Sembako', 'Lainnya'];
    for (final c in cats) {
      await db.insert('categories', {'name': c});
    }
    final settings = {
      'tax_percent': '0',
      'point_rate': '10000',
      'alert_sound': '1',
      'theme_mode': 'system',
      'paper_width': '58',
      'receipt_copies': '1',
      'receipt_footer': 'Terima kasih, sampai jumpa lagi!',
      'qris_provider': 'gapura',
      'qris_admin_fee': '0',
      'target_daily': '0',
      'target_weekly': '0',
      'target_monthly': '0',
    };
    for (final e in settings.entries) {
      await db.insert('settings', {'key': e.key, 'value': e.value});
    }
    // Sample demo products (delete or edit after first run).
    final demo = [
      {'barcode': '8998866200011', 'name': 'Indomie Goreng', 'category_id': 1, 'cost_price': 2800, 'sell_price': 3500, 'stock': 48, 'min_stock': 10, 'unit': 'pcs'},
      {'barcode': '8998866200012', 'name': 'Indomie Kari Ayam', 'category_id': 1, 'cost_price': 2800, 'sell_price': 3500, 'stock': 36, 'min_stock': 10, 'unit': 'pcs'},
      {'barcode': '8992775311011', 'name': 'Aqua 600ml', 'category_id': 2, 'cost_price': 2500, 'sell_price': 4000, 'stock': 24, 'min_stock': 12, 'unit': 'btl'},
      {'barcode': '8996001600148', 'name': 'Teh Pucuk 350ml', 'category_id': 2, 'cost_price': 2800, 'sell_price': 4000, 'stock': 20, 'min_stock': 12, 'unit': 'btl'},
      {'barcode': '8993175537018', 'name': 'Chitato Sapi Panggang', 'category_id': 3, 'cost_price': 7500, 'sell_price': 10000, 'stock': 15, 'min_stock': 5, 'unit': 'pcs'},
      {'barcode': '8992696403015', 'name': 'Beras Premium 5kg', 'category_id': 4, 'cost_price': 62000, 'sell_price': 72000, 'stock': 10, 'min_stock': 3, 'unit': 'sak'},
      {'barcode': '8998009011019', 'name': 'Gula Pasir 1kg', 'category_id': 4, 'cost_price': 14000, 'sell_price': 17000, 'stock': 12, 'min_stock': 5, 'unit': 'kg'},
      {'barcode': '', 'name': 'Korek Api Gas', 'category_id': 5, 'cost_price': 2000, 'sell_price': 3000, 'stock': 30, 'min_stock': 10, 'unit': 'pcs'},
    ];
    for (final d in demo) {
      await db.insert('products', {...d, 'created_at': now, 'updated_at': now});
    }
    await db.insert('promos', {'code': 'WELCOME5K', 'name': 'Diskon 5rb min 50rb', 'type': 'nominal', 'value': 5000, 'min_purchase': 50000, 'active': 1, 'created_at': now});
    await db.insert('suppliers', {'name': 'CV Grosir Sejahtera', 'phone': '081200000001', 'address': 'Pasar Induk Bogor', 'term_days': 14, 'created_at': now});
    await db.insert('audit_logs', {'user': 'system', 'action': 'DB_INIT', 'detail': 'Database created & seeded', 'created_at': now});
  }

  /// Wipe all data (used by backup restore).
  static Future<void> wipeAll() async {
    const tables = [
      'transaction_items', 'transactions', 'kasbon_payments', 'kasbon',
      'holds', 'promos', 'expenses', 'supplier_debts', 'po_items',
      'purchase_orders', 'stock_opname_items', 'stock_opnames',
      'stock_movements', 'price_changes', 'products', 'customers',
      'suppliers', 'audit_logs', 'notifications', 'daily_closings',
      'categories', 'stores', 'settings',
    ];
    final batch = db.batch();
    for (final t in tables) {
      batch.delete(t);
    }
    await batch.commit(noResult: true);
  }
}
