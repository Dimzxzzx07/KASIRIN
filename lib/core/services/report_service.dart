import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../constants/app_constants.dart';
import '../database/database_helper.dart';
import '../models/models.dart';
import '../utils/formatters.dart';
import 'analytics_service.dart';

/// PDF generation: receipt (with invisible sponsor watermark), one-click daily
/// report, monthly report and printable vouchers. Everything is share-ready
/// for WhatsApp via the system share sheet.
class ReportService {
  static Future<pw.Document> _document() async => pw.Document();

  static Future<pw.MemoryImage> _logo() async {
    final ByteData data =
        await rootBundle.load('assets/images/logo_ambalan.png');
    return pw.MemoryImage(data.buffer.asUint8List());
  }

  /// Thin transparent watermark stacked under the receipt/report content:
  /// Ambalan logo + "SMK TRI DHARMA 2 BOGOR".
  static pw.Widget watermark(pw.MemoryImage logo) {
    return pw.Positioned(
      left: 0,
      top: 110,
      child: pw.Opacity(
        opacity: 0.06,
        child: pw.Transform.rotate(
          angle: 0.35,
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Image(logo, width: 120, height: 120),
              pw.SizedBox(height: 8),
              pw.Text(
                AppConstants.watermarkText,
                style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.brown900),
              ),
              pw.Text(
                AppConstants.sponsorName,
                style: pw.TextStyle(fontSize: 11, color: PdfColors.brown900),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Future<pw.Widget> _header(
      String storeName, String storeAddress, String title) async {
    final pw.MemoryImage logo = await _logo();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Image(logo, width: 56, height: 56),
        pw.SizedBox(height: 4),
        pw.Text(storeName,
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
        pw.Text(storeAddress, style: pw.TextStyle(fontSize: 10)),
        pw.SizedBox(height: 6),
        pw.Text(title, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text(AppConstants.sponsorFull,
            style: pw.TextStyle(fontSize: 8, color: PdfColors.brown700)),
        pw.SizedBox(height: 10),
      ],
    );
  }

  static Future<String> storeName() async => ((await DatabaseHelper.instance
              .raw("SELECT value FROM settings WHERE key = 'storeName'"))
          .first['value'] ?? 'KASIRIN') as String;

  static Future<String> storeAddress() async => ((await DatabaseHelper.instance
              .raw("SELECT value FROM settings WHERE key = 'storeAddress'"))
          .first['value'] ?? '') as String;

  static Future<String> receiptFooter() async => ((await DatabaseHelper.instance
              .raw("SELECT value FROM settings WHERE key = 'receiptFooter'"))
          .first['value'] ?? 'Terimakasih atas kunjungan anda!') as String;

  // ------------------------------------------------------------------
  // RECEIPT PDF (thermal-width style, watermark background, barcode)
  // ------------------------------------------------------------------
  static Future<List<int>> receiptPdfBytes(Sale sale, List<SaleItem> items) async {
    final pw.Document doc = await _document();
    final pw.MemoryImage logo = await _logo();
    final String store = await storeName();
    final String address = await storeAddress();
    final String footer = await receiptFooter();

    final pw.Widget content = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Center(child: pw.Image(logo, width: 64, height: 64)),
        pw.SizedBox(height: 4),
        pw.Center(child: pw.Text(store,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold))),
        pw.Center(child: pw.Text(address,
            style: pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.center)),
        pw.SizedBox(height: 8),
        pw.Divider(thickness: 1),
        _row('No invoice:', sale.invoiceNo, bold: true),
        _row('Tanggal:', Fmt.date(sale.dt)),
        _row('Waktu:', Fmt.time(sale.dt)),
        _row('Kasir:', sale.cashierName),
        _row('Metode:', sale.paymentMethod),
        pw.SizedBox(height: 6),
        pw.Text('Produk:',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        for (final SaleItem it in items)
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(it.productName, style: pw.TextStyle(fontSize: 9)),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('  ${Fmt.num2(it.qty)} x ${Fmt.rp(it.unitPrice)}',
                    style: pw.TextStyle(fontSize: 9)),
                pw.Text(Fmt.rp(it.subtotal), style: pw.TextStyle(fontSize: 9)),
              ],
            ),
          ]),
        pw.SizedBox(height: 6),
        pw.Divider(thickness: 1),
        _row('Total:', Fmt.rp(sale.total), bold: true),
        _row('PPN:', Fmt.rp(sale.ppnAmount)),
        if (sale.adminFee > 0) _row('Biaya admin:', Fmt.rp(sale.adminFee)),
        if (sale.discount > 0) _row('Diskon:', '-${Fmt.rp(sale.discount)}'),
        if (sale.paymentMethod == AppConstants.payDebt) ...[
          _row('Cicilan:', Fmt.rp(sale.paidAmount)),
          _row('Sisa kasbon:', Fmt.rp(sale.total - sale.paidAmount)),
        ] else ...[
          _row('Bayar:', Fmt.rp(sale.paidAmount)),
          _row('Kembali:', Fmt.rp(sale.changeAmount)),
        ],
        _row('Poin:', sale.pointsEarned > 0 ? '+${sale.pointsEarned}' : '-'),
        pw.Divider(thickness: 1),
        pw.SizedBox(height: 6),
        pw.Center(child: pw.Text('"$footer"', style: pw.TextStyle(fontSize: 9))),
        pw.SizedBox(height: 10),
        pw.Center(
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.code128(),
            data: sale.invoiceNo,
            width: 150,
            height: 42,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Center(child: pw.Text(AppConstants.sponsorShort,
            style: pw.TextStyle(
                fontSize: 8, fontStyle: pw.FontStyle.italic, color: PdfColors.brown800))),
      ],
    );

    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(210, 420, marginAll: 12),
        build: (pw.Context ctx) => pw.Stack(
          children: [
            watermark(logo),
            content,
          ],
        ),
      ),
    );
    return doc.save();
  }

  static Future<File> saveReceiptPdf(Sale sale, List<SaleItem> items) async {
    final List<int> bytes = await receiptPdfBytes(sale, items);
    final Directory dir = await Directory.systemTemp.createTemp('kasirin');
    final File file = File('${dir.path}/${sale.invoiceNo}.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }

  static Future<void> shareReceiptPdf(Sale sale, List<SaleItem> items) async {
    final File f = await saveReceiptPdf(sale, items);
    await Share.shareXFiles(
        [XFile(f.path, mimeType: 'application/pdf')],
        text: 'Struk ${sale.invoiceNo} - KASIRIN');
  }

  // ------------------------------------------------------------------
  // ONE-CLICK DAILY REPORT / MONTHLY REPORT
  // ------------------------------------------------------------------
  static Future<File> dailyReportFile(DateTime day,
      {Map<String, dynamic>? stats, String? aiNarrative}) async {
    final pw.Document doc = pw.Document();
    final pw.MemoryImage logo = await _logo();
    final Map<String, dynamic> s = stats ?? await _dayStats(day);

    final pw.Widget headerW =
        await _header(await storeName(), await storeAddress(),
            'Laporan Harian - ${Fmt.dateFull(day)}');
    final List<List<String>> tops = await _topProducts();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (pw.Context ctx) => [
        headerW,
        pw.Stack(
          children: [
            watermark(logo),
            pw.Column(children: [
              _sectionTitle('Ringkasan Keuangan'),
              _kvTable([
                ['Omzet', Fmt.rp(s['omzet'])],
                ['Laba (setelah modal & biaya)', Fmt.rp(s['profit'])],
                ['Jumlah Transaksi', '${s['count']}'],
                ['Tunai', Fmt.rp(s['cash'])],
                ['QRIS', Fmt.rp(s['qris'] ?? 0)],
                ['Kasbon', Fmt.rp(s['debt'] ?? 0)],
                ['Pengeluaran', Fmt.rp(s['expenses'])],
                ['Saldo Kas Sistem', Fmt.rp(s['systemCash'] ?? 0)],
              ]),
              pw.SizedBox(height: 16),
              _sectionTitle('Produk Terlaris (30 hari)'),
              _table(tops),
              pw.SizedBox(height: 16),
              if (aiNarrative != null && aiNarrative.isNotEmpty) ...[
                _sectionTitle('Insight AI (Gemini)'),
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.amber),
                    borderRadius: pw.BorderRadius.circular(8),
                    color: PdfColors.amber100,
                  ),
                  child: pw.Text(aiNarrative, style: pw.TextStyle(fontSize: 10)),
                ),
                pw.SizedBox(height: 16),
              ],
              pw.SizedBox(height: 12),
              pw.Center(child: pw.Text(AppConstants.sponsorShort,
                  style: pw.TextStyle(
                      fontSize: 9,
                      fontStyle: pw.FontStyle.italic,
                      color: PdfColors.brown800))),
            ]),
          ],
        ),
      ],
    ));

    final Directory dir = await Directory.systemTemp.createTemp('kasirin');
    final File file = File(
        '${dir.path}/Laporan-Harian-${day.year}${Fmt.two(day.month)}${Fmt.two(day.day)}.pdf');
    await file.writeAsBytes(await doc.save());
    return file;
  }

  static Future<void> shareDailyReport(DateTime day, {String? aiNarrative}) async {
    final Map<String, dynamic> stats = await _dayStats(day);
    final File f = await dailyReportFile(day, stats: stats, aiNarrative: aiNarrative);
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/pdf')],
        text: 'Laporan harian ${Fmt.date(day)} - KASIRIN');
  }

  static Future<File> monthlyReportFile(DateTime month) async {
    final pw.Document doc = pw.Document();
    final pw.MemoryImage logo = await _logo();
    final List<Map<String, dynamic>> series =
        await AnalyticsService.dailySeries(30);
    double omzet = 0, profit = 0, expenses = 0;
    int count = 0;
    for (final Map<String, dynamic> r in series) {
      omzet += (r['omzet'] ?? 0) as num;
      profit += (r['profit'] ?? 0) as num;
      expenses += (r['expenses'] ?? 0) as num;
      count += (r['count'] ?? 0) as int;
    }

    final pw.Widget headerW =
        await _header(await storeName(), await storeAddress(),
            'Laporan Bulanan - ${Fmt.date(month)}');
    final List<List<String>> tops = await _topProducts();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (pw.Context ctx) => [
        headerW,
        pw.Stack(children: [
          watermark(logo),
          pw.Column(children: [
            _sectionTitle('Ringkasan 30 Hari Terakhir'),
            _kvTable([
              ['Total Omzet', Fmt.rp(omzet)],
              ['Total Laba', Fmt.rp(profit)],
              ['Total Pengeluaran', Fmt.rp(expenses)],
              ['Jumlah Transaksi', '$count'],
            ]),
            pw.SizedBox(height: 16),
            _sectionTitle('Penjualan Harian'),
            _table(series
                .map((Map<String, dynamic> r) => [
                      Fmt.date(r['date'] as DateTime),
                      Fmt.rp(r['omzet']),
                      Fmt.rp(r['profit']),
                      Fmt.rp(r['expenses']),
                      '${r['count']}',
                    ])
                .toList(),
                header: const ['Tanggal', 'Omzet', 'Laba', 'Pengeluaran', 'Trx']),
            pw.SizedBox(height: 16),
            _sectionTitle('Produk Terlaris (30 hari)'),
            _table(tops),
            pw.SizedBox(height: 16),
            pw.Center(child: pw.Text(AppConstants.sponsorShort,
                style: pw.TextStyle(
                    fontSize: 9,
                    fontStyle: pw.FontStyle.italic,
                    color: PdfColors.brown800))),
          ]),
        ]),
      ],
    ));
    final Directory dir = await Directory.systemTemp.createTemp('kasirin');
    final File file =
        File('${dir.path}/Laporan-Bulanan-${month.year}${Fmt.two(month.month)}.pdf');
    await file.writeAsBytes(await doc.save());
    return file;
  }

  static Future<void> shareMonthlyReport(DateTime month) async {
    final File f = await monthlyReportFile(month);
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/pdf')],
        text: 'Laporan bulanan KASIRIN');
  }

  // ------------------------------------------------------------------
  // VOUCHER PDF
  // ------------------------------------------------------------------
  static Future<File> voucherPdf(Promo promo) async {
    final pw.Document doc = pw.Document();
    final pw.MemoryImage logo = await _logo();
    doc.addPage(pw.Page(
      pageFormat: const PdfPageFormat(220, 300, marginAll: 14),
      build: (pw.Context ctx) => pw.Stack(children: [
        watermark(logo),
        pw.Column(children: [
          pw.Center(child: pw.Image(logo, width: 46, height: 46)),
          pw.Text('VOUCHER KASIRIN',
              style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 1.5, color: PdfColors.brown700)),
            child: pw.Column(children: [
              pw.Text(promo.code,
                  style: pw.TextStyle(
                      fontSize: 20, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 4),
              pw.Text(
                  promo.type == 'percent'
                      ? 'Diskon ${promo.value.toStringAsFixed(0)}%'
                      : 'Diskon ${Fmt.rp(promo.value)}',
                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            ]),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Min. belanja ${Fmt.rp(promo.minPurchase)}',
              style: pw.TextStyle(fontSize: 9)),
          if (promo.maxDiscount > 0)
            pw.Text('Max diskon ${Fmt.rp(promo.maxDiscount)}',
                style: pw.TextStyle(fontSize: 9)),
          if (promo.activeUntil.isNotEmpty)
            pw.Text('Berlaku s.d. ${Fmt.date(DateTime.parse(promo.activeUntil))}',
                style: pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 10),
          pw.BarcodeWidget(
              barcode: pw.Barcode.code128(), data: promo.code, width: 140, height: 40),
          pw.SizedBox(height: 8),
          pw.Text(AppConstants.sponsorShort,
              style: pw.TextStyle(
                  fontSize: 7,
                  fontStyle: pw.FontStyle.italic,
                  color: PdfColors.brown800)),
        ]),
      ]),
    ));
    final Directory dir = await Directory.systemTemp.createTemp('kasirin');
    final File file = File('${dir.path}/Voucher-${promo.code}.pdf');
    await file.writeAsBytes(await doc.save());
    return file;
  }

  static Future<void> shareVoucherPdf(Promo promo) async {
    final File f = await voucherPdf(promo);
    await Share.shareXFiles([XFile(f.path, mimeType: 'application/pdf')],
        text: 'Voucher ${promo.code} dari KASIRIN');
  }

  // ------------------------------------------------------------------
  // Helpers
  // ------------------------------------------------------------------
  static pw.Widget _row(String label, String value, {bool bold = false}) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 9)),
        pw.Text(value, style: pw.TextStyle(fontSize: 9)),
      ],
    );
  }

  static pw.Widget _sectionTitle(String t) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 6),
        child: pw.Text(t,
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
      );

  static pw.Widget _kvTable(List<List<String>> rows) => pw.Table(
        border: pw.TableBorder.all(color: PdfColors.brown300, width: 0.5),
        children: rows
            .map((List<String> r) => pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.amber100),
                  children: [
                    pw.Padding(
                        padding: const pw.EdgeInsets.all(6),
                        child: pw.Text(r[0],
                            style: pw.TextStyle(
                                fontSize: 9, fontWeight: pw.FontWeight.bold))),
                    pw.Padding(
                        padding: const pw.EdgeInsets.all(6),
                        child: pw.Text(r[1], style: pw.TextStyle(fontSize: 9))),
                  ],
                ))
            .toList(),
      );

  static pw.Widget _table(List<List<String>> rows,
      {List<String> header = const ['Nama', 'Qty', 'Omzet', 'Laba']}) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.brown300, width: 0.5),
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.amber200),
          children: header
              .map((String h) => pw.Padding(
                    padding: const pw.EdgeInsets.all(5),
                    child: pw.Text(h,
                        style: pw.TextStyle(
                            fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  ))
              .toList(),
        ),
        ...rows.map((List<String> r) => pw.TableRow(
              children: r
                  .map((String c) => pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(c, style: pw.TextStyle(fontSize: 9)),
                      ))
                  .toList(),
            )),
      ],
    );
  }

  static Future<List<List<String>>> _topProducts() async {
    final List<Map<String, dynamic>> top =
        await AnalyticsService.topProducts(30, 10);
    return top
        .map((Map<String, dynamic> r) => [
              (r['name'] ?? '') as String,
              Fmt.num2((r['qty'] ?? 0) as num),
              Fmt.rp((r['revenue'] ?? 0) as num),
              Fmt.rp((r['profit'] ?? 0) as num),
            ])
        .toList();
  }

  static Future<Map<String, dynamic>> _dayStats(DateTime day) async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance.raw(
      "SELECT COALESCE(SUM(CASE WHEN status != 'void' THEN total ELSE 0 END), 0) AS omzet, "
      "COALESCE(SUM(CASE WHEN status != 'void' THEN total - capitalTotal - adminFee ELSE 0 END), 0) AS profit, "
      "COALESCE(SUM(CASE WHEN paymentMethod = 'Tunai' AND status != 'void' THEN total ELSE 0 END), 0) AS cash, "
      "COALESCE(SUM(CASE WHEN paymentMethod = 'QRIS' AND status != 'void' THEN total ELSE 0 END), 0) AS qris, "
      "COALESCE(SUM(CASE WHEN paymentMethod = 'Kasbon' AND status != 'void' THEN total ELSE 0 END), 0) AS debt, "
      "COUNT(*) AS count FROM transactions WHERE date(createdAt) = date(?)",
      [day.toIso8601String()],
    );
    final List<Map<String, dynamic>> exp = await DatabaseHelper.instance.raw(
      'SELECT COALESCE(SUM(amount), 0) AS amount FROM expenses WHERE date(createdAt) = date(?)',
      [day.toIso8601String()],
    );
    final double cash = await AnalyticsService.systemCashBalance();
    return {
      'omzet': (rows.first['omzet'] ?? 0) as num,
      'profit': (rows.first['profit'] ?? 0) as num,
      'cash': (rows.first['cash'] ?? 0) as num,
      'qris': (rows.first['qris'] ?? 0) as num,
      'debt': (rows.first['debt'] ?? 0) as num,
      'count': (rows.first['count'] ?? 0) as int,
      'expenses': (exp.first['amount'] ?? 0) as num,
      'systemCash': cash,
    };
  }
}
