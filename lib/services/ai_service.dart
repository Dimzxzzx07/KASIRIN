import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../core/utils.dart';
import '../data/models.dart';
import '../data/repo.dart';
import '../data/repo_ext.dart';

/// Gemini AI service with REAL function calling against local SQLite data.
///
/// - The API key is stored locally (secure storage) via Settings -> AI.
/// - The model can call `query_data` to fetch live numbers from SQLite,
///   then `generate_chart` to render any of the 10 supported chart types,
///   then answer with advice.
class AiService {
  static const _base = 'https://generativelanguage.googleapis.com/v1beta/models';

  final String apiKey;
  final String model;
  AiService({required this.apiKey, this.model = App.geminiDefaultModel});

  static const String systemPrompt = '''
You are KASIRIN AI, business assistant embedded in the KASIRIN POS app used by
Indonesian warungs/toko. You always read REAL data from the local SQLite
database through the `query_data` tool before answering about numbers. When a
visualization helps, call `generate_chart` with the fetched numbers (supported
chart_type values: bar, line, pie, donut, area, stacked_bar, horizontal_bar,
scatter, radar, combo). Answer in Bahasa Indonesia, concise and actionable.
Currency is Rupiah. Never invent numbers: if data is missing, call query_data
again or say so.
''';

  // ---------- Tools ----------
  static List<Map<String, dynamic>> get tools => [
        {
          'function_declarations': [
            {
              'name': 'query_data',
              'description':
                  'Fetch REAL data from the local SQLite POS database. query values: sales_today, sales_period, top_products, category_sales, payment_mix, expenses_summary, kasbon_summary, low_stock, customers_top, profit_trend, sales_velocity, stock_value, supplier_debts, expiring_products',
              'parameters': {
                'type': 'OBJECT',
                'properties': {
                  'query': {
                    'type': 'STRING',
                    'enum': [
                      'sales_today', 'sales_period', 'top_products', 'category_sales',
                      'payment_mix', 'expenses_summary', 'kasbon_summary', 'low_stock',
                      'customers_top', 'profit_trend', 'sales_velocity', 'stock_value',
                      'supplier_debts', 'expiring_products',
                    ],
                  },
                  'days': {'type': 'INTEGER', 'description': 'period length in days (default 30)'},
                },
                'required': ['query'],
              },
            },
            {
              'name': 'generate_chart',
              'description':
                  'Render a chart for the user from the data you fetched via query_data. Use one of the 10 supported types.',
              'parameters': {
                'type': 'OBJECT',
                'properties': {
                  'chart_type': {
                    'type': 'STRING',
                    'enum': App.chartTypes,
                  },
                  'title': {'type': 'STRING'},
                  'labels': {'type': 'ARRAY', 'items': {'type': 'STRING'}},
                  'values': {'type': 'ARRAY', 'items': {'type': 'NUMBER'}},
                  'values2': {'type': 'ARRAY', 'items': {'type': 'NUMBER'}, 'description': 'second series (for stacked_bar/combo)'},
                  'series1': {'type': 'STRING'},
                  'series2': {'type': 'STRING'},
                },
                'required': ['chart_type', 'title', 'labels', 'values'],
              },
            },
          ],
        },
      ];

