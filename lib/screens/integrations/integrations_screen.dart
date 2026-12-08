import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/gemini_service.dart';
import '../../core/services/payment_gateway_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 3 - Integrasi API: QRIS gateway configuration (Gapura Dana,
/// Midtrans, Order Kuota) + Gemini AI key + offline sync queue management.
class IntegrationsScreen extends StatefulWidget {
  const IntegrationsScreen({super.key});

  @override
  State<IntegrationsScreen> createState() => _IntegrationsScreenState();
}

class _IntegrationsScreenState extends State<IntegrationsScreen> {
  bool _online = true;
  int _pending = 0;
  List<Map<String, dynamic>> _queue = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    _online = await SyncService.isOnline();
    _pending = await SyncService.pendingCount();
    _queue = await SyncService.pending();
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final SettingsProvider settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Integrasi API & Sinkronisasi')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Gemini AI
          const SectionHeader(title: 'Gemini AI (Asisten KASIRIN)'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      settings.hasGeminiKey
                          ? 'API key terpasang (disimpan lokal & aman, tidak hardcoded di kode)'
                          : 'Masukkan API key Gemini untuk mengaktifkan asisten AI, chart otomatis, dan insight bisnis.',
                      style: TextStyle(fontSize: 12, color: c.subtext, height: 1.4)),
                  const SizedBox(height: 10),
                  TextField(
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Gemini API Key',
                      hintText: settings.hasGeminiKey
                          ? '•••••••••• (tersimpan)'
                          : 'AIza... / AQ...',
                    ),
                    onSubmitted: (String v) {
                      if (v.trim().isNotEmpty) {
                        context.read<SettingsProvider>().set('geminiKey', v.trim());
                        showSnack(context, 'API key tersimpan lokal');
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: const InputDecoration(
                        labelText: 'Model (mis. gemini-2.0-flash)'),
                    controller: TextEditingController(text: settings.geminiModel),
                    onSubmitted: (String v) => context
                        .read<SettingsProvider>()
                        .set('geminiModel', v.trim()),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final (bool ok, String msg) =
                          await GeminiService.testConnection();
                      if (!mounted) return;
                      showSnack(context,
                          ok ? 'Koneksi AI OK: $msg' : 'Gagal: $msg',
                          error: !ok);
                    },
                    icon: const Icon(Icons.wifi_tethering, size: 18),
                    label: const Text('Tes Koneksi AI'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // QRIS Gateways
          const SectionHeader(title: 'Payment Gateway QRIS'),
          ...AppConstants.gatewayNames.entries
              .map((MapEntry<String, String> e) =>
                  _GatewayCard(gwId: e.key, name: e.value)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: c.cardYellow,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.border)),
            child: Text(
              'Status pembayaran QRIS diverifikasi via API gateway (polling status). Untuk webhook penuh, gunakan companion backend; tanpa kredensial, mode Simulasi aktif dan ditandai jelas di struk.',
              style: TextStyle(fontSize: 11, color: c.subtext, height: 1.4),
            ),
          ),
          const SizedBox(height: 16),

