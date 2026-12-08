import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/models.dart';
import '../../core/services/chart_spec.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/ai_provider.dart';
import '../../widgets/ai_chart_view.dart';
import '../../widgets/common_widgets.dart';

/// AI Assistant: data-grounded chat (Gemini) with 10 chart types via
/// function calling, plus Business Advisor / Stock Prediction /
/// Anti-Fraud insights tab.
class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AiProvider>().loadHistory();
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _tab.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    _input.clear();
    await context.read<AiProvider>().send(text);
    if (_scroll.hasClients) {
      await _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten AI (Gemini)'),
        actions: [
          IconButton(
            tooltip: 'Bersihkan Riwayat',
            onPressed: () => context.read<AiProvider>().clearChat(),
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
        bottom: TabBar(controller: _tab, tabs: const [
          Tab(text: 'Chat AI'),
          Tab(text: 'Insight Bisnis'),
        ]),
      ),
      body: TabBarView(
        controller: _tab,
        children: [_ChatTab(onSend: _send, input: _input, scroll: _scroll),
          const _InsightTab()],
      ),
    );
  }
}

class _ChatTab extends StatelessWidget {
  final ValueChanged<String> onSend;
  final TextEditingController input;
  final ScrollController scroll;
  const _ChatTab(
      {required this.onSend, required this.input, required this.scroll});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final AiProvider ai = context.watch<AiProvider>();

    return Column(
      children: [
        Expanded(
          child: ai.messages.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const EmptyState(
                        icon: Icons.auto_awesome,
                        title: 'KASIRIN AI siap membantu',
                        subtitle:
                            'AI membaca data aktual dari database SQLite (omzet, laba, stok, kasbon) sehingga jawaban sesuai data toko Anda. Minta grafik apa saja - 10 jenis chart tersedia.'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AiProvider.suggestions
                          .map((String s) => ActionChip(
                                label: Text(s,
                                    style: TextStyle(fontSize: 11,
                                        color: c.primaryDeep)),
                                onPressed: () => onSend(s),
                              ))
                          .toList(),
                    ),
                  ],
                )
              : ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.all(14),
                  itemCount: ai.messages.length + (ai.busy ? 1 : 0),
                  itemBuilder: (BuildContext ctx, int i) {
                    if (i >= ai.messages.length) {
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            const SizedBox(
                                width: 16, height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2)),
                            const SizedBox(width: 10),
                            Text('AI sedang menganalisis data toko...',
                                style: TextStyle(fontSize: 12, color: c.subtext)),
                          ],
                        ),
                      );
                    }
                    final AiMessage m = ai.messages[i];
                    final ChartSpec? chart = m.chartSpec.isEmpty
                        ? null
                        : ChartSpec.tryDecode(m.chartSpec);
                    final bool user = m.role == 'user';
                    return Align(
                      alignment: user
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        constraints: BoxConstraints(
                            maxWidth:
                                MediaQuery.of(context).size.width * 0.86),
                        decoration: BoxDecoration(
                          color: user ? c.primary : c.card,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(14),
                            topRight: const Radius.circular(14),
                            bottomLeft: Radius.circular(user ? 14 : 4),
                            bottomRight: Radius.circular(user ? 4 : 14),
                          ),
                          border:
                              user ? null : Border.all(color: c.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (chart != null) AiChartView(spec: chart),
                            if (m.content.isNotEmpty)
                              Text(m.content,
                                  style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.45,
                                      color: user
                                          ? Colors.white
                                          : c.text)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: BoxDecoration(
              color: c.card, border: Border(top: BorderSide(color: c.border))),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: input,
                  onSubmitted: onSend,
                  decoration: const InputDecoration(
                      hintText: 'Tanya data toko / minta grafik...'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: ai.busy ? null : () => onSend(input.text),
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InsightTab extends StatefulWidget {
  const _InsightTab();

  @override
  State<_InsightTab> createState() => _InsightTabState();
}

class _InsightTabState extends State<_InsightTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AiProvider>().loadInsights();
    });
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final AiProvider ai = context.watch<AiProvider>();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // AI Business Advisor
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.business_center, color: c.accentDeep, size: 20),
                  const SizedBox(width: 8),
                  Text('AI Business Advisor',
                      style: TextStyle(fontWeight: FontWeight.w800,
                          fontSize: 14, color: c.text)),
                ]),
                const SizedBox(height: 8),
                if (ai.advisor.isEmpty)
                  Text(
                      'Dapatkan saran bisnis berdasarkan data toko: produk yang sebaiknya dipromosikan, pengeluaran yang perlu dievaluasi, dan strategi restock.',
                      style: TextStyle(fontSize: 12, color: c.subtext)),
                if (ai.advisor.isNotEmpty)
                  Text(ai.advisor,
                      style: TextStyle(fontSize: 12.5, height: 1.5,
                          color: c.text)),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () async {
                    await context
                        .read<AiProvider>()
                        .generateAdvisor();
                  },
                  icon: const Icon(Icons.lightbulb, size: 18),
                  label: const Text('Buat Saran Bisnis'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Smart Stock Prediction
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.insights, color: c.info, size: 20),
                  const SizedBox(width: 8),
                  Text('Smart Stock Prediction',
                      style: TextStyle(fontWeight: FontWeight.w800,
                          fontSize: 14, color: c.text)),
                ]),
                const SizedBox(height: 8),
                if (ai.predictions.isEmpty)
                  Text('Belum ada data penjualan untuk prediksi.',
                      style: TextStyle(fontSize: 12, color: c.subtext)),
                ...ai.predictions.take(6).map(
                      (Map<String, dynamic> p) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                                (p['status'] ?? '') == 'kritis'
                                    ? Icons.error
                                    : ((p['status'] ?? '') == 'perhatian'
                                        ? Icons.warning_amber
                                        : Icons.check_circle),
                                size: 16,
                                color: (p['status'] ?? '') == 'kritis'
                                    ? c.danger
                                    : ((p['status'] ?? '') == 'perhatian'
                                        ? c.accentDeep
                                        : c.success)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${p['name']} - habis dalam ${(p['daysLeft'] as num).toStringAsFixed(1)} hari (terjual ${(p['velocity'] as num).toStringAsFixed(1)}/hari)',
                                style: TextStyle(fontSize: 12, color: c.text),
                              ),
                            ),
                            Text('saran +${(p['suggestion'] ?? 0) as num}',
                                style: TextStyle(fontSize: 11,
                                    color: c.subtext)),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Anti-Fraud Monitoring
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.security, color: c.danger, size: 20),
                  const SizedBox(width: 8),
                  Text('Anti-Fraud Monitoring',
                      style: TextStyle(fontWeight: FontWeight.w800,
                          fontSize: 14, color: c.text)),
                ]),
                const SizedBox(height: 8),
                if (ai.fraud.isEmpty)
                  Text('Tidak ada pola mencurigakan terdeteksi.',
                      style: TextStyle(fontSize: 12, color: c.success)),
                ...ai.fraud.map((Map<String, dynamic> f) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.circle, size: 10,
                              color: (f['severity'] ?? '') == 'tinggi'
                                  ? c.danger
                                  : ((f['severity'] ?? '') == 'sedang'
                                      ? c.accentDeep
                                      : c.info)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${f['title']}: ${f['detail']}',
                              style: TextStyle(
                                  fontSize: 12, height: 1.4, color: c.text),
                            ),
                          ),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Center(child: WatermarkBanner()),
      ],
    );
  }
}
