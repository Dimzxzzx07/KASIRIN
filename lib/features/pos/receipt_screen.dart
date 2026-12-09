import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../services/print_service.dart';
import '../../widgets/common.dart';
import '../home/home_screen.dart';

/// After-sale receipt preview: bluetooth thermal print, PDF share
/// (WhatsApp-ready), system print dialog and finish.
class ReceiptScreen extends StatefulWidget {
  final Txn txn;
  final List<TxnItem> items;
  final String? kasbonName;
  final double? kasbonRemaining;
  final String? kasbonDue;
  const ReceiptScreen({super.key, required this.txn, required this.items, this.kasbonName, this.kasbonRemaining, this.kasbonDue});
  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  Uint8List? _pdf;
  StoreModel? _store;
  int _paper = 58;
  int _copies = 1;
  double _pointsEarned = 0;
  String _footerText = 'Terima kasih, sampai jumpa lagi!';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _store = await R.i.activeStore();
    _paper = await R.i.getInt(SK.paperWidth, 58);
    _copies = await R.i.getInt(SK.receiptCopies, 1);
    final rate = await R.i.getDouble('point_rate', 10000);
    _pointsEarned = rate > 0 ? (widget.txn.total / rate).floorToDouble() : 0.0;
    _footerText = await R.i.getSetting(SK.receiptFooter) ?? 'Terima kasih, sampai jumpa lagi!';
    final pdf = await PrintService.receiptPdf(
      txn: widget.txn,
      items: widget.items,
      storeName: _store?.name ?? 'KASIRIN',
      storeAddress: _store?.address ?? '',
      storePhone: _store?.phone ?? '',
      pointsEarned: _pointsEarned,
      kasbonName: widget.kasbonName,
      kasbonRemaining: widget.kasbonRemaining,
      kasbonDue: widget.kasbonDue,
      footer: await R.i.getSetting(SK.receiptFooter) ?? 'Terima kasih, sampai jumpa lagi!',
      paperMm: _paper,
    );
    if (!mounted) return;
    setState(() => _pdf = pdf);
  }

  Future<void> _printBluetooth() async {
    if (!Platform.isAndroid) {
      toast(context, 'Bluetooth thermal hanya di Android. Gunakan PDF atau dialog printer.');
      return;
    }
    final devices = await PrintService.pairedDevices();
    if (!mounted) return;
    if (devices.isEmpty) {
      toast(context, 'Tidak ada printer bluetooth terpasang. Pasang di Pengaturan > Print Center.');
      return;
    }
    final bytes = await PrintService.buildEscPos(
      txn: widget.txn, items: widget.items,
      storeName: _store?.name ?? 'KASIRIN',
      storeAddress: _store?.address ?? '', storePhone: _store?.phone ?? '',
      paperMm: _paper,
      footer: await R.i.getSetting(SK.receiptFooter) ?? 'Terima kasih!',
    );
    if (!mounted) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Pilih Printer'),
        children: devices.map((d) {
          final name = (d as dynamic).name as String? ?? 'Printer';
          final mac = (d as dynamic).macAddress as String? ?? '';
          return SimpleDialogOption(onPressed: () => Navigator.pop(ctx, mac), child: Text(name));
        }).toList(),
      ),
    );
    if (picked == null) return;
    final res = await PrintService.bluetoothPrint(bytes: bytes, mac: picked, copies: _copies);
    if (mounted) toast(context, res);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.txn;
    return Scaffold(
      appBar: AppBar(title: Text('Struk ${t.invoiceNo}')),
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF332622) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Image.asset('assets/images/logo.png', width: 44, height: 44),
                const SizedBox(height: 6),
                Text((_store?.name ?? 'KASIRIN').toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                if ((_store?.address ?? '').isNotEmpty) Text(_store!.address, style: const TextStyle(fontSize: 10)),
                if ((_store?.phone ?? '').isNotEmpty) Text('Telp: ${_store!.phone}', style: const TextStyle(fontSize: 10)),
                const Divider(),
                _r('No', t.invoiceNo, bold: true),
                _r('Tanggal', fmtDateTime(DateTime.parse(t.createdAt))),
                _r('Kasir', t.cashier),
                _r('Pembayaran', t.paymentType.toUpperCase()),
                const Divider(),
                ...widget.items.map((it) => Column(children: [
                      Align(alignment: Alignment.centerLeft, child: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5))),
                      _r('${it.qty} x ${rp(it.price)}', rp(it.subtotal), size: 10.5),
                    ])),
                const Divider(),
                _r('Subtotal', rp(t.subtotal), size: 10.5),
                if (t.discount > 0) _r('Diskon', '- ${rp(t.discount)}', size: 10.5),
                if (t.tax > 0) _r('PPN', rp(t.tax), size: 10.5),
                if (t.adminFee > 0) _r('Admin QRIS', rp(t.adminFee), size: 10.5),
                _r('TOTAL', rp(t.total), bold: true, size: 13),
                _r('Bayar', rp(t.paid), size: 10.5),
                if (t.changeAmount > 0) _r('Kembali', rp(t.changeAmount), size: 10.5),
                if (widget.kasbonName != null) ...[
                  const Divider(),
                  _r('Cicilan (Kasbon)', widget.kasbonName!, bold: true),
                  _r('Sisa hutang', rp(widget.kasbonRemaining ?? 0), size: 10.5),
                ],
                if (_pointsEarned > 0) _r('Poin didapat', '+${numId(_pointsEarned)}', size: 10.5),
                const Divider(),
                Text(_footerText, style: const TextStyle(fontSize: 10.5), textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(App.sponsorLine, style: TextStyle(fontSize: 9, fontStyle: FontStyle.italic, color: Theme.of(context).colorScheme.primary), textAlign: TextAlign.center),
              ]),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(child: ElevatedButton.icon(onPressed: _printBluetooth, icon: const Icon(Icons.bluetooth), label: const Text('BT Print'))),
              const SizedBox(width: 8),
              Expanded(child: ElevatedButton.icon(
                onPressed: _pdf == null ? null : () => PrintService.shareReceiptPdf(_pdf!, t.invoiceNo),
                icon: const Icon(Icons.share), label: const Text('PDF/WA'),
              )),
              const SizedBox(width: 8),
              Expanded(child: ElevatedButton.icon(
                onPressed: _pdf == null ? null : () => PrintService.printPdfDialog(_pdf!, t.invoiceNo),
                icon: const Icon(Icons.print), label: const Text('Printer'),
              )),
            ]),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () {
                Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomeShell()), (r) => false);
              }, child: const Text('Selesai - Transaksi Baru')),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _r(String k, String v, {bool bold = false, double size = 11}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(k, style: TextStyle(fontSize: size, fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
      Flexible(child: Text(v, style: TextStyle(fontSize: size, fontWeight: bold ? FontWeight.w800 : FontWeight.w500), textAlign: TextAlign.right)),
    ]);
  }
}
