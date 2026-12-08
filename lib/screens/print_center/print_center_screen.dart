import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/models.dart';
import '../../core/services/print_service.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 3 - Print Center: printer thermal Bluetooth, ukuran kertas
/// 58mm/80mm, jumlah salinan, tes cetak.
class PrintCenterScreen extends StatefulWidget {
  const PrintCenterScreen({super.key});

  @override
  State<PrintCenterScreen> createState() => _PrintCenterScreenState();
}

class _PrintCenterScreenState extends State<PrintCenterScreen> {
  List<Map<String, String>> _devices = <Map<String, String>>[];
  bool _btOn = false;
  bool _loading = false;
  String? _connectedMac;

  @override
  void initState() {
    super.initState();
    _refreshDevices();
  }

  Future<void> _refreshDevices() async {
    if (!PrintService.bluetoothSupported) return;
    setState(() => _loading = true);
    _btOn = await PrintService.isBluetoothEnabled();
    _devices = await PrintService.pairedDevices();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _connect(String mac, String name) async {
    final SettingsProvider settings = context.read<SettingsProvider>();
    final bool ok = await PrintService.connect(mac);
    if (!mounted) return;
    setState(() => _connectedMac = ok ? mac : null);
    if (ok) {
      await settings.setMany({'printerMac': mac, 'printerName': name});
      showSnack(context, 'Terhubung ke $name');
    } else {
      showSnack(context, 'Gagal terhubung ke $name', error: true);
    }
  }

  Future<void> _testPrint() async {
    final SettingsProvider settings = context.read<SettingsProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    if (settings.printerMac.isEmpty) {
      showSnack(context, 'Pilih printer dulu', error: true);
      return;
    }
    final bool ok = await PrintService.connect(settings.printerMac);
    if (!ok) {
      showSnack(context, 'Gagal terhubung printer', error: true);
      return;
    }
    final Sale fake = Sale(
      id: 'test',
      invoiceNo: 'TEST-${DateTime.now().millisecondsSinceEpoch % 100000}',
      cashierId: '',
      cashierName: auth.currentUserName,
      paymentMethod: 'Tunai',
      total: 25000,
      paidAmount: 50000,
      changeAmount: 25000,
      pointsEarned: 2,
      createdAt: DateTime.now().toIso8601String(),
    );
    final List<int> bytes = await PrintService.receiptBytes(
      fake,
      const <SaleItem>[],
      settings.storeName,
      settings.storeAddress,
      settings.receiptFooter,
      paperSize: settings.paperSize,
    );
    final bool sent = await PrintService.printBytes(bytes);
    if (!mounted) return;
    showSnack(context, sent ? 'Tes cetak terkirim' : 'Gagal mencetak',
        error: !sent);
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final SettingsProvider settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Print Center')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (!PrintService.bluetoothSupported)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: c.cardYellow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.border)),
              child: Text(
                'Cetak thermal Bluetooth hanya tersedia di Android. Di iOS/Desktop gunakan tombol PDF/Share pada struk dan laporan.',
                style: TextStyle(fontSize: 11.5, color: c.text, height: 1.4),
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.bluetooth,
                  color: _btOn ? c.success : c.subtext, size: 20),
              const SizedBox(width: 8),
              Text('Bluetooth: ${_btOn ? 'aktif' : 'mati/tidak didukung'}',
                  style: TextStyle(fontSize: 13, color: c.text)),
              const Spacer(),
              TextButton.icon(
                onPressed: _refreshDevices,
                icon: _loading
                    ? const SizedBox(width: 14, height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh, size: 18),
                label: const Text('Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._devices.map((Map<String, String> d) => Card(
                child: ListTile(
                  leading: Icon(Icons.print_outlined,
                      color: settings.printerMac == d['mac']
                          ? c.success
                          : c.primary),
                  title: Text(d['name'] ?? 'Printer'),
                  subtitle: Text(d['mac'] ?? ''),
                  trailing: settings.printerMac == d['mac']
                      ? StatusChip(label: 'TERPILIH', color: c.success)
                      : OutlinedButton(
                          onPressed: () => _connect(d['mac'] ?? '', d['name'] ?? ''),
                          child: const Text('Sambungkan')),
                ),
              )),
          if (PrintService.bluetoothSupported && _devices.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Belum ada printer pairing. Pair printer thermal Bluetooth di pengaturan Android lalu tekan Refresh.',
                style: TextStyle(fontSize: 12, color: c.subtext),
              ),
            ),
          const Divider(height: 28),
          const SectionHeader(title: 'Ukuran Kertas'),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment<int>(value: 58, label: Text('58 mm')),
              ButtonSegment<int>(value: 80, label: Text('80 mm')),
            ],
            selected: <int>{settings.paperSize},
            onSelectionChanged: (Set<int> s) =>
                context.read<SettingsProvider>().set('paperSize', '${s.first}'),
          ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'Jumlah Salinan'),
          Row(
            children: [
              IconButton(
                  onPressed: () => context
                      .read<SettingsProvider>()
                      .set('copies', '${(settings.copies - 1).clamp(1, 5)}'),
                  icon: const Icon(Icons.remove_circle_outline)),
              Text('${settings.copies} salinan',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                      color: c.text)),
              IconButton(
                  onPressed: () => context
                      .read<SettingsProvider>()
                      .set('copies', '${(settings.copies + 1).clamp(1, 5)}'),
                  icon: const Icon(Icons.add_circle_outline)),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _testPrint,
            icon: const Icon(Icons.print),
            label: const Text('Tes Cetak Struk'),
          ),
          const SizedBox(height: 10),
          Text(
            'Printer terpilih: ${settings.printerName.isEmpty ? '-' : settings.printerName}',
            style: TextStyle(fontSize: 12, color: c.subtext),
          ),
        ],
      ),
    );
  }
}
