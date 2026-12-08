import 'package:flutter/material.dart';

import '../core/models/models.dart';
import '../core/services/analytics_service.dart';
import '../core/services/chart_spec.dart';
import '../core/services/gemini_service.dart';

/// AI assistant state: data-grounded chat with chart rendering
/// (10 chart types via Gemini function calling), business advisor,
/// smart stock prediction and anti-fraud signals.
class AiProvider extends ChangeNotifier {
  final List<AiMessage> _messages = <AiMessage>[];
  bool _busy = false;
  String _advisor = '';
  List<Map<String, dynamic>> _predictions = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _fraud = <Map<String, dynamic>>[];

  List<AiMessage> get messages => List<AiMessage>.unmodifiable(_messages);
  bool get busy => _busy;
  String get advisor => _advisor;
  List<Map<String, dynamic>> get predictions => _predictions;
  List<Map<String, dynamic>> get fraud => _fraud;

  static const List<String> suggestions = <String>[
    'Buat grafik penjualan 14 hari terakhir (bar chart)',
    'Bandingkan metode pembayaran dengan pie chart',
    'Produk apa yang sebaiknya dipromosikan?',
    'Prediksi produk yang akan habis stoknya',
    'Produk apa yang berpotensi banyak terjual?',
    'Evaluasi pengeluaran toko saya (line chart omzet vs pengeluaran)',
    'Radar chart performa kategori produk',
    'Apakah ada aktivitas mencurigakan di kasir?',
  ];

  Future<void> loadHistory() async {
    if (_messages.isNotEmpty) return;
    final List<Map<String, dynamic>> rows = await GeminiService.history();
    _messages
      ..clear()
      ..addAll(rows.map((Map<String, dynamic> m) => AiMessage.fromMap(m)));
    notifyListeners();
  }

  Future<void> clearChat() async {
    await GeminiService.clearHistory();
    _messages.clear();
    notifyListeners();
  }

  Future<void> send(String text) async {
    if (text.trim().isEmpty || _busy) return;
    _busy = true;
    notifyListeners();
    final AiMessage user = AiMessage(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      role: 'user',
      content: text.trim(),
      createdAt: DateTime.now().toIso8601String(),
    );
    _messages.add(user);
    notifyListeners();

    final Map<String, dynamic> context = await AnalyticsService.buildAiContext();
    final List<Map<String, String>> history = _messages
        .take(_messages.length - 1)
        .map((AiMessage m) => <String, String>{
              'role': m.role,
              'content': m.content,
            })
        .toList();
    final (String reply, ChartSpec? chart) =
        await GeminiService.send(history, text.trim(), context);
    final AiMessage assistant = AiMessage(
      id: 'local-${DateTime.now().microsecondsSinceEpoch + 1}',
      role: 'assistant',
      content: reply,
      chartSpec: chart?.encode() ?? '',
      createdAt: DateTime.now().toIso8601String(),
    );
    _messages.add(assistant);
    await GeminiService.saveMessage('user', user.content);
    await GeminiService.saveMessage('assistant', assistant.content, chart);
    _busy = false;
    notifyListeners();
  }

  // ---------- Insight tab ----------
  Future<void> loadInsights({String? userName}) async {
    _predictions = await AnalyticsService.stockPredictions();
    _fraud = await AnalyticsService.fraudSignals();
    notifyListeners();
  }

  /// Business advisor: local heuristic fallback + AI narrative when configured.
  Future<String> generateAdvisor({bool useAi = true}) async {
    final Map<String, dynamic> today = await AnalyticsService.todayStats();
    final List<Map<String, dynamic>> top = await AnalyticsService.topProducts(30, 5);
    final List<Map<String, dynamic>> low = await AnalyticsService.lowStock(limit: 5);

    final StringBuffer local = StringBuffer();
    local.writeln('Ringkasan otomatis KASIRIN:');
    local.writeln('- Omzet hari ini: Rp${(today['omzet'] as num).round()} dari ${(today['count'] as int)} transaksi.');
    if (top.isNotEmpty) {
      local.writeln('- Produk terlaris 30 hari: ${top.take(3).map((Map<String, dynamic> r) => '${r['name']} (${(r['qty'] ?? 0) as num}x)').join(', ')}.');
    }
    if (low.isNotEmpty) {
      local.writeln('- Segera restock: ${low.take(3).map((Map<String, dynamic> r) => '${r['name']} (sisa ${(r['stock'] ?? 0) as num})').join(', ')}.');
    }
    local.writeln('- Evaluasi pengeluaran bulan ini dan pertahankan margin produk terlaris.');

    String aiPart = '';
    if (useAi && await GeminiService.isConfigured()) {
      final (String reply, _) = await GeminiService.send(
          <Map<String, String>>[],
          'Berdasarkan data berikut, berikan 5 saran bisnis konkret untuk warung ini (produk yang dipromosikan, pengeluaran yang dievaluasi, stok yang direstock, dan strategi jualan). Data: ${_compact(today, top)}',
          await AnalyticsService.buildAiContext());
      aiPart = reply;
    }
    _advisor = aiPart.isEmpty ? local.toString() : '$local\nAI (Gemini):\n$aiPart';
    notifyListeners();
    return _advisor;
  }

  String _compact(Map<String, dynamic> today, List<Map<String, dynamic>> top) =>
      'today=$today, top30=${top.map((Map<String, dynamic> t) => {'name': t['name'], 'qty': t['qty']}).toList()}';

  /// AI narrative for the daily PDF report.
  Future<String?> dailyNarrative() async {
    if (!await GeminiService.isConfigured()) return null;
    final Map<String, dynamic> context = await AnalyticsService.buildAiContext();
    final (String reply, _) = await GeminiService.send(
        <Map<String, String>>[],
        'Buat ringkasan laporan harian 1 paragraf untuk pemilik warung berdasarkan data berikut. Sebutkan omzet, laba, dan 1 saran aksi. Data: ${context['store']}',
        context);
    return reply;
  }
}
