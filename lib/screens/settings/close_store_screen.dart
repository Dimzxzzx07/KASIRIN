import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/analytics_service.dart';
import '../../core/services/audit_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/report_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/branch_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tombol Tutup Toko: satu tombol untuk menutup hari operasional dan
/// menampilkan ringkasan lengkap: omzet, tunai, QRIS, kasbon, pengeluaran,
/// dan keuntungan hari tersebut (+ opsi laporan PDF).
class CloseStoreScreen extends StatefulWidget {
  const CloseStoreScreen({super.key});

  @override
  State<CloseStoreScreen> createState() => _CloseStoreScreenState();
}

class _CloseStoreScreenState extends State<CloseStoreScreen> {
  Map<String, dynamic>? _summary;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Map<String, dynamic> s = await AnalyticsService.closeStoreSummary();
    if (!mounted) return;
    setState(() => _summary = s);
  }

  Future<void> _closeStore() async {
    final AuthProvider auth = context.read<AuthProvider>();
    final SettingsProvider settings = context.read<SettingsProvider>();
    final Map<String, dynamic> s = _summary ?? await AnalyticsService.closeStoreSummary();
    await settings.set('lastClosedDate', DateTime.now().toIso8601String());
    await AuditService.log('CLOSE_STORE',
        'Tutup toko: omzet ${s['omzet']}, tunai ${s['cash']}, QRIS ${s['qris']}, kasbon ${s['debt']}, pengeluaran ${s['expenses']}',
        userName: auth.currentUserName, role: auth.currentRole);
    await NotificationService.push('Toko ditutup',
        'Ringkasan hari ini tersimpan. Omzet ${Fmt.rp((s['omzet'] ?? 0) as num)}.', 'info');
    await context.read<FinanceProvider>().reload();
    await context.read<NotificationProvider>().refresh();
    if (!mounted) return;
    setState(() => _closed = true);
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final AuthProvider auth = context.watch<AuthProvider>();
    final Map<String, dynamic> s = _summary ?? <String, dynamic>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Tutup Toko')),
      body: _summary == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!_closed)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: c.cardYellow,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.border)),
                    child: Text(
                      'Menutup hari operasional akan menyimpan ringkasan resmi hari ini ke buku besar dan audit log. Data transaksi tetap tersimpan di SQLite.',
                      style: TextStyle(fontSize: 12, color: c.text, height: 1.5),
                    ),
                  ),
                if (_closed)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: c.success.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.success)),
                    child: Row(children: [
                      Icon(Icons.check_circle, color: c.success),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('Hari operasional resmi ditutup. Selamat beristirahat!',
                            style: TextStyle(fontWeight: FontWeight.w700,
                                color: c.success)),
                      ),
                    ]),
                  ),
                const SizedBox(height: 14),
                Text('Ringkasan Hari Ini - ${Fmt.dateFull(DateTime.now())}',
                    style: TextStyle(fontWeight: FontWeight.w800,
                        fontSize: 14, color: c.text)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                          label: 'Omzet',
                          value: Fmt.rp((s['omzet'] ?? 0) as num),
                          icon: Icons.trending_up,
                          color: c.success),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatCard(
                          label: 'Transaksi',
                          value: '${s['count'] ?? 0}',
                          icon: Icons.receipt_long,
                          color: c.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                          label: 'Tunai',
                          value: Fmt.rp((s['cash'] ?? 0) as num),
                          icon: Icons.payments,
                          color: c.primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatCard(
                          label: 'QRIS',
                          value: Fmt.rp((s['qris'] ?? 0) as num),
                          icon: Icons.qr_code,
                          color: c.info),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                          label: 'Kasbon Baru',
                          value: Fmt.rp((s['debt'] ?? 0) as num),
                          icon: Icons.book_online,
                          color: c.accentDeep),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatCard(
                          label: 'Pengeluaran',
                          value: Fmt.rp((s['expenses'] ?? 0) as num),
                          icon: Icons.money_off,
                          color: c.danger),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (auth.isOwner) ...[
                  StatCard(
                      label: 'Keuntungan Hari Ini',
                      value: Fmt.rp((s['profit'] ?? 0) as num),
                      icon: Icons.savings,
                      color: c.accentDeep,
                      sub:
                          'Saldo kas sistem: ${Fmt.rp((s['systemCash'] ?? 0) as num)}'),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    FilledButton.icon(
                      onPressed: () async {
                        String? narrative;
                        await ReportService.shareDailyReport(
                            DateTime.now(),
                            aiNarrative: narrative);
                      },
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('Laporan PDF'),
                    ),
                    if (!_closed)
                      ElevatedButton.icon(
                        onPressed: _closeStore,
                        style: ElevatedButton.styleFrom(
                            backgroundColor: c.danger,
                            foregroundColor: Colors.white),
                        icon: const Icon(Icons.store),
                        label: const Text('Konfirmasi Tutup Toko'),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                const Center(child: WatermarkBanner()),
              ],
            ),
    );
  }
}
