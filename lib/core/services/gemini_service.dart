import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../database/database_helper.dart';
import 'chart_spec.dart';

/// Gemini API client with function calling (tool calling) for chart rendering.
/// The API key is stored locally via Settings (secure storage), never hardcoded.
class GeminiService {
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static Future<String?> _apiKey() async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
        .raw("SELECT value FROM settings WHERE key = 'geminiKey'");
    final String v = ((rows.first['value'] ?? '') as String).trim();
    return v.isEmpty ? null : v;
  }

  static Future<String?> _model() async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
        .raw("SELECT value FROM settings WHERE key = 'geminiModel'");
    final String v = ((rows.first['value'] ?? '') as String).trim();
    return v.isEmpty ? 'gemini-2.0-flash' : v;
  }

  static Future<bool> isConfigured() async => (await _apiKey()) != null;

  static const String _systemPrompt = '''
Kamu adalah KASIRIN AI, asisten bisnis pintar di aplikasi kasir warung "KASIRIN".
Aturan:
1. Jawab SELALU dalam Bahasa Indonesia, ringkas, ramah, dan berbasis data.
2. Kamu diberi data database toko aktual (omzet, laba, stok, kasbon, dll) sebagai konteks. Gunakan data itu, jangan mengarang angka.
3. Jika pengguna meminta grafik/diagram/visual, WAJIB panggil fungsi render_chart dengan data dari konteks. Pilih jenis chart yang paling sesuai (minimal 10 jenis tersedia: bar, line, pie, donut, area, stackedBar, horizontalBar, scatter, radar, comboBarLine).
4. Untuk saran bisnis: berikan 3-5 poin konkret (produk yang dipromosikan, pengeluaran yang dievaluasi, stok yang direstock).
5. Untuk prediksi stok: hitung kecepatan penjualan dan estimasi hari habis dari data yang diberikan.
6. Untuk keamanan: jika ada sinyal fraud, jelaskan risikonya dan cara mitigasi.
7. Sebutkan angka dengan format rupiah (contoh: Rp15.000).
''';

  static const Map<String, dynamic> _chatConfig = {
    'temperature': 0.4,
    'maxOutputTokens': 2048,
  };

  /// Sends a chat turn. Returns (text, chart?) result.
  static Future<(String, ChartSpec?)> send(
    List<Map<String, String>> history,
    String userText,
    Map<String, dynamic> dataContext,
  ) async {
    final String? key = await _apiKey();
    if (key == null) {
      return ('Gemini API key belum diatur. Buka menu Integrasi API lalu masukkan API key Gemini untuk mengaktifkan AI.', null);
    }
    final String? model = await _model();

    final List<Map<String, dynamic>> contents = <Map<String, dynamic>>[];
    for (final Map<String, String> m in history.take(12)) {
      contents.add({
        'role': m['role'] == 'assistant' ? 'model' : 'user',
        'parts': [
          {'text': m['content'] ?? ''}
        ],
      });
    }
    contents.add({
      'role': 'user',
      'parts': [
        {
          'text': 'DATA DATABASE TOKO (JSON):\n${jsonEncode(dataContext)}\n\nPERTANYAAN: $userText'
        }
      ],
    });

    final Map<String, dynamic> body = {
      'systemInstruction': {
        'parts': [
          {'text': _systemPrompt}
        ]
      },
      'contents': contents,
      'tools': [kRenderChartTool],
      'generationConfig': _chatConfig,
    };

    try {
      final http.Response resp = await http.post(
        Uri.parse('$_baseUrl/$model:generateContent'),
        headers: <String, String>{
          'Content-Type': 'application/json',
          'x-goog-api-key': key,
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 60));
      if (resp.statusCode != 200) {
        return ('Gemini API error ${resp.statusCode}: ${resp.body.length > 300 ? resp.body.substring(0, 300) : resp.body}', null);
      }
      final Map<String, dynamic> data =
          jsonDecode(resp.body) as Map<String, dynamic>;
      final List<dynamic> candidates =
          (data['candidates'] ?? []) as List<dynamic>;
      if (candidates.isEmpty) {
        return ('AI tidak mengembalikan jawaban (coba lagi).', null);
      }
      final List<dynamic> parts =
          ((candidates.first as Map<String, dynamic>)['content'] ??
                  <String, dynamic>{})['parts'] as List<dynamic>? ?? [];
      String text = '';
      ChartSpec? chart;
      for (final dynamic part in parts) {
        final Map<String, dynamic> p = part as Map<String, dynamic>;
        if (p.containsKey('text')) {
          text += (p['text'] ?? '') as String;
        }
        if (p.containsKey('functionCall')) {
          final Map<String, dynamic> call = p['functionCall'] as Map<String, dynamic>;
          if (call['name'] == 'render_chart') {
            chart = ChartSpec.fromJson(
                (call['args'] ?? <String, dynamic>{}) as Map<String, dynamic>);
          }
        }
      }
      if (text.isEmpty && chart != null) text = chart.summary;
      if (text.isEmpty && chart == null) text = '(AI tidak mengembalikan teks)';
      return (text, chart);
    } on SocketException {
      return ('Tidak ada koneksi internet. AI membutuhkan internet, namun transaksi kasir tetap bisa berjalan offline.', null);
    } catch (e) {
      return ('Gagal memanggil AI: $e', null);
    }
  }

  /// Quick test of the configured key.
  static Future<(bool, String)> testConnection() async {
    try {
      final (String text, _) = await send(<Map<String, String>>[],
          'Balas dengan satu kata: siap', {'store': {}});
      final bool ok = !text.startsWith('Gemini API') &&
          !text.startsWith('Tidak ada koneksi') &&
          !text.startsWith('Gagal');
      return (ok, text);
    } catch (e) {
      return (false, e.toString());
    }
  }

  static Future<void> saveMessage(String role, String content,
      [ChartSpec? chart]) async {
    await DatabaseHelper.instance.insert('aiMessages', {
      'id': const Uuid().v4(),
      'role': role,
      'content': content,
      'chartSpec': chart?.encode() ?? '',
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  static Future<List<Map<String, dynamic>>> history() =>
      DatabaseHelper.instance
          .query('aiMessages', orderBy: 'createdAt ASC', limit: 60);

  static Future<void> clearHistory() =>
      DatabaseHelper.instance.rawUpdate('DELETE FROM aiMessages');
}
