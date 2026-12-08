import 'package:uuid/uuid.dart';

import '../database/database_helper.dart';

/// Automatic general ledger (Buku Besar). Every money movement writes
/// double-entry rows: Kas Toko, Bank / QRIS, Piutang Pelanggan,
/// Utang Supplier, Penjualan, Beban Operasional, Setoran Konsinyasi.
class LedgerService {
  static const String accCash = 'Kas Toko';
  static const String accBank = 'Bank / QRIS';
  static const String accReceivable = 'Piutang Pelanggan';
  static const String accPayable = 'Utang Supplier';
  static const String accSales = 'Penjualan';
  static const String accExpense = 'Beban Operasional';
  static const String accConsignment = 'Setoran Konsinyasi';

  static Future<void> _write(String refType, String refId, String account,
      String description, double debit, double credit, String branchId,
      {String? dateIso}) async {
    final String date = (dateIso ?? DateTime.now().toIso8601String()).substring(0, 10);
    await DatabaseHelper.instance.insert('ledgerEntries', {
      'id': const Uuid().v4(),
      'date': date,
      'refType': refType,
      'refId': refId,
      'account': account,
      'description': description,
      'debit': debit,
      'credit': credit,
      'branchId': branchId,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  /// Cash sale: Debit Kas, Credit Penjualan.
  /// QRIS sale: Debit Bank/QRIS, Credit Penjualan.
  /// Debt sale: Debit Piutang, Credit Penjualan.
  static Future<void> addSale(String refId, String invoiceNo, String method,
      double total, double cashPortion, double qrisPortion, String branchId,
      {String? dateIso}) async {
    String desc = 'Penjualan $invoiceNo';
    if (method == 'Kasbon') {
      await _write('sale', refId, accReceivable, '$desc (kasbon)', total, 0, branchId, dateIso: dateIso);
      await _write('sale', refId, accSales, desc, 0, total, branchId, dateIso: dateIso);
      return;
    }
    if (method.startsWith('Split')) {
      if (cashPortion > 0) {
        await _write('sale', refId, accCash, '$desc (tunai)', cashPortion, 0, branchId, dateIso: dateIso);
      }
      if (qrisPortion > 0) {
        await _write('sale', refId, accBank, '$desc (QRIS)', qrisPortion, 0, branchId, dateIso: dateIso);
      }
      await _write('sale', refId, accSales, desc, 0, total, branchId, dateIso: dateIso);
      return;
    }
    if (method == 'QRIS') {
      await _write('sale', refId, accBank, desc, total, 0, branchId, dateIso: dateIso);
    } else {
      await _write('sale', refId, accCash, desc, total, 0, branchId, dateIso: dateIso);
    }
    await _write('sale', refId, accSales, desc, 0, total, branchId, dateIso: dateIso);
  }

  static Future<void> addExpense(String refId, String description,
      double amount, String wallet, String branchId,
      {String? dateIso}) async {
    await _write('expense', refId, accExpense, description, amount, 0, branchId, dateIso: dateIso);
    if (wallet == accBank) {
      await _write('expense', refId, accBank, description, 0, amount, branchId, dateIso: dateIso);
    } else {
      await _write('expense', refId, accCash, description, 0, amount, branchId, dateIso: dateIso);
    }
  }

  /// Customer pays a debt installment.
  static Future<void> addDebtPayment(String refId, String customerName,
      double amount, String method, String branchId,
      {String? dateIso}) async {
    if (method == 'QRIS') {
      await _write('debt', refId, accBank, 'Pelunasan kasbon $customerName', amount, 0, branchId, dateIso: dateIso);
    } else {
      await _write('debt', refId, accCash, 'Pelunasan kasbon $customerName', amount, 0, branchId, dateIso: dateIso);
    }
    await _write('debt', refId, accReceivable, 'Pelunasan kasbon $customerName', 0, amount, branchId, dateIso: dateIso);
  }

  /// Purchase order payment (to supplier).
  static Future<void> addPoPayment(String refId, String poNumber,
      double amount, String method, String branchId,
      {String? dateIso}) async {
    await _write('po', refId, accPayable, 'Bayar PO $poNumber', amount, 0, branchId, dateIso: dateIso);
    if (method == 'QRIS') {
      await _write('po', refId, accBank, 'Bayar PO $poNumber', 0, amount, branchId, dateIso: dateIso);
    } else {
      await _write('po', refId, accCash, 'Bayar PO $poNumber', 0, amount, branchId, dateIso: dateIso);
    }
  }

  /// Stock purchase received without payment -> increases Utang Supplier.
  static Future<void> addPoDebt(String refId, String poNumber,
      double amount, String branchId, {String? dateIso}) async {
    await _write('po', refId, accPayable, 'Utang barang PO $poNumber', 0, amount, branchId, dateIso: dateIso);
  }

  /// Consignment settlement to supplier.
  static Future<void> addConsignmentSettlement(String refId,
      String supplierName, double amount, String branchId,
      {String? dateIso}) async {
    await _write('consignment', refId, accConsignment, 'Setor konsinyasi $supplierName', amount, 0, branchId, dateIso: dateIso);
    await _write('consignment', refId, accCash, 'Setor konsinyasi $supplierName', 0, amount, branchId, dateIso: dateIso);
  }

  /// Cash reconciliation difference bookkeeping.
  static Future<void> addReconciliation(String refId, double difference,
      String branchId, {String? dateIso}) async {
    if (difference == 0) return;
    if (difference > 0) {
      await _write('recon', refId, accCash, 'Selisih kas lebih', difference, 0, branchId, dateIso: dateIso);
    } else {
      await _write('recon', refId, accCash, 'Selisih kas kurang', 0, -difference, branchId, dateIso: dateIso);
    }
  }

  /// Voiding a sale reverses the entries.
  static Future<void> reverseSale(String refId, String invoiceNo,
      String method, double total, String branchId) async {
    final String desc = 'Pembatalan $invoiceNo';
    if (method == 'Kasbon') {
      await _write('void', refId, accSales, desc, total, 0, branchId);
      await _write('void', refId, accReceivable, desc, 0, total, branchId);
      return;
    }
    if (method.startsWith('Split') || method == 'QRIS') {
      await _write('void', refId, accSales, desc, total, 0, branchId);
      await _write('void', refId, accBank, desc, 0, total, branchId);
      return;
    }
    await _write('void', refId, accSales, desc, total, 0, branchId);
    await _write('void', refId, accCash, desc, 0, total, branchId);
  }
}
