import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/constants.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../services/ai_service.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../../data/repo_ext.dart';

/// AI Center: Gemini chat that reads REAL SQLite data via function
/// calling, renders 10 chart types, restock forecast, fraud monitor
/// and AI daily/monthly PDF reports.
class AiHubScreen extends StatefulWidget {
  const AiHubScreen({super.key});
  @override
  State<AiHubScreen> createState() => _AiHubScreenState();
}

class _AiHubScreenState extends State<AiHubScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  bool _busy = false;
  String? _apiKey;
  String _model = App.geminiDefaultModel;

  @override
  void initState() {
    super.initState();
    _loadKey();
  }

  Future<void> _loadKey() async {
    const storage = FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));
    final key = await storage.read(key: 'gemini_api_key');
    _model = await R.i.getSetting('gemini_model') ?? App.geminiDefaultModel;
    if (!mounted) return;
    setState(() => _apiKey = (key ?? '').isEmpty ? null : key);
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty || _busy) return;
    if (_apiKey == null) {
      toast(context, 'Atur Gemini API key dulu di Pengaturan > AI');
      return;
    }
    setState(() {
      _msgs.add(_Msg(role: 'user', text: text.trim()));
      _busy = true;
    });
    _input.clear();
    _scrollDown();
    try {
      final ai = AiService(apiKey: _apiKey!, model: _model);
      final user = context.mounted ? 'owner' : 'owner';
      final (answer, specs) = await ai.chat(text.trim(), user: user);
      if (!mounted) return;
      setState(() {
        _msgs.add(_Msg(role: 'ai', text: answer, specs: specs));
        _busy = false;
      });
      _scrollDown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _msgs.add(_Msg(role: 'ai', text: 'Error: $e'));
        _busy = false;
      });
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    });
  }

  Future<void> _restockForecast() async {
    setState(() {
      _msgs.add(_Msg(role: 'user', text: 'Prediksi restock'));
      _busy = true;
    });
    final rows = await R.i.restockForecast();
    if (!mounted) return;
    final buf = StringBuffer();
    if (rows.isEmpty) {
      buf.write('Semua stok aman berdasarkan kecepatan penjualan 30 hari terakhir.');
    } else {
      buf.write('Rekomendasi restock (kecepatan penjualan 30 hari):\n');
      for (final r in rows) {
        final dl = (r['days_left'] as num).toDouble();
        buf.write('\n- ${r['name']}: stok ${r['stock']}, habis dalam ~${dl.toStringAsFixed(1)} hari, beli ${r['suggested_qty']} pcs');
      }
    }
    setState(() {
      _msgs.add(_Msg(role: 'ai', text: buf.toString()));
      _busy = false;
    });
    _scrollDown();
    await R.i.logAudit('AI_FORECAST', '${rows.length} rekomendasi');
  }

  Future<void> _fraudScan() async {
    setState(() {
      _msgs.add(_Msg(role: 'user', text: 'Deteksi fraud'));
      _busy = true;
    });
    final rows = await R.i.fraudScan();
    if (!mounted) return;
    final buf = StringBuffer();
    if (rows.isEmpty) {
      buf.write('Tidak ada pola mencurigakan. Transaksi, void, diskon dan kasbon terlihat normal.');
    } else {
      buf.write('${rows.length} temuan perlu diperiksa:\n');
      for (final f in rows) {
        buf.write('\n[${f['level']}] ${f['title']}\n${f['detail']}\nSaran: ${f['advice']}\n');
      }
    }
    setState(() {
      _msgs.add(_Msg(role: 'ai', text: buf.toString()));
      _busy = false;
    });
    _scrollDown();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Center (Gemini)')),
      body: Column(children: [
        Expanded(
          child: _msgs.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const EmptyState(icon: Icons.psychology_outlined, title: 'Tanya apa saja tentang toko Anda', subtitle: 'AI membaca data nyata dari SQLite: penjualan, laba, stok, kasbon, supplier...'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final q in [
                          'Bagaimana penjualan 7 hari terakhir? Tampilkan grafiknya.',
                          'Produk apa yang paling menguntungkan bulan ini?',
                          'Prediksi restock',
                          'Deteksi fraud',
                          'Bandingkan omzet tunai vs QRIS bulan ini (donut)',
                          'Kapan waktu ramai pelanggan? (line per hari)',
                          'Produk kategori apa yang paling laris? (pie)',
                          'Bagaimana kesehatan kasbon saya? (radar)',
                        ])
                          ActionChip(label: Text(q, style: const TextStyle(fontSize: 11.5)), onPressed: () => q == 'Prediksi restock' ? _restockForecast() : q == 'Deteksi fraud' ? _fraudScan() : _send(q)),
                      ],
                    ),
                    if (_apiKey == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text('Belum ada API key. Buka Pengaturan > AI - Gemini.', style: TextStyle(fontSize: 12, color: Color(0xFFC62828))),
                      ),
                  ],
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(12),
                  itemCount: _msgs.length,
                  itemBuilder: (ctx, i) {
                    final m = _msgs[i];
                    return Align(
                      alignment: m.role == 'user' ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(ctx).size.width * .88),
                        decoration: BoxDecoration(
                          color: m.role == 'user'
                              ? Theme.of(ctx).colorScheme.primary
                              : (Theme.of(ctx).brightness == Brightness.dark ? const Color(0xFF332622) : Colors.white),
                          borderRadius: BorderRadius.circular(14),
                          border: m.role == 'ai' && Theme.of(ctx).brightness == Brightness.light ? Border.all(color: const Color(0xFFEAE0D3)) : null,
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SelectableText(
                            m.text,
                            style: TextStyle(fontSize: 13, color: m.role == 'user' ? Colors.white : null),
                          ),
                          for (final spec in m.specs) ...[
                            const SizedBox(height: 8),
                            ChartRenderer(spec: spec, height: 230),
                          ],
                        ]),
                      ),
                    );
                  },
                ),
        ),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  onSubmitted: _send,
                  decoration: const InputDecoration(hintText: 'Tanya AI (bahasa apa saja)...', isDense: true),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: () => _send(_input.text), icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Msg {
  final String role;
  final String text;
  final List<ChartSpec> specs;
  _Msg({required this.role, required this.text, this.specs = const []});
}
