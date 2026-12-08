import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/audit_service.dart';
import '../core/services/ledger_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/sync_service.dart';
import '../core/utils/formatters.dart';
import 'auth_provider.dart';
import 'branch_provider.dart';
import 'product_provider.dart';

/// Suppliers, inter-supplier price comparison, purchase orders
/// (draft -> ordered -> partial -> done) and consignment settlements.
class SupplierProvider extends ChangeNotifier {
  List<Supplier> _suppliers = <Supplier>[];
  List<SupplierPrice> _prices = <SupplierPrice>[];
  List<PurchaseOrder> _orders = <PurchaseOrder>[];
  List<PurchaseOrderItem> _orderItems = <PurchaseOrderItem>[];
  List<ConsignmentDue> _consignments = <ConsignmentDue>[];

  List<Supplier> get suppliers => _suppliers;
  List<SupplierPrice> get prices => _prices;
  List<PurchaseOrder> get orders => _orders;
  List<PurchaseOrderItem> get orderItems => _orderItems;
  List<ConsignmentDue> get consignments => _consignments;

  Future<void> reload() async {
    _suppliers = (await DatabaseHelper.instance
            .query('suppliers', orderBy: 'name ASC'))
        .map((Map<String, dynamic> m) => Supplier.fromMap(m))
        .toList();
    _prices = (await DatabaseHelper.instance
            .query('supplierPrices', orderBy: 'price ASC'))
        .map((Map<String, dynamic> m) => SupplierPrice.fromMap(m))
        .toList();
    _orders = (await DatabaseHelper.instance
            .raw("SELECT * FROM purchaseOrders ORDER BY createdAt DESC LIMIT 100"))
        .map((Map<String, dynamic> m) => PurchaseOrder.fromMap(m))
        .toList();
    _consignments = (await DatabaseHelper.instance
            .raw("SELECT * FROM consignmentDues ORDER BY status ASC, createdAt DESC LIMIT 200"))
        .map((Map<String, dynamic> m) => ConsignmentDue.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<void> loadOrderItems(String poId) async {
    _orderItems = (await DatabaseHelper.instance.query('purchaseOrderItems',
            where: 'poId = ?', whereArgs: [poId]))
        .map((Map<String, dynamic> m) => PurchaseOrderItem.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<List<PurchaseOrderItem>> itemsOf(String poId) async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
        .query('purchaseOrderItems', where: 'poId = ?', whereArgs: [poId]);
    return rows.map((Map<String, dynamic> m) => PurchaseOrderItem.fromMap(m)).toList();
  }

  Supplier? byId(String id) =>
      _suppliers.where((Supplier s) => s.id == id).firstOrNull;

  // ---------- Supplier CRUD ----------
  Future<void> addSupplier(String name, String contact, String phone,
      String address, String notes) async {
    await DatabaseHelper.instance.insert('suppliers', Supplier(
      id: const Uuid().v4(),
      name: name.trim(),
      contact: contact,
      phone: phone,
      address: address,
      notes: notes,
      createdAt: DateTime.now().toIso8601String(),
    ).toMap());
    await reload();
  }

  Future<void> updateSupplier(Supplier s, Map<String, dynamic> patch) async {
    await DatabaseHelper.instance.update('suppliers', {...s.toMap(), ...patch}, s.id);
    await reload();
  }

  Future<void> deleteSupplier(Supplier s) async {
    await DatabaseHelper.instance.delete('suppliers', s.id);
    await reload();
  }

  Future<void> savePrice(String supplierId, String supplierName, Product p,
      double price) async {
    final List<Map<String, dynamic>> existing = await DatabaseHelper.instance
        .raw('SELECT id FROM supplierPrices WHERE supplierId = ? AND productId = ?',
            [supplierId, p.id]);
    if (existing.isNotEmpty) {
      await DatabaseHelper.instance.rawUpdate(
          'UPDATE supplierPrices SET price = ?, updatedAt = ? WHERE id = ?',
          [price, DateTime.now().toIso8601String(), existing.first['id']]);
    } else {
      await DatabaseHelper.instance.insert('supplierPrices', SupplierPrice(
        id: const Uuid().v4(),
        supplierId: supplierId,
        supplierName: supplierName,
        productId: p.id,
        productName: p.name,
        price: price,
        updatedAt: DateTime.now().toIso8601String(),
      ).toMap());
    }
    await reload();
  }

  /// Comparison list for one product across suppliers (cheapest first).
  List<SupplierPrice> comparison(String productId) => _prices
      .where((SupplierPrice p) => p.productId == productId)
      .toList()
    ..sort((SupplierPrice a, SupplierPrice b) => a.price.compareTo(b.price));

  /// Cheapest supplier recommendation per product name.
  Map<String, SupplierPrice> cheapestByProduct() {
    final Map<String, SupplierPrice> best = <String, SupplierPrice>{};
    for (final SupplierPrice p in _prices) {
      final SupplierPrice? cur = best[p.productName];
      if (cur == null || p.price < cur.price) best[p.productName] = p;
    }
    return best;
  }

  // ---------- Purchase Orders ----------
  Future<PurchaseOrder> createPO(
      Supplier supplier, List<({Product product, double qty, double unitCost})> lines,
      DateTime? dueDate, String note,
      {required String userName, required String branchId}) async {
    final String id = const Uuid().v4();
    final double total =
        lines.fold<double>(0, (double s, l) => s + l.qty * l.unitCost);
    final PurchaseOrder po = PurchaseOrder(
      id: id,
      poNumber: Fmt.poNumber(DateTime.now(), _orders.length + 1),
      supplierId: supplier.id,
      supplierName: supplier.name,
      status: AppConstants.poDraft,
      total: total,
      dueDate: dueDate?.toIso8601String() ?? '',
      note: note,
      branchId: branchId,
      createdAt: DateTime.now().toIso8601String(),
    );
    await DatabaseHelper.instance.insert('purchaseOrders', po.toMap());
    for (final ({Product product, double qty, double unitCost}) l in lines) {
      await DatabaseHelper.instance.insert('purchaseOrderItems', PurchaseOrderItem(
        id: const Uuid().v4(),
        poId: id,
        productId: l.product.id,
        productName: l.product.name,
        qty: l.qty,
        unitCost: l.unitCost,
      ).toMap());
    }
    await AuditService.log('PO_CREATE', '${po.poNumber} ke ${supplier.name} total $total',
        userName: userName);
    await reload();
    return po;
  }

  Future<void> markOrdered(PurchaseOrder po, {required String userName}) async {
    await DatabaseHelper.instance.rawUpdate(
        "UPDATE purchaseOrders SET status = ? WHERE id = ?",
        [AppConstants.poOrdered, po.id]);
    await AuditService.log('PO_ORDER', '${po.poNumber} dikirim ke ${po.supplierName}',
        userName: userName);
    await reload();
  }

  /// Receive goods: adds stock (and updates capital price optionally).
  Future<String> receivePO(PurchaseOrder po,
      Map<String, double> received, bool updateCapital,
      {required AuthProvider auth,
      required BranchProvider branch,
      required ProductProvider products}) async {
    final List<PurchaseOrderItem> items = await itemsOf(po.id);
    bool anyPartial = false;
    final DatabaseHelper db = DatabaseHelper.instance;
    for (final PurchaseOrderItem it in items) {
      final double recv = (received[it.id] ?? 0).clamp(0, it.qty - it.receivedQty).toDouble();
      if (recv > 0) {
        await db.rawUpdate(
            'UPDATE purchaseOrderItems SET receivedQty = receivedQty + ? WHERE id = ?',
            [recv, it.id]);
        final Product? p = products.byId(it.productId);
        if (p != null) {
          await db.rawUpdate(
              'UPDATE products SET stock = stock + ?, updatedAt = ? WHERE id = ?',
              [recv, DateTime.now().toIso8601String(), p.id]);
          if (updateCapital) {
            await db.rawUpdate(
                'UPDATE products SET capitalPrice = ? WHERE id = ?',
                [it.unitCost, p.id]);
          }
        }
      }
      if (it.receivedQty + recv < it.qty) anyPartial = true;
    }
    await db.rawUpdate('UPDATE purchaseOrders SET status = ? WHERE id = ?',
        [anyPartial ? AppConstants.poPartial : AppConstants.poDone, po.id]);
    if (po.isDebt) {
      await LedgerService.addPoDebt(po.id, po.poNumber, po.total, branch.activeId);
    }
    await AuditService.log('PO_RECEIVE',
        '${po.poNumber} diterima (${anyPartial ? 'sebagian' : 'lengkap'})',
        userName: auth.currentUserName, role: auth.currentRole);
    products.reload();
    await reload();
    return 'ok';
  }

  Future<String> payPO(PurchaseOrder po, double amount, String method,
      {required AuthProvider auth, required BranchProvider branch}) async {
    if (amount <= 0) return 'Nominal harus lebih dari 0';
    if (amount > po.remaining + 0.001) return 'Nominal melebihi sisa tagihan';
    await DatabaseHelper.instance.rawUpdate(
        'UPDATE purchaseOrders SET paidAmount = paidAmount + ? WHERE id = ?',
        [amount, po.id]);
    await LedgerService.addPoPayment(po.id, po.poNumber, amount, method, branch.activeId);
    await SyncService.enqueue('po_payment',
        {'refId': po.id, 'amount': amount, 'supplier': po.supplierName});
    await AuditService.log('PO_PAY',
        'Bayar ${po.poNumber} ${amount} (${method})',
        userName: auth.currentUserName, role: auth.currentRole);
    await NotificationService.runChecks();
    await reload();
    return 'ok';
  }

  // ---------- Consignment ----------
  List<ConsignmentDue> duesFor(String supplierId) => _consignments
      .where((ConsignmentDue c) =>
          c.supplierId == supplierId && c.status == 'unpaid')
      .toList();

  double unpaidDueTotal(String supplierId) =>
      duesFor(supplierId).fold<double>(0, (double s, ConsignmentDue c) => s + c.amount);

  Future<String> settleConsignment(String supplierId, String supplierName,
      {required AuthProvider auth, required BranchProvider branch}) async {
    final List<ConsignmentDue> dues = duesFor(supplierId);
    if (dues.isEmpty) return 'Tidak ada tagihan konsinyasi';
    final double total = dues.fold<double>(0, (double s, ConsignmentDue c) => s + c.amount);
    final String nowIso = DateTime.now().toIso8601String();
    for (final ConsignmentDue c in dues) {
      await DatabaseHelper.instance.rawUpdate(
          "UPDATE consignmentDues SET status = 'settled', settledAt = ? WHERE id = ?",
          [nowIso, c.id]);
    }
    await LedgerService.addConsignmentSettlement(
        const Uuid().v4(), supplierName, total, branch.activeId);
    await AuditService.log('CONSIGNMENT_SETTLE',
        'Setor ${Fmt.rp(total)} konsinyasi ke $supplierName (${dues.length} item)',
        userName: auth.currentUserName, role: auth.currentRole);
    await reload();
    return 'ok';
  }

  List<PurchaseOrder> supplierDebts() => _orders
      .where((PurchaseOrder o) => o.isDebt && o.status != AppConstants.poDraft)
      .toList();
}