          // Sync
          const SectionHeader(title: 'Mode Offline & Sinkronisasi'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(_online ? Icons.wifi : Icons.wifi_off,
                        color: _online ? c.success : c.danger, size: 18),
                    const SizedBox(width: 8),
                    Text(_online ? 'Online' : 'Offline',
                        style: TextStyle(fontWeight: FontWeight.w800,
                            fontSize: 13, color: c.text)),
                    const Spacer(),
                    Text('$_pending data menunggu',
                        style: TextStyle(fontSize: 12, color: c.subtext)),
                  ]),
                  const SizedBox(height: 8),
                  Text(
                      'Aplikasi berjalan lokal (SQLite di memori perangkat): transaksi tetap bisa dicatat saat internet mati, lalu disinkronkan saat online.',
                      style: TextStyle(fontSize: 11.5, color: c.subtext, height: 1.4)),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: const InputDecoration(
                        labelText:
                            'Endpoint sinkronisasi (opsional, URL server sendiri)'),
                    controller:
                        TextEditingController(text: settings.syncEndpoint),
                    onSubmitted: (String v) => context
                        .read<SettingsProvider>()
                        .set('syncEndpoint', v.trim()),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () async {
                      final int n = await SyncService.syncNow();
                      await _refreshStatus();
                      if (!mounted) return;
                      showSnack(context, n == 0
                          ? 'Tidak ada yang bisa disinkronkan (offline / antrean kosong)'
                          : '$n data tersinkronkan');
                    },
                    icon: const Icon(Icons.cloud_sync, size: 18),
                    label: const Text('Sinkronkan Sekarang'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'Antrean Sync'),
          ..._queue.take(20).map((Map<String, dynamic> q) => ListTile(
                dense: true,
                leading: Icon(Icons.schedule, size: 18, color: c.accentDeep),
                title: Text((q['entity'] ?? '') as String,
                    style: const TextStyle(fontSize: 12.5)),
                subtitle: Text(
                    '${Fmt.dateTime(Fmt.parseDate((q['createdAt'] ?? '') as String))} - ${((q['payload'] ?? '') as String).length > 60 ? ((q['payload'] ?? '') as String).substring(0, 60) : (q['payload'] ?? '')}',
                    style: const TextStyle(fontSize: 10.5)),
              )),
          if (_queue.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text('Antrean kosong - semua data tersinkronkan',
                  style: TextStyle(fontSize: 12, color: c.subtext)),
            ),
        ],
      ),
    );
  }
}

class _GatewayCard extends StatefulWidget {
  final String gwId;
  final String name;
  const _GatewayCard({required this.gwId, required this.name});

  @override
  State<_GatewayCard> createState() => _GatewayCardState();
}

class _GatewayCardState extends State<_GatewayCard> {
  bool _enabled = false;
  bool _loaded = false;
  final TextEditingController _merchant = TextEditingController();
  final TextEditingController _key = TextEditingController();
  final TextEditingController _baseUrl = TextEditingController();
  final TextEditingController _fee = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Map<String, dynamic> c = await PaymentGatewayService.config(widget.gwId);
    if (!mounted) return;
    setState(() {
      _enabled = c['enabled'] == true;
      _merchant.text = (c['merchantId'] ?? '') as String;
      _key.text = (c['apiKey'] ?? '') as String;
      _baseUrl.text = (c['baseUrl'] ?? '') as String;
      _fee.text = ((c['adminFee'] ?? 0) as num).toString();
      _loaded = true;
    });
  }

  Future<void> _save() async {
    await PaymentGatewayService.saveConfig(widget.gwId, <String, dynamic>{
      'enabled': _enabled,
      'merchantId': _merchant.text.trim(),
      'apiKey': _key.text.trim(),
      'baseUrl': _baseUrl.text.trim(),
      'adminFee': double.tryParse(_fee.text) ?? 0,
    });
    if (mounted) showSnack(context, '${widget.name} tersimpan');
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    if (!_loaded) {
      return const SizedBox.shrink();
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.qr_code_2, size: 20, color: c.accentDeep),
              const SizedBox(width: 8),
              Expanded(
                child: Text(widget.name,
                    style: TextStyle(fontWeight: FontWeight.w800,
                        fontSize: 14, color: c.text)),
              ),
              Switch(
                value: _enabled,
                onChanged: (bool v) => setState(() => _enabled = v),
              ),
            ]),
            if (_enabled) ...[
              TextField(controller: _merchant,
                  decoration: const InputDecoration(
                      labelText: 'Merchant ID')),
              TextField(controller: _key,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'API Key / Server Key')),
              TextField(controller: _baseUrl,
                  decoration: const InputDecoration(
                      labelText: 'Base URL API')),
              TextField(controller: _fee,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Biaya admin per transaksi (Rp)')),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: _save,
                child: const Text('Simpan Konfigurasi'),
              ),
            ],
            if (!_enabled)
              Text('Nonaktif - QRIS berjalan dalam mode simulasi.',
                  style: TextStyle(fontSize: 11.5, color: c.subtext)),
          ],
        ),
      ),
    );
  }
}

class GatewayJsonCodec {
  static Map<String, dynamic> decode(String raw) {
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}
