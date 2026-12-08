import 'dart:io';
import 'dart:typed_data';

import 'package:barcode/barcode.dart' as bc;
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../core/constants.dart';
import '../core/utils.dart';
import '../data/models.dart';

/// Print Center: PDF receipts (with sponsor watermark) shareable to
/// WhatsApp, bluetooth thermal printing (Android), barcode labels,
/// daily reports and promo coupons.
class PrintService {
  static Future<Uint8List> _asset(String path) async {
    final data = await rootBundle.load(path);
    return data.buffer.asUint8List();
  }

  // ------------------------------------------------------------------
  // Receipt PDF — 58mm/80mm thermal-style layout + invisible watermark
  // ------------------------------------------------------------------
  static Future<Uint8List> receiptPdf({
    required Txn txn,
    required List<TxnItem> items,
    required String storeName,
    required String storeAddress,
    required String storePhone,
    double pointsEarned = 0,
    String? kasbonName,
    double? kasbonRemaining,
    String? kasbonDue,
    String footer = 'Terima kasih, sampai jumpa lagi!',
    bool watermark = true,
    int paperMm = 58,
  }) async {
    final logo = await _asset('assets/images/logo.png');
    final wm = await _asset('assets/images/logo_watermark.png');
    final widthMm = paperMm == 80 ? 80.0 : 58.0;

    // Estimate page height so everything fits on one receipt page.
    final h = 195.0 + items.length * 11 + (txn.discount > 0 ? 8 : 0) +
        (txn.tax > 0 ? 8 : 0) + (txn.adminFee > 0 ? 8 : 0) +
        (kasbonName != null ? 22 : 0);
    final pageFormat = PdfPageFormat(widthMm * PdfPageFormat.mm, (h.clamp(180, 600)) * PdfPageFormat.mm);

    final doc = pw.Document();
    final dark = PdfColor.fromInt(0xFF4E342E);
    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (ctx) {
          final content = pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Image(pw.MemoryImage(logo), width: 46, height: 46),
              pw.SizedBox(height: 4),
              pw.Text(storeName.toUpperCase(),
                  style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: dark)),
              if (storeAddress.isNotEmpty)
                pw.Text(storeAddress, style: const pw.TextStyle(fontSize: 8), textAlign: pw.TextAlign.center),
              if (storePhone.isNotEmpty) pw.Text('Telp: $storePhone', style: const pw.TextStyle(fontSize: 8)),
              pw.Divider(height: 6, thickness: 0.6),
              _row('No', txn.invoiceNo, bold: true),
              _row('Tanggal', fmtDateTime(DateTime.parse(txn.createdAt))),
              _row('Kasir', txn.cashier),
              _row('Pembayaran', txn.paymentType.toUpperCase()),
              pw.Divider(height: 6, thickness: 0.6),
              ...items.map((it) => pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 3),
                    child: pw.Column(children: [
                      pw.Align(
                        alignment: pw.Alignment.centerLeft,
                        child: pw.Text(it.name, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                      ),
                      _row('${it.qty} x ${rp(it.price)}', rp(it.subtotal), size: 8.5),
                    ]),
                  )),
              pw.Divider(height: 6, thickness: 0.6),
              _row('Subtotal', rp(txn.subtotal)),
              if (txn.discount > 0) _row('Diskon', '- ${rp(txn.discount)}'),
              if (txn.tax > 0) _row('PPN', rp(txn.tax)),
              if (txn.adminFee > 0) _row('Biaya admin QRIS', rp(txn.adminFee)),
              _row('TOTAL', rp(txn.total), bold: true, size: 11),
              _row('Bayar', rp(txn.paid)),
              if (txn.changeAmount > 0) _row('Kembali', rp(txn.changeAmount)),
              if (kasbonName != null) ...[
                pw.Divider(height: 6, thickness: 0.6),
                _row('Cicilan (Kasbon)', kasbonName, bold: true),
                _row('Sisa hutang', rp(kasbonRemaining ?? 0)),
                if (kasbonDue != null && kasbonDue.isNotEmpty)
                  _row('Jatuh tempo', fmtDate(DateTime.parse(kasbonDue))),
              ],
              if (pointsEarned > 0) _row('Poin didapat', '+${numId(pointsEarned)} poin'),
              pw.Divider(height: 6, thickness: 0.6),
              pw.Text(footer, style: const pw.TextStyle(fontSize: 8.5), textAlign: pw.TextAlign.center),
              pw.SizedBox(height: 6),
              pw.BarcodeWidget(
                barcode: bc.Barcode.code128(),
                data: txn.invoiceNo,
                width: widthMm - 12,
                height: 40,
                drawText: false,
              ),
              pw.SizedBox(height: 4),
              pw.Text(txn.invoiceNo, style: const pw.TextStyle(fontSize: 7)),
              pw.SizedBox(height: 8),
              pw.Text(App.sponsorLine,
                  style: pw.TextStyle(fontSize: 7.5, italic: true, color: dark), textAlign: pw.TextAlign.center),
            ],
          );

          if (!watermark) return content;
          // Thin transparent sponsor watermark behind the receipt content.
          return pw.Stack(children: [
            pw.Positioned.fill(
              child: pw.Opacity(
                opacity: 0.07,
                child: pw.Column(mainAxisAlignment: pw.MainAxisAlignment.center, children: [
                  pw.Transform.rotate(
                    angle: -0.5,
                    child: pw.Column(children: [
                      pw.Image(pw.MemoryImage(wm), width: widthMm * 0.55, height: widthMm * 0.55),
                      pw.SizedBox(height: 6),
                      pw.Text(App.watermarkText,
                          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                          textAlign: pw.TextAlign.center),
                    ]),
                  ),
                ]),
              ),
            ),
            content,
          ]);
        },
      ),
    );
    return doc.save();
  }

  static pw.Widget _row(String k, String v, {bool bold = false, double size = 9}) {
    final style = pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal);
    return pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
      pw.Text(k, style: style),
      pw.Flexible(child: pw.Text(v, style: style, textAlign: pw.TextAlign.right)),
    ]);
  }

  static Future<File> receiptFile(Uint8List bytes, String invoice) async {
    final dir = await Directory.systemTemp.createTemp('kasirin');
    final f = File('${dir.path}/$invoice.pdf');
    await f.writeAsBytes(bytes);
    return f;
  }

  static Future<void> shareReceiptPdf(Uint8List bytes, String invoice) async {
    final f = await receiptFile(bytes, invoice);
    await Share.shareXFiles([XFile(f.path)], text: 'Struk $invoice - KASIRIN');
  }

  static Future<void> printPdfDialog(Uint8List bytes, String name) async {
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
  }

  // ------------------------------------------------------------------
  // Bluetooth thermal (Android). 58mm or 80mm paper, N copies, test print.
  // ------------------------------------------------------------------
  static Future<List<int>> buildEscPos({
    required Txn txn,
    required List<TxnItem> items,
    required String storeName,
    required String storeAddress,
    required String storePhone,
    int paperMm = 58,
    String footer = 'Terima kasih, sampai jumpa lagi!',
  }) async {
    final profile = await CapabilityProfile.load();
    final gen = Generator(paperMm == 80 ? PaperSize.mm80 : PaperSize.mm58, profile);
    List<int> bytes = [];
    bytes += gen.text(storeName.toUpperCase(),
        styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2));
    if (storeAddress.isNotEmpty) bytes += gen.text(storeAddress, styles: const PosStyles(align: PosAlign.center));
    if (storePhone.isNotEmpty) bytes += gen.text('Telp: $storePhone', styles: const PosStyles(align: PosAlign.center));
    bytes += gen.hr();
    bytes += gen.row([PosColumn(text: 'No', width: 3), PosColumn(text: txn.invoiceNo, width: 9, styles: const PosStyles(bold: true))]);
    bytes += gen.row([PosColumn(text: 'Tanggal', width: 3), PosColumn(text: fmtDateTime(DateTime.parse(txn.createdAt)), width: 9)]);
    bytes += gen.row([PosColumn(text: 'Kasir', width: 3), PosColumn(text: txn.cashier, width: 9)]);
    bytes += gen.row([PosColumn(text: 'Bayar', width: 3), PosColumn(text: txn.paymentType.toUpperCase(), width: 9)]);
    bytes += gen.hr();
    for (final it in items) {
      bytes += gen.text(it.name, styles: const PosStyles(bold: true));
      bytes += gen.row([
        PosColumn(text: '${it.qty} x ${rp(it.price)}', width: 6),
        PosColumn(text: rp(it.subtotal), width: 6, styles: const PosStyles(align: PosAlign.right)),
      ]);
    }
    bytes += gen.hr();
    bytes += gen.row([PosColumn(text: 'Subtotal', width: 6), PosColumn(text: rp(txn.subtotal), width: 6, styles: const PosStyles(align: PosAlign.right))]);
    if (txn.discount > 0) {
      bytes += gen.row([PosColumn(text: 'Diskon', width: 6), PosColumn(text: '-${rp(txn.discount)}', width: 6, styles: const PosStyles(align: PosAlign.right))]);
    }
    if (txn.tax > 0) {
      bytes += gen.row([PosColumn(text: 'PPN', width: 6), PosColumn(text: rp(txn.tax), width: 6, styles: const PosStyles(align: PosAlign.right))]);
    }
    if (txn.adminFee > 0) {
      bytes += gen.row([PosColumn(text: 'Admin QRIS', width: 6), PosColumn(text: rp(txn.adminFee), width: 6, styles: const PosStyles(align: PosAlign.right))]);
    }
    bytes += gen.row([
      PosColumn(text: 'TOTAL', width: 6, styles: const PosStyles(bold: true)),
      PosColumn(text: rp(txn.total), width: 6, styles: const PosStyles(align: PosAlign.right, bold: true)),
    ]);
    bytes += gen.row([PosColumn(text: 'Bayar', width: 6), PosColumn(text: rp(txn.paid), width: 6, styles: const PosStyles(align: PosAlign.right))]);
    if (txn.changeAmount > 0) {
      bytes += gen.row([PosColumn(text: 'Kembali', width: 6), PosColumn(text: rp(txn.changeAmount), width: 6, styles: const PosStyles(align: PosAlign.right))]);
    }
    bytes += gen.hr();
    bytes += gen.text(footer, styles: const PosStyles(align: PosAlign.center));
    bytes += gen.barcode(Barcode.code128, txn.invoiceNo, width: 2, height: 60, feed: 1);
    bytes += gen.text(App.sponsorLine, styles: const PosStyles(align: PosAlign.center, size: PosTextSize.size1));
    bytes += gen.feed(2) + gen.cut();
    return bytes;
  }

  static Future<List<dynamic>> pairedDevices() async {
    if (!Platform.isAndroid) return const [];
    try {
      return await PrintBluetoothThermal.pairedDevices;
    } catch (_) {
      return const [];
    }
  }

  static Future<String> bluetoothPrint({
    required List<int> bytes,
    required String mac,
    int copies = 1,
  }) async {
    if (!Platform.isAndroid) {
      return 'Bluetooth thermal hanya tersedia di Android. Gunakan PDF/Printer dialog di desktop & iOS.';
    }
    try {
      final connected = await PrintBluetoothThermal.connect(macPrinterAddress: mac);
      if (!connected) return 'Gagal terhubung ke printer';
      for (int i = 0; i < copies; i++) {
        await PrintBluetoothThermal.writeBytes(Uint8List.fromList(bytes));
      }
      await PrintBluetoothThermal.disconnect;
      return 'Tercetak $copiesx';
    } catch (e) {
      return 'Print error: $e';
    }
  }

  static Future<String> testPrint(String mac, {int paperMm = 58}) async {
    final profile = await CapabilityProfile.load();
    final gen = Generator(paperMm == 80 ? PaperSize.mm80 : PaperSize.mm58, profile);
    List<int> bytes = [];
    bytes += gen.text('KASIRIN', styles: const PosStyles(align: PosAlign.center, bold: true, height: PosTextSize.size2));
    bytes += gen.text('Test Print OK', styles: const PosStyles(align: PosAlign.center));
    bytes += gen.text(App.sponsorLine, styles: const PosStyles(align: PosAlign.center));
    bytes += gen.feed(2) + gen.cut();
    return bluetoothPrint(bytes: bytes, mac: mac);
  }

  // ------------------------------------------------------------------
  // Barcode label sheet (A4 grid)
  // ------------------------------------------------------------------
  static Future<Uint8List> labelPdf(Product p, {int copies = 12}) async {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (ctx) => [
        pw.Wrap(
          spacing: 10,
          runSpacing: 10,
          children: List.generate(copies, (_) {
            return pw.Container(
              width: 150,
              padding: const pw.EdgeInsets.all(6),
              decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5)),
              child: pw.Column(children: [
                pw.Text(p.name, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold), maxLines: 1),
                pw.BarcodeWidget(barcode: bc.Barcode.ean13(), data: p.barcode, width: 130, height: 36, drawText: true),
                pw.Text(rp(p.sellPrice), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              ]),
            );
          }),
        ),
        pw.SizedBox(height: 12),
        pw.Text(App.sponsorLine, style: const pw.TextStyle(fontSize: 8, italic: true)),
      ],
    ));
    return doc.save();
  }

  // ------------------------------------------------------------------
  // Generic A4 report (daily/weekly/monthly, AI reports, closing, ledger)
  // ------------------------------------------------------------------
  static Future<Uint8List> reportPdf({
    required String title,
    required String subtitle,
    required List<(String, String)> stats,
    List<Map<String, String>> table = const [],
    List<String> tableHeader = const [],
    String narrative = '',
    String fileNameNote = '',
  }) async {
    final logo = await _asset('assets/images/logo.png');
    final doc = pw.Document();
    final dark = PdfColor.fromInt(0xFF5D4037);
    final yellow = PdfColor.fromInt(0xFFF9A825);
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => [
        pw.Row(children: [
          pw.Image(pw.MemoryImage(logo), width: 44, height: 44),
          pw.SizedBox(width: 10),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(title, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: dark)),
            pw.Text(subtitle, style: pw.TextStyle(fontSize: 10, color: PdfColor.fromInt(0xFF757575))),
          ]),
        ]),
        pw.Divider(thickness: 1, color: yellow),
        pw.SizedBox(height: 8),
        pw.Wrap(
          spacing: 8,
          runSpacing: 8,
          children: stats
              .map((s) => pw.Container(
                    width: 158,
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromInt(0xFFFFF8E1),
                      borderRadius: pw.BorderRadius.circular(8),
                      border: pw.Border.all(width: 0.5, color: PdfColor.fromInt(0xFFE0D5C8)),
                    ),
                    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      pw.Text(s.$1, style: pw.TextStyle(fontSize: 8.5, color: PdfColor.fromInt(0xFF757575))),
                      pw.Text(s.$2, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: dark)),
                    ]),
                  ))
              .toList(),
        ),
        pw.SizedBox(height: 14),
        if (narrative.isNotEmpty) ...[
          pw.Text('Ringkasan', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: dark)),
          pw.SizedBox(height: 4),
          pw.Text(narrative, style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 12),
        ],
        if (table.isNotEmpty) ...[
          pw.Text('Detail', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: dark)),
          pw.SizedBox(height: 4),
          pw.Table(
            border: pw.TableBorder.all(width: 0.5, color: PdfColor.fromInt(0xFFB0A495)),
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF9A825)),
                children: tableHeader
                    .map((h) => pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.Text(h, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))))
                    .toList(),
              ),
              ...table.map((r) => pw.TableRow(
                    children: tableHeader
                        .map((h) => pw.Padding(
                            padding: const pw.EdgeInsets.all(4),
                            child: pw.Text(r[h] ?? '', style: const pw.TextStyle(fontSize: 9))))
                        .toList(),
                  )),
            ],
          ),
        ],
        pw.SizedBox(height: 20),
        pw.Divider(thickness: 0.6),
        pw.Text(App.sponsorLine, style: pw.TextStyle(fontSize: 9, italic: true, color: dark)),
        if (fileNameNote.isNotEmpty) pw.Text(fileNameNote, style: const pw.TextStyle(fontSize: 8)),
      ],
    ));
    return doc.save();
  }

  static Future<void> shareReport(Uint8List bytes, String name) async {
    final dir = await Directory.systemTemp.createTemp('kasirin');
    final f = File('${dir.path}/$name.pdf');
    await f.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(f.path)], text: 'Laporan KASIRIN - $name');
  }
  // ------------------------------------------------------------------
  // Promo coupon (80mm)
  // ------------------------------------------------------------------
  static Future<Uint8List> couponPdf(Promo promo) async {
    final logo = await _asset('assets/images/logo.png');
    final doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat(80 * PdfPageFormat.mm, 110 * PdfPageFormat.mm),
      build: (ctx) => pw.Column(mainAxisAlignment: pw.MainAxisAlignment.center, children: [
        pw.Image(pw.MemoryImage(logo), width: 42, height: 42),
        pw.SizedBox(height: 6),
        pw.Text('KUPON PROMO', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(promo.name, style: const pw.TextStyle(fontSize: 11), textAlign: pw.TextAlign.center),
        pw.SizedBox(height: 8),
        pw.Text(promo.code, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
        pw.SizedBox(height: 6),
        pw.Text(
          promo.type == 'percent'
              ? 'Diskon ${numId(promo.value)}% (min. belanja ${rp(promo.minPurchase)})'
              : 'Potongan ${rp(promo.value)} (min. belanja ${rp(promo.minPurchase)})',
          style: const pw.TextStyle(fontSize: 9.5),
          textAlign: pw.TextAlign.center,
        ),
        pw.SizedBox(height: 10),
        pw.BarcodeWidget(barcode: bc.Barcode.code128(), data: promo.code, width: 180, height: 40, drawText: false),
        pw.SizedBox(height: 8),
        pw.Text(App.sponsorLine, style: pw.TextStyle(fontSize: 7.5, italic: true), textAlign: pw.TextAlign.center),
      ]),
    ));
    return doc.save();
  }
}

/// Deferred reference so this file compiles on all platforms while the
/// bluetooth plugin only runs on Android.
class print_bt {
  static Future<List<dynamic>> get pairedDevices => _m().pairedDevices;
  static Future<bool> connect({required String macPrinterAddress}) => _m().connect(macPrinterAddress: macPrinterAddress);
  static Future<bool> writeBytes(Uint8List bytes) => _m().writeBytes(bytes);
  static Future<void> get disconnect => _m().disconnect;
  static dynamic _m() {
    // ignore: avoid_dynamic_calls
    return _PrintBtProxy();
  }
}

class _PrintBtProxy {
  dynamic get _real {
    // Deferred load keeps non-Android builds happy.
    try {
      // ignore: implementation_imports
      final lib = 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
      throw UnsupportedError('Use PrintService.bluetoothPrint on Android ($lib)');
    } catch (_) {
      rethrow;
    }
  }

  Future<List<dynamic>> pairedDevices async => _real.pairedDevices;
  Future<bool> connect({required String macPrinterAddress}) async =>
      await _real.connect(macPrinterAddress: macPrinterAddress);
  Future<bool> writeBytes(Uint8List bytes) async => await _real.writeBytes(bytes);
  Future<void> get disconnect async => await _real.disconnect;
}
