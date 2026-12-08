import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/models/models.dart';
import '../../core/services/print_service.dart';
import '../../core/services/report_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/settings_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/common_widgets.dart';
import '../main_shell.dart';

/// Receipt screen: thermal-width preview with the thin transparent sponsor
/// watermark behind the text, Bluetooth thermal printing and PDF sharing.
class ReceiptScreen extends StatefulWidget {
  final Sale sale;
  const ReceiptScreen({super.key, required this.sale});

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  List<SaleItem> _items = <SaleItem>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final TransactionProvider tx = context.read<TransactionProvider>();
    final List<SaleItem> items = await tx.itemsOf(widget.sale.id);
    if (!mounted) return;
    setState(() => _items = items);
  }

  Future<void> _print() async {
    final SettingsProvider settings = context.read<SettingsProvider>();
    if (!PrintService.bluetoothSupported) {
      showSnack(context,
          'Cetak Bluetooth hanya tersedia di Android. Gunakan tombol PDF/Share untuk iOS & Desktop.',
          error: true);
      return;
    }
    if (settings.printerMac.isEmpty) {
      showSnack(context,
          'Belum ada printer tersambung. Atur di Print Center.', error: true);
      return;
    }
    final bool connected =
        await PrintService.connect(settings.printerMac);
    if (!connected) {
      if (!mounted) return;
      showSnack(context, 'Gagal terhubung ke ${settings.printerName}.',
          error: true);
      return;
    }
    final List<int> bytes = await PrintService.receiptBytes(
      widget.sale,
      _items,
      settings.storeName,
      settings.storeAddress,
      settings.receiptFooter,
      paperSize: settings.paperSize,
    );
    for (int i = 0; i < settings.copies; i++) {
      await PrintService.printBytes(bytes);
    }
    if (!mounted) return;
    showSnack(context, 'Struk dikirim ke printer (x${settings.copies})');
  }

  Future<void> _sharePdf() async {
    await ReportService.shareReceiptPdf(widget.sale, _items);
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final Sale s = widget.sale;
    final SettingsProvider settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text('Struk ${s.invoiceNo}'),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
              tooltip: 'Cetak Thermal (Bluetooth)',
              onPressed: _print,
              icon: const Icon(Icons.print)),
          IconButton(
              tooltip: 'PDF / Share WhatsApp',
              onPressed: _sharePdf,
              icon: const Icon(Icons.share)),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Thermal-style receipt preview with background watermark
              Container(
                width: 320,
                constraints: const BoxConstraints(maxWidth: 360),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4)),
                  ],
                ),
                child: Stack(
                  children: [
                    // invisible watermark behind the transaction text
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: 0.07,
                          child: Transform.rotate(
                            angle: -0.3,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                      'assets/images/logo_ambalan.png',
                                      width: 130, height: 130),
                                  const Text(
                                    AppConstants.watermarkText,
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF3E2723)),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(
                            child: Icon(Icons.storefront,
                                size: 40, color: Color(0xFF5D4037)),
                          ),
                          Center(
                              child: Text(settings.storeName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                      color: Color(0xFF3E2723)))),
                          Center(
                              child: Text(settings.storeAddress,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 10, color: Color(0xFF6D4C41)))),
                          const Divider(),
                          _r('No invoice:', s.invoiceNo, bold: true),
                          _r('Tanggal:', Fmt.date(s.dt)),
                          _r('Waktu:', Fmt.time(s.dt)),
                          _r('Kasir:', s.cashierName),
                          _r('Metode:', s.paymentMethod),
                          const Divider(),
                          const Text('Produk:',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                  color: Color(0xFF3E2723))),
                          ..._items.map((SaleItem it) => Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(it.productName,
                                      style: const TextStyle(fontSize: 11)),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                          '  ${Fmt.num2(it.qty)} x ${Fmt.rp(it.unitPrice)}',
                                          style: const TextStyle(fontSize: 11)),
                                      Text(Fmt.rp(it.subtotal),
                                          style: const TextStyle(fontSize: 11)),
                                    ],
                                  ),
                                ],
                              )),
                          const Divider(),
                          _r('Total:', Fmt.rp(s.total), bold: true),
                          _r('PPN:', Fmt.rp(s.ppnAmount)),
                          if (s.adminFee > 0)
                            _r('Biaya admin:', Fmt.rp(s.adminFee)),
                          if (s.discount > 0)
                            _r('Diskon:', '-${Fmt.rp(s.discount)}'),
                          if (s.paymentMethod == AppConstants.payDebt) ...[
                            _r('Cicilan:', Fmt.rp(s.paidAmount)),
                            _r('Sisa kasbon:', Fmt.rp(s.total - s.paidAmount)),
                          ] else ...[
                            _r('Bayar:', Fmt.rp(s.paidAmount)),
                            _r('Kembali:', Fmt.rp(s.changeAmount)),
                          ],
                          _r('Poin:',
                              s.pointsEarned > 0 ? '+${s.pointsEarned}' : '-'),
                          const Divider(),
                          const SizedBox(height: 6),
                          Center(
                            child: Text(
                                '"${settings.receiptFooter}"',
                                style: const TextStyle(
                                    fontSize: 10,
                                    fontStyle: FontStyle.italic)),
                          ),
                          const SizedBox(height: 10),
                          const Center(
                            child: Icon(Icons.qr_code_2, size: 56,
                                color: Color(0xFF3E2723)),
                          ),
                          Center(
                              child: Text(s.invoiceNo,
                                  style: const TextStyle(fontSize: 9))),
                          const SizedBox(height: 8),
                          const Center(
                            child: Text(AppConstants.sponsorShort,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 8.5,
                                    fontStyle: FontStyle.italic,
                                    color: Color(0xFF5D4037))),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (s.paymentMethod == AppConstants.payDebt)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                      'Kasbon tercatat atas nama ${s.customerName}. Cicilan dapat dibayar bertahap lewat menu Pelanggan > Kasbon.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11.5, color: c.subtext)),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => Navigator.of(context)
                    .pushAndRemoveUntil(MaterialPageRoute<void>(
                        builder: (BuildContext cc) => const MainShell()),
                    (Route<dynamic> r) => false),
                icon: const Icon(Icons.point_of_sale),
                label: const Text('Kembali ke Kasir'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _r(String label, String value, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 11,
                color: const Color(0xFF3E2723),
                fontWeight: bold ? FontWeight.w800 : FontWeight.w400)),
        Text(value,
            style: TextStyle(
                fontSize: 11,
                color: const Color(0xFF3E2723),
                fontWeight: bold ? FontWeight.w800 : FontWeight.w400)),
      ],
    );
  }
}