  // ---------- Conversation loop ----------
  /// Returns (answerText, chartSpecs). Executes tool calls against SQLite.
  Future<(String, List<ChartSpec>)> chat(String question, {String user = 'owner'}) async {
    final contents = <Map<String, dynamic>>[
      {'role': 'user', 'parts': [
        {'text': question},
      ]},
    ];
    final specs = <ChartSpec>[];
    String finalText = '';

    for (int step = 0; step < 5; step++) {
      final body = jsonEncode({
        'systemInstruction': {'parts': [
          {'text': systemPrompt},
        ]},
        'contents': contents,
        'tools': tools,
        'generationConfig': {'temperature': 0.4},
      });
      final res = await http.post(
        Uri.parse('$_base/$model:generateContent?key=$apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: body,
      );
      if (res.statusCode != 200) {
        throw Exception('Gemini API ${res.statusCode}: ${res.body.substring(0, res.body.length.clamp(0, 400))}');
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final cands = (data['candidates'] as List?) ?? [];
      if (cands.isEmpty) break;
      final parts = (((cands.first as Map)['content'] as Map?)?['parts'] as List?) ?? [];
      final replyParts = <Map<String, dynamic>>[];
      for (final p in parts) {
        final part = p as Map<String, dynamic>;
        if (part.containsKey('text')) {
          finalText = part['text'] as String? ?? '';
          replyParts.add({'text': finalText});
        } else if (part.containsKey('functionCall')) {
          final call = part['functionCall'] as Map<String, dynamic>;
          final name = call['name'] as String? ?? '';
          final args = (call['args'] as Map<String, dynamic>?) ?? {};
          final result = await _executeFunction(name, args, user: user);
          if (name == 'generate_chart') {
            specs.add(_specFromArgs(args));
          }
          replyParts.add({'functionCall': call});
          contents.add({'role': 'model', 'parts': replyParts});
          contents.add({
            'role': 'user',
            'parts': [
              {'functionResponse': {'name': name, 'response': {'result': jsonEncode(result).substring(0, jsonEncode(result).length.clamp(0, 8000))}}}
            ],
          });
        }
      }
      if (replyParts.isEmpty) break;
      if (replyParts.any((p) => p.containsKey('text')) &&
          !replyParts.any((p) => p.containsKey('functionCall'))) {
        break;
      }
    }
    await R.i.logAudit('AI_CHAT', question.substring(0, question.length.clamp(0, 80)), user: user);
    return (finalText.isEmpty ? '(AI tidak mengembalikan jawaban)' : finalText, specs);
  }

  ChartSpec _specFromArgs(Map<String, dynamic> a) {
    List<String> labels = ((a['labels'] as List?) ?? []).map((e) => e.toString()).toList();
    List<double> values = ((a['values'] as List?) ?? []).map((e) => (e as num).toDouble()).toList();
    List<double> values2 = ((a['values2'] as List?) ?? []).map((e) => (e as num).toDouble()).toList();
    return ChartSpec(
      type: (a['chart_type'] as String? ?? 'bar'),
      title: (a['title'] as String? ?? 'Grafik'),
      labels: labels,
      values: values,
      values2: values2,
      series1: (a['series1'] as String? ?? 'Nilai'),
      series2: a['series2'] as String?,
    );
  }

  Future<dynamic> _executeFunction(String name, Map<String, dynamic> args, {String user = 'owner'}) async {
    final days = (args['days'] as num?)?.toInt() ?? 30;
    final start = dateKey(DateTime.now().subtract(Duration(days: days)));
    final end = dateKey(DateTime.now());
    switch (name) {
      case 'query_data':
        final q = args['query'] as String? ?? 'sales_today';
        switch (q) {
          case 'sales_today':
            return await R.i.statsRange(dateKey(DateTime.now()), dateKey(DateTime.now()));
          case 'sales_period':
            return await R.i.statsRange(start, end);
          case 'top_products':
            return await R.i.topProducts(days);
          case 'category_sales':
            return await R.i.categorySales(days);
          case 'payment_mix':
            return await R.i.paymentMix(days);
          case 'expenses_summary':
            return await R.i.expenseByCategory(start, end);
          case 'kasbon_summary':
            final open = await R.i.kasbonList(status: 'open');
            return {
              'count': open.length,
              'total_open': open.fold<double>(0, (s, k) => s + k.remaining),
              'overdue': (await R.i.overdueKasbon()).length,
            };
          case 'low_stock':
            return (await R.i.lowStock()).map((p) => {'name': p.name, 'stock': p.stock, 'min': p.minStock}).toList();
          case 'customers_top':
            return (await R.i.customers()).take(10).map((c) => {'name': c.name, 'spent': c.totalSpent, 'visits': c.visitCount, 'points': c.points}).toList();
          case 'profit_trend':
            return await R.i.profitTrend(days);
          case 'sales_velocity':
            return await R.i.salesVelocity();
          case 'stock_value':
            return {'value': await R.i.stockValue(), 'products': await R.i.productCount()};
          case 'supplier_debts':
            return await R.i.supplierDebts(status: 'open');
          case 'expiring_products':
            return (await R.i.expiring(days)).map((p) => {'name': p.name, 'expiry': p.expiryDate, 'stock': p.stock}).toList();
          default:
            return {'error': 'unknown query'};
        }
      case 'generate_chart':
        return {'rendered': true};
      default:
        return {'error': 'unknown function'};
    }
  }

  // ---------- Non-chat helpers ----------
  /// Quick AI daily/monthly narrative for the auto report PDF.
  Future<String> generateNarrative(String periodTitle, Map<String, double> stats, List<Map<String, dynamic>> top) async {
    final prompt =
        'Buat ringkasan laporan $periodTitle untuk pemilik warung berdasarkan data berikut. '
        'Maksimal 120 kata, Bahasa Indonesia, sertakan 2 saran perbaikan. Data: $stats Top: $top';
    final res = await http.post(
      Uri.parse('$_base/$model:generateContent?key=$apiKey'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'contents': [
          {'role': 'user', 'parts': [
            {'text': prompt},
          ]},
        ],
        'generationConfig': {'temperature': 0.5},
      }),
    );
    if (res.statusCode != 200) return 'AI tidak tersedia (HTTP ${res.statusCode}).';
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final cands = (data['candidates'] as List?) ?? [];
    if (cands.isEmpty) return '(AI tidak mengembalikan jawaban)';
    final parts = (((cands.first as Map)['content'] as Map?)?['parts'] as List?) ?? [];
    return parts.isEmpty ? '(kosong)' : (parts.first as Map)['text'] as String? ?? '';
  }
}
