import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../data/repo.dart';
import '../../services/print_service.dart';
import '../../widgets/common.dart';

/// Print Center: paper width (58/80mm), copies, paired bluetooth printers,
/// test print. Desktop/iOS use the PDF print dialog instead of bluetooth.
class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});
  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen> {
  int _paper = 58;
  int _copies = 1;
  List<dynamic> _devices = [];
  String _selectedMac = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _paper = await R.i.getInt(SK.paperWidth, 58);
    _copies = await R.i.getInt(SK.receiptCopies, 1);
    _devices = await PrintService.pairedDevices();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Print Center')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                const Text('Kertas Struk', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 6),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 58, label: Text('58mm')),
                    ButtonSegment(value: 80, label: Text('80mm')),
                  ],
                  selected: {_paper},
                  onSelectionChanged: (s) async {
                    await R.i.setSetting(SK.paperWidth, '${s.first}');
                    setState(() => _paper = s.first);
                  },
                ),
                const SizedBox(height: 14),
                ListTile(
                  title: const Text('Jumlah cetakan per transaksi'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(onPressed: () async {
                      if (_copies > 1) {
                        await R.i.setSetting(SK.receiptCopies, '${_copies - 1}');
                        setState(() => _copies--);
                      }
                    }, icon: const Icon(Icons.remove_circle_outline)),
                    Text('$_copies', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    IconButton(onPressed: () async {
                      await R.i.setSetting(SK.receiptCopies, '${_copies + 1}');
                      setState(() => _copies++);
                    }, icon: const Icon(Icons.add_circle_outline)),
                  ]),
                ),
                const SectionTitle('Printer Bluetooth (Android)'),
                if (_devices.isEmpty)
                  const EmptyState(
                    icon: Icons.bluetooth_disabled,
                    title: 'Tidak ada printer terpasang',
                    subtitle: 'Pasangkan printer thermal di pengaturan Bluetooth Android, lalu buka halaman ini lagi. Di desktop/iOS gunakan tombol "Printer" pada struk (dialog cetak PDF).',
                  )
                else
                  ..._devices.map((d) {
                    final name = (d as dynamic).name as String? ?? 'Printer';
                    final mac = (d as dynamic).macAddress as String? ?? '';
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.print),
                        title: Text(name),
                        subtitle: Text(mac),
                        trailing: TextButton(
                          onPressed: () async {
                            final res = await PrintService.testPrint(mac, paperMm: _paper);
                            if (mounted) toast(context, res);
                          },
                          child: const Text('Test'),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Muat Ulang Perangkat')),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Format struk', style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      const Text(
                        'Logo > nama & alamat toko > No. invoice > tanggal/jam, kasir, metode bayar > daftar produk > Subtotal/Diskon/PPN/Biaya admin > Total > Bayar/Kembali > Cicilan kasbon > Poin > ucapan terima kasih > barcode invoice > watermark sponsor > baris "Sponsored by".',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      Text('Watermark "${App.sponsorName}" dicetak transparan di PDF & struk.', style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic)),
                    ]),
                  ),
                ),
                const SponsorFooter(),
              ],
            ),
    );
  }
}
