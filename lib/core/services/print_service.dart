import 'dart:io';
import 'dart:typed_data';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../constants/app_constants.dart';
import '../models/models.dart';

/// ESC/POS thermal printing via Bluetooth (Android) + voucher printing.
/// iOS/Desktop fall back to the PDF soft-file export in ReportService.
class PrintService {
  static bool get bluetoothSupported {
    try {
      return Platform.isAndroid;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isBluetoothEnabled() async {
    try {
      return await PrintBluetoothThermal.bluetoothEnabled;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, String>>> pairedDevices() async {
    try {
      final List<BluetoothInfo> list = await PrintBluetoothThermal.pairedBluetooths;
      return list
          .map((BluetoothInfo d) =>
              {'name': d.name ?? 'Printer', 'mac': d.macAdress ?? ''})
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> connect(String mac) async {
    try {
      return await PrintBluetoothThermal.connect(macPrinterAddress: mac);
    } catch (_) {
      return false;
    }
  }

  static Future<void> disconnect() async {
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {}
  }

  static Future<bool> printBytes(List<int> bytes) async {
    try {
      return await PrintBluetoothThermal.writeBytes(bytes);
    } catch (_) {
      return false;
    }
  }

  /// Builds the receipt exactly in the KASIRIN sponsor format.
  static Future<List<int>> receiptBytes(
    Sale sale,
    List<SaleItem> items,
    String storeName,
    String storeAddress,
    String receiptFooter, {
    int paperSize = 58,
  }) async {
    final CapabilityProfile profile = await CapabilityProfile.load();
    final Generator gen = Generator(
        paperSize == 80 ? PaperSize.mm80 : PaperSize.mm58, profile);
    List<int> bytes = <int>[];

    bytes += gen.reset();
    bytes += gen.text(storeName,
        styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2));
    bytes += gen.text(storeAddress, styles: const PosStyles(align: PosAlign.center));
    bytes += gen.text('~ $storeName ~', styles: const PosStyles(align: PosAlign.center));
    bytes += gen.hr();

    bytes += gen.row([
      PosColumn(text: 'No invoice:', width: 5, styles: const PosStyles(bold: true)),
      PosColumn(text: sale.invoiceNo, width: 7, styles: const PosStyles(align: PosAlign.right)),
    ]);
    bytes += gen.row([
      PosColumn(text: 'Tanggal:', width: 5),
      PosColumn(text: FmtDate.date(sale.dt), width: 7, styles: const PosStyles(align: PosAlign.right)),
    ]);
    bytes += gen.row([
      PosColumn(text: 'Waktu:', width: 5),
      PosColumn(text: FmtDate.time(sale.dt), width: 7, styles: const PosStyles(align: PosAlign.right)),
    ]);
    bytes += gen.row([
      PosColumn(text: 'Kasir:', width: 5),
      PosColumn(text: sale.cashierName, width: 7, styles: const PosStyles(align: PosAlign.right)),
    ]);
    bytes += gen.row([
      PosColumn(text: 'Metode:', width: 5),
      PosColumn(text: sale.paymentMethod, width: 7, styles: const PosStyles(align: PosAlign.right)),
    ]);
    bytes += gen.hr();

    bytes += gen.text('Produk:', styles: const PosStyles(bold: true));
    for (final SaleItem it in items) {
      bytes += gen.text('${it.productName}');
      bytes += gen.row([
        PosColumn(text: '  ${FmtNum.num2(it.qty)} x ${FmtNum.rp(it.unitPrice)}', width: 8),
        PosColumn(text: FmtNum.rp(it.subtotal), width: 4, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }
    bytes += gen.hr();

    bytes += gen.row([
      PosColumn(text: 'Total:', width: 5, styles: const PosStyles(bold: true)),
      PosColumn(text: FmtNum.rp(sale.total), width: 7, styles: const PosStyles(align: PosAlign.right, bold: true)),
    ]);
    if (sale.ppnAmount > 0) {
      bytes += gen.row([
        PosColumn(text: 'PPN:', width: 5),
        PosColumn(text: FmtNum.rp(sale.ppnAmount), width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }
    if (sale.adminFee > 0) {
      bytes += gen.row([
        PosColumn(text: 'Biaya admin:', width: 5),
        PosColumn(text: FmtNum.rp(sale.adminFee), width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }
    if (sale.discount > 0) {
      bytes += gen.row([
        PosColumn(text: 'Diskon:', width: 5),
        PosColumn(text: '-${FmtNum.rp(sale.discount)}', width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }
    if (sale.paymentMethod == AppConstants.payDebt) {
      bytes += gen.row([
        PosColumn(text: 'Cicilan:', width: 5),
        PosColumn(text: FmtNum.rp(sale.paidAmount), width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]);
      bytes += gen.row([
        PosColumn(text: 'Sisa kasbon:', width: 5),
        PosColumn(text: FmtNum.rp(sale.total - sale.paidAmount), width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]);
    } else {
      bytes += gen.row([
        PosColumn(text: 'Bayar:', width: 5),
        PosColumn(text: FmtNum.rp(sale.paidAmount), width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]);
      bytes += gen.row([
        PosColumn(text: 'Kembali:', width: 5),
        PosColumn(text: FmtNum.rp(sale.changeAmount), width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }
    if (sale.pointsEarned > 0) {
      bytes += gen.row([
        PosColumn(text: 'Poin:', width: 5),
        PosColumn(text: '+${sale.pointsEarned}', width: 7, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }

    bytes += gen.hr();
    bytes += gen.text('"$receiptFooter"', styles: const PosStyles(align: PosAlign.center));
    bytes += gen.qrcode(sale.invoiceNo);
    bytes += gen.feed(1);
    bytes += gen.text('[Watermark: Logo Ambalan Habibie & Ainun - ${AppConstants.watermarkText}]',
        styles: const PosStyles(align: PosAlign.center, bold: false));
    bytes += gen.text(AppConstants.sponsorShort, styles: const PosStyles(align: PosAlign.center));
    bytes += gen.feed(2);
    bytes += gen.cut();
    return bytes;
  }

  /// Voucher / coupon print (blue coupon with terms + code128 as QR fallback).
  static Future<List<int>> voucherBytes(Promo promo, String storeName) async {
    final CapabilityProfile profile = await CapabilityProfile.load();
    final Generator gen = Generator(PaperSize.mm58, profile);
    List<int> bytes = <int>[];

    bytes += gen.reset();
    bytes += gen.text('*** VOUCHER KASIRIN ***',
        styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2));
    bytes += gen.hr();
    bytes += gen.text(promo.code,
        styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2, width: PosTextSize.size2));
    bytes += gen.text(promo.type == 'percent'
        ? 'DISKON ${promo.value.toStringAsFixed(0)}%'
        : 'DISKON ${FmtNum.rp(promo.value)}',
        styles: const PosStyles(align: PosAlign.center, bold: true));
    bytes += gen.hr();
    bytes += gen.text('Min. belanja: ${FmtNum.rp(promo.minPurchase)}',
        styles: const PosStyles(align: PosAlign.center));
    if (promo.maxDiscount > 0) {
      bytes += gen.text('Max diskon: ${FmtNum.rp(promo.maxDiscount)}',
          styles: const PosStyles(align: PosAlign.center));
    }
    if (promo.activeUntil.isNotEmpty) {
      bytes += gen.text('Berlaku s.d. ${FmtDate.date(DateTime.parse(promo.activeUntil))}',
          styles: const PosStyles(align: PosAlign.center));
    }
    bytes += gen.text(promo.description, styles: const PosStyles(align: PosAlign.center));
    bytes += gen.qrcode(promo.code);
    bytes += gen.text('$storeName', styles: const PosStyles(align: PosAlign.center));
    bytes += gen.text(AppConstants.sponsorShort, styles: const PosStyles(align: PosAlign.center));
    bytes += gen.feed(2);
    bytes += gen.cut();
    return bytes;
  }
}

/// Local date/number shims to keep the print module dependency-light.
class FmtDate {
  static const List<String> _m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
  ];
  static String date(DateTime d) => '${d.day} ${_m[d.month - 1]} ${d.year}';
  static String time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

class FmtNum {
  static String rp(num v) {
    final bool neg = v < 0;
    final String s = v.round().abs().toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'), (Match m) => '.');
    return 'Rp${neg ? '-' : ''}$s';
  }

  static String num2(num v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);
}

/// Type alias used by callers to feed Uint8List to the printer.
typedef ReceiptBytes = Uint8List;
