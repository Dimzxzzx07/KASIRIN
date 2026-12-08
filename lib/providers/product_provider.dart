import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/audit_service.dart';
import 'branch_provider.dart';
import 'auth_provider.dart';

class CartLine {
  final Product product;
  double qty;
  double lineDiscount;
  CartLine({required this.product, this.qty = 1, this.lineDiscount = 0});

  double get subtotal => (product.sellPrice * qty) - lineDiscount;
}

/// Product master data: CRUD, multi-criteria search, price history,
/// stock opname, expiry batches, barcode cache from Open Food Facts.
class ProductProvider extends ChangeNotifier {
  List<Product> _products = <Product>[];
  List<Product> _filtered = <Product>[];
  String _search = '';
  String _category = 'Semua';
  List<PriceChange> _priceHistory = <PriceChange>[];
  List<ProductBatch> _batches = <ProductBatch>[];

  List<Product> get products => _products;
  List<Product> get filtered => _filtered;
  String get search => _search;
  String get category => _category;
  List<PriceChange> get priceHistory => _priceHistory;
  List<ProductBatch> get batches => _batches;

  Future<void> reload({String branchId = ''}) async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
      branchId.isEmpty
          ? 'SELECT * FROM products ORDER BY name ASC'
          : "SELECT * FROM products WHERE branchId = ? OR branchId = '' ORDER BY name ASC",
      branchId.isEmpty ? null : [branchId],
    );
    _products = rows.map((Map<String, dynamic> m) => Product.fromMap(m)).toList();
    _applyFilter();
    notifyListeners();
  }

  void setSearch(String v, {String branchId = ''}) {
    _search = v;
    _applyFilter();
    notifyListeners();
  }

  void setCategory(String c, {String branchId = ''}) {
    _category = c;
    _applyFilter();
    notifyListeners();
  }

  void _applyFilter() {
    final String q = _search.toLowerCase().trim();
    _filtered = _products.where((Product p) {
      if (_category != 'Semua' && p.category != _category) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.barcode.contains(q) ||
          p.category.toLowerCase().contains(q) ||
          p.notes.toLowerCase().contains(q);
    }).toList();
  }

  /// Find a product by exact barcode (internal SQLite first).
  Product? byBarcode(String barcode) {
    for (final Product p in _products) {
      if (p.barcode == barcode) return p;
    }
    return null;
  }

  Product? byId(String id) {
    for (final Product p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<Product?> lookupMaster(String barcode) async {
    final Product? existing = byBarcode(barcode);
    if (existing != null) return existing;
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
        .raw('SELECT * FROM masterProducts WHERE barcode = ?', [barcode]);
    if (rows.isEmpty) return null;
    final MasterProduct m = MasterProduct.fromMap(rows.first);
    return Product(
      id: '',
      barcode: m.barcode,
      name: m.name,
      category: m.category,
      createdAt: DateTime.now().toIso8601String(),
      updatedAt: DateTime.now().toIso8601String(),
    );
  }

  Future<void> addProduct(Product p, {required String userName, required String role}) async {
    await DatabaseHelper.instance.insert('products', p.toMap());
    await AuditService.log('PRODUCT_ADD', '${p.name} (${p.category}) stok ${p.stock}',
        userName: userName, role: role);
    await reload();
  }

  Future<void> updateProduct(Product old, Map<String, dynamic> patch,
      {required String userName, required String role}) async {
    final Product updated = old.copyWith({...patch, 'updatedAt': DateTime.now().toIso8601String()});
    await DatabaseHelper.instance.update('products', updated.toMap(), updated.id);

    final bool capitalChanged = patch.containsKey('capitalPrice') &&
        (patch['capitalPrice'] as num? ?? old.capitalPrice) != old.capitalPrice;
    final bool sellChanged = patch.containsKey('sellPrice') &&
        (patch['sellPrice'] as num? ?? old.sellPrice) != old.sellPrice;
    if (capitalChanged || sellChanged) {
      await DatabaseHelper.instance.insert('priceHistory', PriceChange(
        id: const Uuid().v4(),
        productId: old.id,
        productName: old.name,
        oldCapital: old.capitalPrice,
        newCapital: updated.capitalPrice,
        oldSell: old.sellPrice,
        newSell: updated.sellPrice,
        userName: userName,
        changedAt: DateTime.now().toIso8601String(),
      ).toMap());
      await AuditService.log(
          'PRICE_CHANGE',
          '${old.name}: modal ${old.capitalPrice} -> ${updated.capitalPrice}, jual ${old.sellPrice} -> ${updated.sellPrice}',
          userName: userName, role: role);
    } else {
      await AuditService.log('PRODUCT_EDIT', '${old.name} diperbarui',
          userName: userName, role: role);
    }
    await reload();
  }

  Future<void> deleteProduct(Product p, {required String userName, required String role}) async {
    await DatabaseHelper.instance.delete('products', p.id);
    await AuditService.log('PRODUCT_DELETE', '${p.name} dihapus',
        userName: userName, role: role);
    await reload();
  }

  /// Stock opname / manual adjustment with reason (audited).
  Future<void> adjustStock(Product p, double newStock, String reason,
      {required String userName, required String role}) async {
    final double diff = newStock - p.stock;
    await DatabaseHelper.instance.rawUpdate(
      'UPDATE products SET stock = ?, updatedAt = ? WHERE id = ?',
      [newStock, DateTime.now().toIso8601String(), p.id]);
    await DatabaseHelper.instance.insert('auditLogs', AuditLog(
      id: const Uuid().v4(),
      userName: userName,
      role: role,
      action: 'STOCK_ADJUST',
      detail: '${p.name}: ${p.stock} -> $newStock (${diff > 0 ? '+' : ''}$diff) alasan: $reason',
      createdAt: DateTime.now().toIso8601String(),
    ).toMap());
    await reload();
  }

  /// Cache an Open Food Facts lookup into the shared master data table so
  /// future scans resolve locally (offline) without hitting the API again.
  static Future<void> cacheMaster(String barcode, String name, String category,
      String imageUrl) async {
    await DatabaseHelper.instance.rawUpdate(
      'INSERT OR REPLACE INTO masterProducts(barcode, name, category, imageUrl) VALUES(?, ?, ?, ?)',
      [barcode, name, category, imageUrl]);
  }

  Future<void> loadPriceHistory(String productId) async {
    _priceHistory = (await DatabaseHelper.instance.query('priceHistory',
            where: 'productId = ?', whereArgs: [productId],
            orderBy: 'changedAt DESC', limit: 100))
        .map((Map<String, dynamic> m) => PriceChange.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<void> loadBatches(String? productId) async {
    _batches = (productId == null
            ? await DatabaseHelper.instance.query('batches', orderBy: 'expiryDate ASC', limit: 200)
            : await DatabaseHelper.instance.query('batches',
                where: 'productId = ?', whereArgs: [productId],
                orderBy: 'expiryDate ASC'))
        .map((Map<String, dynamic> m) => ProductBatch.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<void> addBatch(ProductBatch b) async {
    await DatabaseHelper.instance.insert('batches', b.toMap());
    await loadBatches(b.productId);
  }

  Future<void> deleteBatch(ProductBatch b) async {
    await DatabaseHelper.instance.delete('batches', b.id);
    await loadBatches(b.productId);
  }

  /// Decrements stock after a sale; returns true when the product hit
  /// the "sisa 1" critical state (used by the sound alarm).
  Future<bool> decrementStock(String productId, double qty) async {
    final Product? p = byId(productId);
    if (p == null) return false;
    final double newStock = (p.stock - qty).clamp(0, 1 << 31).toDouble();
    await DatabaseHelper.instance.rawUpdate(
      'UPDATE products SET stock = ?, updatedAt = ? WHERE id = ?',
      [newStock, DateTime.now().toIso8601String(), productId]);
    return newStock == 1;
  }

  int get lowStockCount => _products.where((Product p) => p.isLow || p.isOut).length;
  List<Product> get lowStockProducts =>
      _products.where((Product p) => p.isLow || p.isOut).toList()
        ..sort((Product a, Product b) => a.stock.compareTo(b.stock));
  double get stockValue =>
      _products.fold<double>(0, (double s, Product p) => s + p.capitalPrice * p.stock);
}
