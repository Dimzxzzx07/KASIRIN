import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../data/repo.dart';
import '../../services/qris_service.dart';
import '../../widgets/common.dart';

/// QRIS integration config: provider (Gapura Dana / Midtrans / Order
/// Kuota), API endpoint, key, merchant id and admin fee. Without a
/// configured gateway the app runs QRIS in clearly-labelled demo mode.
class QrisSettingsScreen extends StatefulWidget {
  const QrisSettingsScreen({super.key});
  @override
  State<QrisSettingsScreen> createState() => _QrisSettingsScreenState();
}

class _QrisSettingsScreenState extends State<QrisSettingsScreen> {
  String _provider = 'gapura';
  final _url = TextEditingController();
  final _key = TextEditingController();
  final _merchant = TextEditingController();
  final _fee = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cfg = await QrisService.config();
    if (!mounted) return;
    setState(() {
      _provider = cfg['provider'] ?? 'gapura';
      _url.text = cfg['api_url'] ?? '';
      _key.text = cfg['api_key'] ?? '';
      _merchant.text = cfg['merchant_id'] ?? '';
      _fee.text = cfg['admin_fee'] ?? '0';
      _loading = false;
    });
  }

  Future<void> _save() async {
    await R.i.setSetting(SK.qrisProvider, _provider);
    await R.i.setSetting(SK.qrisApiUrl, _url.text.trim());
    await R.i.setSetting(SK.qrisApiKey, _key.text.trim());
    await R.i.setSetting(SK.qrisMerchantId, _merchant.text.trim());
    await R.i.setSetting(SK.qrisAdminFee, (double.tryParse(_fee.text) ?? 0).toStringAsFixed(0));
    await R.i.logAudit('QRIS_CONFIG', '$_provider, url: ${_url.text.trim()}');
    if (mounted) toast(context, 'Konfigurasi QRIS tersimpan');
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(appBar: AppBar(title: const Text('Integrasi QRIS')), body: const Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Integrasi QRIS')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF332622) : const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Status pembayaran QRIS mengikuti WEBHOOK/status resmi gateway — bukan konfirmasi manual. '
              'Tanpa konfigurasi gateway, tersedia Mode Demo agar toko tetap bisa jalan.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 14),
          const Text('Penyedia Gateway', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'gapura', label: Text('Gapura Dana')),
              ButtonSegment(value: 'midtrans', label: Text('Midtrans')),
              ButtonSegment(value: 'orderkuota', label: Text('Order Kuota')),
            ],
            selected: {_provider},
            onSelectionChanged: (s) => setState(() => _provider = s.first),
          ),
          const SizedBox(height: 12),
          TextField(controller: _url, decoration: const InputDecoration(labelText: 'API Gateway URL (mis: https://api.provider.com/v1)')),
          const SizedBox(height: 8),
          TextField(controller: _key, obscureText: true, decoration: const InputDecoration(labelText: 'API Key / Secret')),
          const SizedBox(height: 8),
          TextField(controller: _merchant, decoration: const InputDecoration(labelText: 'Merchant ID')),
          const SizedBox(height: 8),
          TextField(controller: _fee, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Biaya admin per transaksi (Rp) — tercetak di struk')),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('Simpan')),
          const SponsorFooter(),
        ],
      ),
    );
  }
}
