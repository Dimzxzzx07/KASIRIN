import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/constants.dart';
import '../../data/repo.dart';
import '../../services/ai_service.dart';
import '../../widgets/common.dart';

/// AI settings: Gemini API key is stored LOCALLY in secure storage.
/// It is never hardcoded into the app source.
class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key});
  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  final _keyCtrl = TextEditingController();
  String _model = App.geminiDefaultModel;
  bool _hasKey = false;
  bool _saving = false;
  String _status = '';

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = await _storage.read(key: 'gemini_api_key');
    final model = await R.i.getSetting('gemini_model') ?? App.geminiDefaultModel;
    if (!mounted) return;
    setState(() {
      _keyCtrl.text = key ?? '';
      _hasKey = (key ?? '').isNotEmpty;
      _model = model;
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await _storage.write(key: 'gemini_api_key', value: _keyCtrl.text.trim());
    await R.i.setSetting('gemini_model', _model);
    await R.i.logAudit('AI_CONFIG', 'API key disimpan (secure storage), model: $_model');
    if (!mounted) return;
    setState(() {
      _saving = false;
      _hasKey = _keyCtrl.text.trim().isNotEmpty;
      _status = 'Tersimpan di penyimpanan aman perangkat ini.';
    });
    toast(context, 'API key tersimpan lokal');
  }

  Future<void> _test() async {
    final key = _keyCtrl.text.trim();
    if (key.isEmpty) {
      toast(context, 'Isi API key dulu');
      return;
    }
    setState(() => _status = 'Menguji koneksi ke Gemini...');
    try {
      final ai = AiService(apiKey: key, model: _model);
      final (answer, specs) = await ai.chat('Sebutkan omzet hari ini dalam satu kalimat pendek.');
      if (!mounted) return;
      setState(() => _status = 'OK! Jawaban: ${answer.length > 120 ? answer.substring(0, 120) : answer}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = 'Gagal: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI - Gemini')),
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
              'API key disimpan HANYA di penyimpanan aman (encrypted) perangkat ini — '
              'tidak pernah di-hardcode di kode, tidak dikirim ke server lain selain Google Gemini. '
              'AI membaca data nyata dari SQLite lewat function calling, dan bisa membuat 10 jenis grafik.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _keyCtrl,
            obscureText: true,
            decoration: InputDecoration(
              labelText: _hasKey ? 'API Key (tersimpan)' : 'Gemini API Key',
              hintText: 'AIza...',
              suffixIcon: IconButton(onPressed: _save, icon: const Icon(Icons.save)),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _model,
            decoration: const InputDecoration(labelText: 'Model'),
            items: const [
              DropdownMenuItem(value: 'gemini-2.0-flash', child: Text('gemini-2.0-flash (cepat)')),
              DropdownMenuItem(value: 'gemini-2.0-flash-lite', child: Text('gemini-2.0-flash-lite (hemat)')),
              DropdownMenuItem(value: 'gemini-1.5-flash', child: Text('gemini-1.5-flash')),
              DropdownMenuItem(value: 'gemini-1.5-pro', child: Text('gemini-1.5-pro (paling pintar)')),
            ],
            onChanged: (v) => setState(() => _model = v ?? App.geminiDefaultModel),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.save), label: const Text('Simpan'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: _test, icon: const Icon(Icons.send), label: const Text('Tes AI'))),
          ]),
          if (_status.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_status, style: const TextStyle(fontSize: 12)),
            ),
          const SponsorFooter(),
        ],
      ),
    );
  }
}
