import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../constants/app_constants.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../utils/formatters.dart';

/// Local-first SQLite storage. On Android/iOS it uses the platform sqflite;
/// on Windows/Linux/macOS it uses sqflite_common_ffi (pure local file).
/// The whole database lives inside the device memory/storage of the owner.
class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _db;
  static String? _dbPath;

  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<String> get dbPath async {
    if (_dbPath != null) return _dbPath!;
    final Directory dir = await getApplicationSupportDirectory();
    _dbPath = p.join(dir.path, 'kasirin.db');
    return _dbPath!;
  }

  Future<Database> _open() async {
    if (!kIsWebMobileCheck && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final String path = await dbPath;
    return openDatabase(path, version: 1, onCreate: _onCreate, onOpen: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    });
  }

  bool get kIsWebMobileCheck => false;

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Future<void> deleteDatabaseFile() async {
    await close();
    final String path = await dbPath;
    final File f = File(path);
    if (await f.exists()) await f.delete();
  }

  Future<void> _onCreate(Database db, int version) async {
    final List<String> statements = [
      '''CREATE TABLE branches(id TEXT PRIMARY KEY, name TEXT, address TEXT, phone TEXT, isDefault INTEGER, createdAt TEXT)''',
      '''CREATE TABLE users(id TEXT PRIMARY KEY, name TEXT, role TEXT, pinHash TEXT, pattern TEXT, biometricEnabled INTEGER, createdAt TEXT)''',
      '''CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)''',
      '''CREATE TABLE products(id TEXT PRIMARY KEY, barcode TEXT, name TEXT, category TEXT, unit TEXT, capitalPrice REAL, sellPrice REAL, stock REAL, minStock REAL, imagePath TEXT, imageUrl TEXT, expiryDate TEXT, isConsignment INTEGER, supplierId TEXT, supplierName TEXT, branchId TEXT, notes TEXT, createdAt TEXT, updatedAt TEXT)''',
      '''CREATE TABLE masterProducts(barcode TEXT PRIMARY KEY, name TEXT, category TEXT, imageUrl TEXT)''',
      '''CREATE TABLE priceHistory(id TEXT PRIMARY KEY, productId TEXT, productName TEXT, oldCapital REAL, newCapital REAL, oldSell REAL, newSell REAL, userName TEXT, changedAt TEXT)''',
      '''CREATE TABLE suppliers(id TEXT PRIMARY KEY, name TEXT, contact TEXT, phone TEXT, address TEXT, notes TEXT, createdAt TEXT)''',
      '''CREATE TABLE supplierPrices(id TEXT PRIMARY KEY, supplierId TEXT, supplierName TEXT, productId TEXT, productName TEXT, price REAL, updatedAt TEXT)''',
      '''CREATE TABLE purchaseOrders(id TEXT PRIMARY KEY, poNumber TEXT, supplierId TEXT, supplierName TEXT, status TEXT, total REAL, paidAmount REAL, dueDate TEXT, note TEXT, branchId TEXT, createdAt TEXT)''',
      '''CREATE TABLE purchaseOrderItems(id TEXT PRIMARY KEY, poId TEXT, productId TEXT, productName TEXT, qty REAL, receivedQty REAL, unitCost REAL)''',
      '''CREATE TABLE transactions(id TEXT PRIMARY KEY, invoiceNo TEXT, cashierId TEXT, cashierName TEXT, subtotal REAL, discount REAL, voucherCode TEXT, voucherAmount REAL, ppnPercent REAL, ppnAmount REAL, adminFee REAL, total REAL, paymentMethod TEXT, paidAmount REAL, changeAmount REAL, cashPortion REAL, qrisPortion REAL, customerId TEXT, customerName TEXT, pointsEarned INTEGER, status TEXT, capitalTotal REAL, branchId TEXT, note TEXT, synced INTEGER, createdAt TEXT)''',
      '''CREATE TABLE transactionItems(id TEXT PRIMARY KEY, transactionId TEXT, productId TEXT, productName TEXT, qty REAL, unitPrice REAL, capitalPrice REAL, discount REAL, subtotal REAL, isConsignment INTEGER)''',
      '''CREATE TABLE heldTransactions(id TEXT PRIMARY KEY, label TEXT, cashierName TEXT, itemsJson TEXT, createdAt TEXT)''',
      '''CREATE TABLE customers(id TEXT PRIMARY KEY, name TEXT, phone TEXT, address TEXT, points INTEGER, totalSpent REAL, purchaseCount INTEGER, preferences TEXT, lastPurchaseAt TEXT, createdAt TEXT)''',
      '''CREATE TABLE debts(id TEXT PRIMARY KEY, customerName TEXT, transactionId TEXT, totalAmount REAL, paidAmount REAL, dueDate TEXT, status TEXT, note TEXT, createdAt TEXT)''',
      '''CREATE TABLE debtPayments(id TEXT PRIMARY KEY, debtId TEXT, amount REAL, method TEXT, userName TEXT, paidAt TEXT)''',
      '''CREATE TABLE expenses(id TEXT PRIMARY KEY, category TEXT, description TEXT, amount REAL, wallet TEXT, userName TEXT, branchId TEXT, createdAt TEXT)''',
      '''CREATE TABLE promos(id TEXT PRIMARY KEY, code TEXT, type TEXT, value REAL, minPurchase REAL, maxDiscount REAL, activeFrom TEXT, activeUntil TEXT, isActive INTEGER, usageLimit INTEGER, usedCount INTEGER, description TEXT, createdAt TEXT)''',
      '''CREATE TABLE consignmentDues(id TEXT PRIMARY KEY, supplierId TEXT, supplierName TEXT, productId TEXT, productName TEXT, qty REAL, costPrice REAL, status TEXT, settledAt TEXT, transactionId TEXT, createdAt TEXT)''',
      '''CREATE TABLE auditLogs(id TEXT PRIMARY KEY, userName TEXT, role TEXT, action TEXT, detail TEXT, createdAt TEXT)''',
      '''CREATE TABLE notifications(id TEXT PRIMARY KEY, title TEXT, body TEXT, type TEXT, isRead INTEGER, createdAt TEXT)''',
      '''CREATE TABLE ledgerEntries(id TEXT PRIMARY KEY, date TEXT, refType TEXT, refId TEXT, account TEXT, description TEXT, debit REAL, credit REAL, branchId TEXT, createdAt TEXT)''',
      '''CREATE TABLE cashReconciliations(id TEXT PRIMARY KEY, date TEXT, systemCash REAL, physicalCash REAL, difference REAL, note TEXT, userName TEXT, createdAt TEXT)''',
      '''CREATE TABLE wallets(id TEXT PRIMARY KEY, name TEXT, type TEXT, balance REAL, updatedAt TEXT)''',
      '''CREATE TABLE targets(id TEXT PRIMARY KEY, period TEXT, amount REAL, createdAt TEXT)''',
      '''CREATE TABLE syncQueue(id TEXT PRIMARY KEY, entity TEXT, payload TEXT, createdAt TEXT, syncedAt TEXT)''',
      '''CREATE TABLE batches(id TEXT PRIMARY KEY, productId TEXT, productName TEXT, batchCode TEXT, expiryDate TEXT, qty REAL, createdAt TEXT)''',
      '''CREATE TABLE aiMessages(id TEXT PRIMARY KEY, role TEXT, content TEXT, chartSpec TEXT, createdAt TEXT)''',
      '''CREATE INDEX idx_tx_created ON transactions(createdAt)''',
      '''CREATE INDEX idx_items_tx ON transactionItems(transactionId)''',
      '''CREATE INDEX idx_products_barcode ON products(barcode)''',
    ];
    for (final String s in statements) {
      await db.execute(s);
    }
    await _seed(db);
  }

  // ---------- Generic helpers ----------
  Future<List<Map<String, dynamic>>> query(String table,
          {String? where, List<Object?>? whereArgs, String? orderBy,
          int? limit, String? groupBy}) async =>
      (await database).query(table,
          where: where, whereArgs: whereArgs, orderBy: orderBy,
          limit: limit, groupBy: groupBy);

  Future<String> insert(String table, Map<String, dynamic> map) async {
    await (await database).insert(table, map,
        conflictAlgorithm: ConflictAlgorithm.replace);
    return map['id'] as String? ?? '';
  }

  Future<int> update(String table, Map<String, dynamic> map, String id) async =>
      (await database).update(table, map, where: 'id = ?', whereArgs: [id]);

  Future<int> delete(String table, String id) async =>
      (await database).delete(table, where: 'id = ?', whereArgs: [id]);

  Future<int> rawUpdate(String sql, [List<Object?>? args]) async =>
      (await database).rawUpdate(sql, args);

  Future<List<Map<String, dynamic>>> raw(String sql,
          [List<Object?>? args]) async =>
      (await database).rawQuery(sql, args);

  // ---------- Seed data ----------
  Future<void> _seed(Database db) async {
    final String now = DateTime.now().toIso8601String();
    final String branchId = 'br-1';

    await db.insert('branches', {
      'id': branchId,
      'name': 'Toko Utama',
      'address': 'Jl. Pendidikan No. 2, Bogor',
      'phone': '0812-0000-0001',
      'isDefault': 1,
      'createdAt': now,
    });

    await db.insert('users', {
      'id': 'user-owner',
      'name': 'Pemilik Toko',
      'role': AppConstants.roleOwner,
      'pinHash': AuthService.hashPin(AppConstants.defaultOwnerPin),
      'pattern': AppConstants.defaultOwnerPattern,
      'biometricEnabled': 1,
      'createdAt': now,
    });
    await db.insert('users', {
      'id': 'user-cashier',
      'name': 'Kasir 1',
      'role': AppConstants.roleCashier,
      'pinHash': AuthService.hashPin(AppConstants.defaultCashierPin),
      'pattern': AppConstants.defaultCashierPattern,
      'biometricEnabled': 1,
      'createdAt': now,
    });

    final Map<String, String> settings = {
      'storeName': 'Warung KASIRIN Demo',
      'storeAddress': 'Jl. Pendidikan No. 2, Bogor, Jawa Barat',
      'storePhone': '0812-0000-0001',
      'receiptFooter': 'Terimakasih atas kunjungan anda!',
      'ppnPercent': '0',
      'paperSize': '58',
      'copies': '1',
      'printerMac': '',
      'printerName': '',
      'soundAlert': '1',
      'autoLock': '1',
      'autoBackup': '1',
      'geminiKey': '',
      'geminiModel': 'gemini-2.0-flash',
      'syncEndpoint': '',
      'lastClosedDate': '',
      'cashDrawerInit': '200000',
      'trxSeq': '0',
      'themeMode': 'system',
      'gw_gapura': '{"enabled":false,"merchantId":"","apiKey":"","baseUrl":"https://api.gapura.id","adminFee":0}',
      'gw_midtrans': '{"enabled":false,"merchantId":"","apiKey":"","baseUrl":"https://api.sandbox.midtrans.com","adminFee":0}',
      'gw_orderkuota': '{"enabled":false,"merchantId":"","apiKey":"","baseUrl":"https://orderkuota.com/api","adminFee":0}',
    };
    for (final MapEntry<String, String> e in settings.entries) {
      await db.insert('settings', {'key': e.key, 'value': e.value});
    }

    for (final MapEntry<String, List<double>> w in {
      'Kas Toko': <double>[200000],
      'Bank / QRIS': <double>[0],
      'Dompet Pribadi': <double>[0],
    }.entries) {
      await db.insert('wallets', {
        'id': 'wallet-${w.key.toLowerCase().replaceAll(' ', '-').replaceAll('/', '')}',
        'name': w.key,
        'type': w.key == 'Dompet Pribadi' ? 'personal' : 'store',
        'balance': w.value.first,
        'updatedAt': now,
      });
    }

    for (final MapEntry<String, double> t in {
      'daily': 500000.0,
      'weekly': 3000000.0,
      'monthly': 12000000.0,
    }.entries) {
      await db.insert('targets', {
        'id': 'target-${t.key}',
        'period': t.key,
        'amount': t.value,
        'createdAt': now,
      });
    }

    // Shared master catalog (fallback before Open Food Facts lookup).
    final List<List<String>> master = [
      ['8998866200012', 'Indomie Goreng', 'Makanan'],
      ['8992770000617', 'Aqua 600ml', 'Minuman'],
      ['8998009011010', 'Teh Pucuk Harum 350ml', 'Minuman'],
      ['8993175537018', 'Kopi Kapal Api Special Mix', 'Minuman'],
      ['8992388101017', 'Rinso Anti Noda 770g', 'Kebutuhan Rumah'],
    ];
    for (final List<String> m in master) {
      await db.insert('masterProducts', {
        'barcode': m[0], 'name': m[1], 'category': m[2], 'imageUrl': '',
      });
    }

    // Suppliers
    final List<Map<String, String>> suppliers = [
      {'id': 'sup-1', 'name': 'CV Sumber Pangan', 'contact': 'Budi', 'phone': '0812-1111-2222', 'address': 'Pasar Anyar, Bogor'},
      {'id': 'sup-2', 'name': 'Toko Grosir Sejahtera', 'contact': 'Sari', 'phone': '0813-3333-4444', 'address': 'Jl. Raya Cibinong'},
      {'id': 'sup-3', 'name': 'UD Makmur Jaya', 'contact': 'Pak Dadang', 'phone': '0857-5555-6666', 'address': 'Cibubur'},
    ];
    for (final Map<String, String> s in suppliers) {
      await db.insert('suppliers', {...s, 'notes': '', 'createdAt': now});
    }

    // Products
    String dt(int days) =>
        DateTime.now().add(Duration(days: days)).toIso8601String().substring(0, 10);
    final List<List<dynamic>> products = [
      ['prd-1', '8998866200012', 'Indomie Goreng', 'Makanan', 'pcs', 2800, 3500, 48, 10, '', 0],
      ['prd-2', '8992770000617', 'Aqua 600ml', 'Minuman', 'pcs', 2500, 3000, 36, 12, '', 0],
      ['prd-3', '8998009011010', 'Teh Pucuk Harum 350ml', 'Minuman', 'pcs', 3000, 4000, 24, 8, '', 0],
      ['prd-4', '8993175537018', 'Kopi Kapal Api Special Mix', 'Minuman', 'pcs', 1200, 1500, 60, 15, '', 0],
      ['prd-5', '2000000000013', 'Gudang Garam Surya 12', 'Rokok', 'pack', 26500, 28000, 10, 5, '', 0],
      ['prd-6', '2000000000020', 'Sampoerna Mild 16', 'Rokok', 'pack', 30500, 32500, 8, 5, '', 0],
      ['prd-7', '2000000000037', 'Beras Pandan Wangi 5kg', 'Sembako', 'sak', 62000, 68000, 12, 4, '', 0],
      ['prd-8', '2000000000044', 'Minyak Goreng Sania 1L', 'Sembako', 'pcs', 16500, 18000, 15, 5, '', 0],
      ['prd-9', '2000000000051', 'Gula Pasir 1kg', 'Sembako', 'kg', 15500, 17000, 9, 3, '', 0],
      ['prd-10', '2000000000068', 'Telur Ayam', 'Sembako', 'kg', 26000, 28500, 7, 3, '', 0],
      ['prd-11', '2000000000075', 'Roti Tawar', 'Makanan', 'pcs', 14000, 16500, 6, 2, dt(5), 0],
      ['prd-12', '2000000000082', 'Susu UHT Ultra 1L', 'Minuman', 'pcs', 17500, 19500, 1, 6, dt(30), 0],
      ['prd-13', '2000000000099', 'Sabun Lifebuoy', 'Kebutuhan Rumah', 'pcs', 3800, 5000, 20, 5, '', 0],
      ['prd-14', '2000000000105', 'Taro Net Seaweed 68g', 'Makanan', 'pcs', 7000, 9000, 12, 4, '', 1],
    ];
    for (final List<dynamic> p in products) {
      await db.insert('products', {
        'id': p[0], 'barcode': p[1], 'name': p[2], 'category': p[3], 'unit': p[4],
        'capitalPrice': p[5], 'sellPrice': p[6], 'stock': p[7], 'minStock': p[8],
        'imagePath': p[9], 'imageUrl': '', 'expiryDate': p[10] is String ? p[10] : '',
        'isConsignment': p[11],
        'supplierId': p[11] == 1 ? 'sup-3' : (p[0] == 'prd-1' || p[0] == 'prd-2' ? 'sup-1' : 'sup-2'),
        'supplierName': p[11] == 1 ? 'UD Makmur Jaya' : (p[0] == 'prd-1' || p[0] == 'prd-2' ? 'CV Sumber Pangan' : 'Toko Grosir Sejahtera'),
        'branchId': branchId, 'notes': '', 'createdAt': now, 'updatedAt': now,
      });
    }

    // Supplier price comparison data
    final List<List<dynamic>> sp = [
      ['sp-1', 'sup-1', 'CV Sumber Pangan', 'prd-1', 'Indomie Goreng', 2800],
      ['sp-2', 'sup-2', 'Toko Grosir Sejahtera', 'prd-1', 'Indomie Goreng', 2750],
      ['sp-3', 'sup-3', 'UD Makmur Jaya', 'prd-1', 'Indomie Goreng', 2850],
      ['sp-4', 'sup-1', 'CV Sumber Pangan', 'prd-2', 'Aqua 600ml', 2500],
      ['sp-5', 'sup-2', 'Toko Grosir Sejahtera', 'prd-2', 'Aqua 600ml', 2450],
      ['sp-6', 'sup-3', 'UD Makmur Jaya', 'prd-2', 'Aqua 600ml', 2600],
      ['sp-7', 'sup-1', 'CV Sumber Pangan', 'prd-8', 'Minyak Goreng Sania 1L', 16500],
      ['sp-8', 'sup-3', 'UD Makmur Jaya', 'prd-8', 'Minyak Goreng Sania 1L', 16200],
    ];
    for (final List<dynamic> s in sp) {
      await db.insert('supplierPrices', {
        'id': s[0], 'supplierId': s[1], 'supplierName': s[2],
        'productId': s[3], 'productName': s[4], 'price': s[5], 'updatedAt': now,
      });
    }

    // Customers
    final List<List<dynamic>> customers = [
      ['cus-1', 'Budi Santoso', '0812-9000-1111', '', 24, 245000, 12, 'Minuman'],
      ['cus-2', 'Siti Aminah', '0813-9000-2222', '', 15, 158000, 7, 'Sembako'],
      ['cus-3', 'Rina Marlina', '0857-9000-3333', '', 8, 92000, 4, 'Makanan'],
    ];
    for (final List<dynamic> c in customers) {
      await db.insert('customers', {
        'id': c[0], 'name': c[1], 'phone': c[2], 'address': c[3],
        'points': c[4], 'totalSpent': c[5], 'purchaseCount': c[6],
        'preferences': c[7], 'lastPurchaseAt': now, 'createdAt': now,
      });
    }

    // Sample promo/voucher
    await db.insert('promos', {
      'id': 'promo-1', 'code': 'GRISISANTAI', 'type': 'nominal', 'value': 2000,
      'minPurchase': 20000, 'maxDiscount': 0,
      'activeFrom': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
      'activeUntil': DateTime.now().add(const Duration(days: 30)).toIso8601String(),
      'isActive': 1, 'usageLimit': 0, 'usedCount': 0,
      'description': 'Diskon Rp2.000 min. belanja Rp20.000', 'createdAt': now,
    });
    await db.insert('promos', {
      'id': 'promo-2', 'code': 'PROMO5', 'type': 'percent', 'value': 5,
      'minPurchase': 50000, 'maxDiscount': 10000,
      'activeFrom': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
      'activeUntil': DateTime.now().add(const Duration(days: 60)).toIso8601String(),
      'isActive': 1, 'usageLimit': 100, 'usedCount': 0,
      'description': 'Diskon 5% max Rp10.000 min. belanja Rp50.000', 'createdAt': now,
    });

    // One sample expense so reports are not empty
    await db.insert('expenses', {
      'id': 'exp-1', 'category': 'Plastik/Kemasan', 'description': 'Belanja plastik & kardus',
      'amount': 20000, 'wallet': 'Kas Toko', 'userName': 'Pemilik Toko',
      'branchId': branchId, 'createdAt': now,
    });

    // One sample kasbon (debt) that is overdue to demonstrate reminders
    await db.insert('debts', {
      'id': 'debt-1', 'customerName': 'Rina Marlina', 'transactionId': '',
      'totalAmount': 45000, 'paidAmount': 15000,
      'dueDate': DateTime.now().subtract(const Duration(days: 2)).toIso8601String(),
      'status': 'active', 'note': 'Contoh kasbon (jatuh tempo)', 'createdAt': now,
    });

    // Audit + welcome notification
    await db.insert('auditLogs', {
      'id': 'log-1', 'userName': 'Sistem', 'role': 'system',
      'action': 'INIT', 'detail': 'Database KASIRIN dibuat dengan data demo',
      'createdAt': now,
    });
    await db.insert('notifications', {
      'id': 'notif-1', 'title': 'Selamat datang di KASIRIN',
      'body': 'Database lokal SQLite siap. PIN default: Pemilik 123456, Kasir 111111. Segera ganti di menu Keamanan.',
      'type': 'info', 'isRead': 0, 'createdAt': now,
    });
  }
}

