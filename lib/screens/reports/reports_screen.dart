import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/analytics_service.dart';
import '../../core/services/audit_service.dart';
import '../../core/services/gemini_service.dart';
import '../../core/services/report_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/ai_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common_widgets.dart';
import '../ai/ai_assistant_screen.dart';

/// Tingkat 2 - Laporan: daily recap (omzet, laba, transaksi, pengeluaran)
/// + ONE-CLICK DAILY REPORT (PDF ready for WhatsApp) + monthly report.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Map<String, dynamic>? _today;
  List<Map<String, dynamic>> _top = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _pay = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _series = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Map<String, dynamic> today = await AnalyticsService.todayStats();
    final List<Map<String, dynamic>> top =
        await AnalyticsService.topProducts(30, 8);
    final List<Map<String, dynamic>> pay = await AnalyticsService.paymentMix(30);
    final List<Map<String, dynamic>> series =
        await AnalyticsService.dailySeries(7);
    if (!mounted) return;
    setState(() {
      _today = today;
      _top = top;
      _pay = pay;
      _series = series;
    });
  }

  Future<void> _oneClickDaily() async {
    final AuthProvider auth = context.read<AuthProvider>();
    String? narrative;
    if (await GeminiService.isConfigured()) {
      final AiProvider ai = context.read<AiProvider>();
      narrative = await ai.dailyNarrative();
    }
    await ReportService.shareDailyReport(DateTime.now(),
        aiNarrative: narrative);
    await AuditService.log('REPORT_DAILY',
        'One-click daily report dibagikan', userName: auth.currentUserName);
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final AuthProvider auth = context.watch<AuthProvider>();
    final Map<String, dynamic> t = _today ?? <String, dynamic>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: RefreshIndicator(
        onRefresh: _load,
        color: c.accentDeep,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            // ONE-CLICK DAILY REPORT banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: <Color>[c.accent, c.accentDeep]),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text('One-Click Daily Report',
                      style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          color: const Color(0xFF3E2723))),
                  const SizedBox(height: 4),
                  Text(
                      'Laporan harian PDF lengkap (omzet, laba, pengeluaran, produk terlaris) siap kirim WhatsApp',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11,
                          color: const Color(0xFF3E2723).withOpacity(0.8))),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _oneClickDaily,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF3E2723),
                      foregroundColor: const Color(0xFFFBC02D),
                    ),
                    icon: const Icon(Icons.share),
                    label: const Text('Buat & Bagikan PDF Sekarang'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text('Rekap Hari Ini (${Fmt.dateFull(DateTime.now())})',
                style: TextStyle(fontWeight: FontWeight.w800,
                    fontSize: 14, color: c.text)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: StatCard(
                      label: 'Omzet',
                      value: Fmt.rp(t['omzet'] ?? 0),
                      icon: Icons.trending_up,
                      color: c.success),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                      label: 'Transaksi',
                      value: '${t['count'] ?? 0}',
                      icon: Icons.receipt_long,
                      color: c.primary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (auth.isOwner)
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                        label: 'Laba Bersih',
                        value: Fmt.rp(t['profit'] ?? 0),
                        icon: Icons.savings,
                        color: c.accentDeep),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatCard(
                        label: 'Pengeluaran',
                        value: Fmt.rp(t['expenses'] ?? 0),
                        icon: Icons.money_off,
                        color: c.danger),
                  ),
                ],
              ),
            const SizedBox(height: 14),
            if (auth.isOwner)
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                        label: 'Tunai',
                        value: Fmt.rp(t['cash'] ?? 0),
                        icon: Icons.payments,
                        color: c.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatCard(
                        label: 'QRIS',
                        value: Fmt.rp(t['qris'] ?? 0),
                        icon: Icons.qr_code,
                        color: c.info),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatCard(
                        label: 'Kasbon',
                        value: Fmt.rp(t['debt'] ?? 0),
                        icon: Icons.book_online,
                        color: c.accentDeep),
                  ),
                ],
              ),
            const SizedBox(height: 14),
            const SectionHeader(title: 'Omzet 7 Hari Terakhir'),
            ..._series.map((Map<String, dynamic> r) {
              final DateTime d = r['date'] as DateTime;
              final double omzet = ((r['omzet'] ?? 0) as num).toDouble();
              final double maxOm = _series.fold<double>(
                  1, (double m, Map<String, dynamic> x) =>
                      ((x['omzet'] ?? 0) as num).toDouble() > m ? ((x['omzet'] ?? 0) as num).toDouble() : m);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(width: 84, child: Text(Fmt.dayName(d),
                        style: TextStyle(fontSize: 11.5, color: c.subtext))),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (omzet / maxOm).clamp(0, 1),
                          minHeight: 12,
                          backgroundColor: c.border,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(c.accentDeep),
                        ),
                      ),
                    ),
                    SizedBox(
                        width: 90,
                        child: Text(Fmt.rpShort(omzet),
                            textAlign: TextAlign.right,
                            style: TextStyle(fontSize: 11.5,
                                fontWeight: FontWeight.w700, color: c.text))),
                  ],
                ),
              );
            }),
            const SizedBox(height: 14),
            const SectionHeader(title: 'Produk Terlaris (30 hari)'),
            ..._top.map((Map<String, dynamic> r) => ListTile(
                  dense: true,
                  leading: Icon(Icons.star, size: 20, color: c.accentDeep),
                  title: Text((r['name'] ?? '') as String,
                      style: const TextStyle(fontSize: 13)),
                  trailing: Text(
                      '${Fmt.num2((r['qty'] ?? 0) as num)}x - ${Fmt.rpShort((r['revenue'] ?? 0) as num)}',
                      style: TextStyle(fontSize: 12, color: c.text)),
                )),
            if (_top.isEmpty)
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text('Belum ada penjualan',
                    style: TextStyle(color: c.subtext, fontSize: 12.5)),
              ),
            const SizedBox(height: 14),
            const SectionHeader(title: 'Metode Pembayaran (30 hari)'),
            ..._pay.map((Map<String, dynamic> r) => ListTile(
                  dense: true,
                  leading: Icon(Icons.pie_chart_outline,
                      size: 20, color: c.primary),
                  title: Text((r['method'] ?? '') as String,
                      style: const TextStyle(fontSize: 13)),
                  trailing: Text(
                      '${Fmt.rpShort((r['amount'] ?? 0) as num)} (${r['count']}x)',
                      style: TextStyle(fontSize: 12, color: c.text)),
                )),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () =>
                  ReportService.shareMonthlyReport(DateTime.now()),
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Laporan Bulanan (PDF 30 hari)'),
            ),
            const SizedBox(height: 8),
            const Center(child: WatermarkBanner()),
          ],
        ),
      ),
    );
  }
}

