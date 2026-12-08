import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/audit_service.dart';
import '../core/services/ledger_service.dart';
import '../core/services/notification_service.dart';
import '../core/services/payment_gateway_service.dart';
import '../core/services/sound_alert_service.dart';
import '../core/services/sync_service.dart';
import '../core/utils/formatters.dart';
import 'auth_provider.dart';
import 'branch_provider.dart';
import 'product_provider.dart';
import 'settings_provider.dart';

/// Shopping cart with hold/resume, vouchers and the full checkout pipeline:
/// stock decrement -> consignment dues -> customer loyalty -> kasbon ->
/// ledger -> notifications + low-stock alarm -> audit log -> sync queue.
class CartProvider extends ChangeNotifier {
  final List<CartLine> _lines = <CartLine>[];
  List<HeldSale> _holds = <HeldSale>[];
  Promo? _appliedPromo;
  String _voucherError = '';
  double _manualDiscount = 0;
  double _adminFee = 0;

  List<CartLine> get lines => List<CartLine>.unmodifiable(_lines);
  List<HeldSale> get holds => _holds;
  Promo? get appliedPromo => _appliedPromo;
  String get voucherError => _voucherError;
  double get manualDiscount => _manualDiscount;
  double get adminFee => _adminFee;
  bool get isEmpty => _lines.isEmpty;
  int get itemCount =>
      _lines.fold<int>(0, (int s, CartLine l) => s + l.qty.round());

  bool get hasConsignment =>
      _lines.any((CartLine l) => l.product.isConsignment == 1);

  void setAdminFee(double v) {
    _adminFee = v;
    notifyListeners();
  }

  void setManualDiscount(double v) {
    _manualDiscount = v;
    notifyListeners();
  }

  void addProduct(Product p) {
    for (final CartLine l in _lines) {
      if (l.product.id == p.id) {
        if (l.qty + 1 > p.stock) {
          _voucherError = 'Stok ${p.name} tidak cukup';
          notifyListeners();
          return;
        }
        l.qty += 1;
        notifyListeners();
        return;
      }
    }
    if (p.stock < 1) {
      _voucherError = 'Stok ${p.name} habis';
      notifyListeners();
      return;
    }
    _lines.add(CartLine(product: p));
    notifyListeners();
  }

  void increment(String productId) {
    for (final CartLine l in _lines) {
      if (l.product.id == productId) {
        if (l.qty + 1 > l.product.stock) {
          _voucherError = 'Stok ${l.product.name} tidak cukup';
        } else {
          l.qty += 1;
        }
        notifyListeners();
        return;
      }
    }
  }

  void decrement(String productId) {
    _lines.removeWhere((CartLine l) {
      if (l.product.id == productId) {
        if (l.qty <= 1) return true;
        l.qty -= 1;
      }
      return false;
    });
    notifyListeners();
  }

  void setQty(String productId, double qty) {
    for (final CartLine l in _lines) {
      if (l.product.id == productId) {
        l.qty = qty.clamp(0, l.product.stock).toDouble();
        if (l.qty <= 0) _lines.remove(l);
        notifyListeners();
        return;
      }
    }
  }

  void setLineDiscount(String productId, double discount) {
    for (final CartLine l in _lines) {
      if (l.product.id == productId) {
        l.lineDiscount = discount.clamp(0, l.subtotal + l.lineDiscount).toDouble();
        notifyListeners();
        return;
      }
    }
  }

  void removeLine(String productId) {
    _lines.removeWhere((CartLine l) => l.product.id == productId);
    notifyListeners();
  }

  void clear() {
    _lines.clear();
    _appliedPromo = null;
    _voucherError = '';
    _manualDiscount = 0;
    _adminFee = 0;
    notifyListeners();
  }

  double get subtotal =>
      _lines.fold<double>(0, (double s, CartLine l) => s + l.subtotal);

  double get promoDiscount {
    final Promo? p = _appliedPromo;
    if (p == null) return 0;
    return p.discountFor(subtotal);
  }

  double get discount => promoDiscount + _manualDiscount;

  double ppnAmount(SettingsProvider settings) =>
      (subtotal - discount) * settings.ppnPercent / 100;

  double total(SettingsProvider settings) =>
      (subtotal - discount + ppnAmount(settings) + _adminFee)
          .clamp(0, double.infinity)
          .toDouble();

  // ---------- Voucher ----------
  Future<bool> applyVoucher(String code, List<Promo> promos) async {
    final Promo? p = promos
        .where((Promo p) => p.code.toUpperCase() == code.trim().toUpperCase())
        .firstOrNull;
    if (p == null) {
      _voucherError = 'Voucher tidak ditemukan';
      _appliedPromo = null;
      notifyListeners();
      return false;
    }
    if (!p.usable) {
      _voucherError = 'Voucher tidak aktif / kedaluwarsa';
      _appliedPromo = null;
      notifyListeners();
      return false;
    }
    if (subtotal < p.minPurchase) {
      _voucherError = 'Min. belanja ${Fmt.rp(p.minPurchase)} untuk voucher ini';
      _appliedPromo = null;
      notifyListeners();
      return false;
    }
    _appliedPromo = p;
    _voucherError = '';
    notifyListeners();
    return true;
  }

  void removeVoucher() {
    _appliedPromo = null;
    notifyListeners();
  }

  // ---------- Hold ----------
  Future<void> loadHolds(String cashierName) async {
    _holds = (await DatabaseHelper.instance.query('heldTransactions',
            orderBy: 'createdAt DESC'))
        .map((Map<String, dynamic> m) => HeldSale.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<void> holdCurrent(String label, String cashierName) async {
    if (_lines.isEmpty) return;
    final List<Map<String, dynamic>> data = _lines
        .map((CartLine l) => <String, dynamic>{
              'productId': l.product.id,
              'qty': l.qty,
              'lineDiscount': l.lineDiscount,
            })
        .toList();
    await DatabaseHelper.instance.insert('heldTransactions', HeldSale(
      id: const Uuid().v4(),
      label: label,
      cashierName: cashierName,
      itemsJson: jsonEncode(data),
      createdAt: DateTime.now().toIso8601String(),
    ).toMap());
    clear();
    await loadHolds(cashierName);
  }

  Future<bool> resumeHold(HeldSale h, ProductProvider products) async {
    if (_lines.isNotEmpty) return false;
    try {
      final List<dynamic> data = jsonDecode(h.itemsJson) as List<dynamic>;
      for (final dynamic item in data) {
        final Map<String, dynamic> m = item as Map<String, dynamic>;
        final Product? p = products.byId((m['productId'] ?? '') as String);
        if (p != null) {
          final CartLine line = CartLine(
              product: p,
              qty: ((m['qty'] ?? 1) as num).toDouble(),
              lineDiscount: ((m['lineDiscount'] ?? 0) as num).toDouble());
          _lines.add(line);
        }
      }
      await DatabaseHelper.instance.delete('heldTransactions', h.id);
      await loadHolds(h.cashierName);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> deleteHold(HeldSale h, String cashierName) async {
    await DatabaseHelper.instance.delete('heldTransactions', h.id);
    await loadHolds(cashierName);
  }

  // ---------- Checkout ----------
  Future<(Sale?, String)> checkout({
    required String paymentMethod,
    required double paidAmount,
    required AuthProvider auth,
    required SettingsProvider settings,
    required BranchProvider branch,
    required ProductProvider products,
    String? customerName,
    String? customerId,
    String? debtDueDate,
    double? cashPortion,
    double? qrisPortion,
    String gatewayId = 'simulation',
  }) async {
    if (_lines.isEmpty) return (null, 'Keranjang kosong');

    // Stock validation
    for (final CartLine l in _lines) {
      if (l.qty > l.product.stock) {
        return (null, 'Stok ${l.product.name} tidak cukup (sisa ${l.product.stock})');
      }
    }
    if (paymentMethod == AppConstants.payDebt &&
        (customerName == null || customerName.trim().isEmpty)) {
      return (null, 'Nama penghutang wajib diisi sebelum kasbon');
    }
    final double grandTotal = total(settings);
    if (paymentMethod == AppConstants.payCash && paidAmount < grandTotal) {
      return (null, 'Uang tunai kurang dari total');
    }

    final DateTime now = DateTime.now();
    final String nowIso = now.toIso8601String();
    final DatabaseHelper db = DatabaseHelper.instance;
    final String cashierId = auth.selectedUser?.id ?? '';
    final String cashierName = auth.currentUserName;
    final String branchId = branch.activeId;

    final int seq = int.tryParse(settings.get('trxSeq', '0')) ?? 0;
    final String invoiceNo = Fmt.invoice(now, seq + 1);
    await settings.set('trxSeq', '${seq + 1}');

    final double ppn = ppnAmount(settings);
    final double capTotal =
        _lines.fold<double>(0, (double s, CartLine l) => s + l.product.capitalPrice * l.qty);
    final double change = paymentMethod == AppConstants.payCash
        ? paidAmount - grandTotal
        : 0;
    final int points = grandTotal >= AppConstants.pointsDivider
        ? (grandTotal ~/ AppConstants.pointsDivider)
        : 0;

    final Sale sale = Sale(
      id: const Uuid().v4(),
      invoiceNo: invoiceNo,
      cashierId: cashierId,
      cashierName: cashierName,
      subtotal: subtotal,
      discount: discount,
      voucherCode: _appliedPromo?.code ?? '',
      voucherAmount: promoDiscount,
      ppnPercent: settings.ppnPercent,
      ppnAmount: ppn,
      adminFee: _adminFee,
      total: grandTotal,
      paymentMethod: paymentMethod,
      paidAmount: paidAmount,
      changeAmount: change,
      cashPortion: paymentMethod.startsWith('Split')
          ? (cashPortion ?? 0)
          : (paymentMethod == AppConstants.payCash ? grandTotal : 0),
      qrisPortion: paymentMethod.startsWith('Split')
          ? (qrisPortion ?? 0)
          : (paymentMethod == AppConstants.payQris ? grandTotal : 0),
      customerId: customerId ?? '',
      customerName: customerName ?? '',
      pointsEarned: points,
      status: paymentMethod == AppConstants.payDebt ? 'debt' : 'paid',
      capitalTotal: capTotal,
      branchId: branchId,
      note: gatewayId == 'simulation' && paymentMethod.contains('QRIS')
          ? 'QRIS simulasi'
          : '',
      synced: 0,
      createdAt: nowIso,
    );
    await db.insert('transactions', sale.toMap());

    final List<SaleItem> items = <SaleItem>[];
    final List<String> criticalStock = <String>[];
    for (final CartLine l in _lines) {
      final SaleItem item = SaleItem(
        id: const Uuid().v4(),
        transactionId: sale.id,
        productId: l.product.id,
        productName: l.product.name,
        qty: l.qty,
        unitPrice: l.product.sellPrice,
        capitalPrice: l.product.capitalPrice,
        discount: l.lineDiscount,
        subtotal: l.subtotal,
        isConsignment: l.product.isConsignment,
      );
      await db.insert('transactionItems', item.toMap());
      items.add(item);

      final bool critical = await products.decrementStock(l.product.id, l.qty);
      if (critical) criticalStock.add(l.product.name);

      if (l.product.isConsignment == 1 && l.product.supplierId.isNotEmpty) {
        await db.insert('consignmentDues', ConsignmentDue(
          id: const Uuid().v4(),
          supplierId: l.product.supplierId,
          supplierName: l.product.supplierName,
          productId: l.product.id,
          productName: l.product.name,
          qty: l.qty,
          costPrice: l.product.capitalPrice,
          transactionId: sale.id,
          createdAt: nowIso,
        ).toMap());
      }
    }

    // Customer loyalty
    if (customerName != null && customerName.trim().isNotEmpty) {
      String cusId = customerId ?? '';
      if (cusId.isEmpty) {
        final List<Map<String, dynamic>> found = await db
            .raw('SELECT id FROM customers WHERE LOWER(name) = LOWER(?)', [customerName.trim()]);
        cusId = found.isNotEmpty ? (found.first['id'] ?? '') as String : '';
      }
      if (cusId.isEmpty) {
        cusId = const Uuid().v4();
        await db.insert('customers', Customer(
          id: cusId,
          name: customerName.trim(),
          points: points,
          totalSpent: grandTotal,
          purchaseCount: 1,
          lastPurchaseAt: nowIso,
          createdAt: nowIso,
        ).toMap());
      } else {
        await db.rawUpdate(
          'UPDATE customers SET points = points + ?, totalSpent = totalSpent + ?, '
          'purchaseCount = purchaseCount + 1, lastPurchaseAt = ? WHERE id = ?',
          [points, total, nowIso, cusId]);
      }
    }

    // Kasbon record
    if (paymentMethod == AppConstants.payDebt) {
      await db.insert('debts', Debt(
        id: const Uuid().v4(),
        customerName: customerName!.trim(),
        transactionId: sale.id,
        totalAmount: grandTotal,
        paidAmount: paidAmount.clamp(0, grandTotal),
        dueDate: debtDueDate ?? now.add(const Duration(days: 14)).toIso8601String(),
        status: 'active',
        createdAt: nowIso,
      ).toMap());
    }

    // Voucher usage count
    if (_appliedPromo != null) {
      await db.rawUpdate(
          'UPDATE promos SET usedCount = usedCount + 1 WHERE id = ?',
          [_appliedPromo!.id]);
    }

    // General ledger
    await LedgerService.addSale(sale.id, invoiceNo, paymentMethod, grandTotal,
        paymentMethod.startsWith('Split') ? (cashPortion ?? 0) : grandTotal,
        paymentMethod.startsWith('Split') ? (qrisPortion ?? 0) : 0,
        branchId,
        dateIso: nowIso);
    if (_adminFee > 0) {
      await LedgerService.addExpense(sale.id, 'Biaya admin QRIS $invoiceNo',
          _adminFee, 'Bank / QRIS', branchId, dateIso: nowIso);
    }

    // Sync queue (offline-first)
    await SyncService.enqueue('transaction',
        {'refId': sale.id, 'invoice': invoiceNo, 'total': grandTotal, 'method': paymentMethod});

    await AuditService.log('SALE',
        '$invoiceNo ${Fmt.rp(grandTotal)} (${paymentMethod}) ${_lines.length} item',
        userName: cashierName, role: auth.currentRole);

    if (_appliedPromo != null) {
      await NotificationService.push(
          'Voucher terpakai', 'Voucher ${_appliedPromo!.code} dipakai di $invoiceNo', 'info');
    }
    for (final String name in criticalStock) {
      await NotificationService.push(
          'SISA 1: $name', 'Stok $name tersisa 1. Segera restock!', 'stock');
    }
    await NotificationService.runChecks();

    if (criticalStock.isNotEmpty && settings.soundAlert) {
      await SoundAlertService.instance.playAlarm();
    }

    clear();
    return (sale, 'ok-${items.length}');
  }
}
