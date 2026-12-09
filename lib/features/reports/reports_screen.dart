import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../data/repo.dart';
import '../../services/ai_service.dart';
import '../../services/print_service.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import 'closing_screen.dart';
import 'ledger_screen.dart';
import '../../data/models.dart';

/// Reports: daily/weekly/monthly turnover, profit, payment mix, top
/// products, targets & achievement, PDF report share (WhatsApp-ready),
/// cash closing and the automatic general ledger.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _period = 'daily'; // daily | weekly | monthly
  Map<String, double> _stats = {};
  List<Map<String, dynamic>> _daily = [];
  List<Map<String, dynamic>> _top = [];
  Map<String, double> _mix = {};
  double _target = 0;
  bool _loading = true;

  int get _days => switch (_period) {
        'daily' => 7,
        'weekly' => 14,
        _ => 30,
      };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final today = dateKey(DateTime.now());
    final n = DateTime.now();
    final start = switch (_period) {
      'daily' => today,
      'weekly' => dateKey(n.subtract(const Duration(days: 6))),
      _ => dateKey(DateTime(n.year, n.month, 1)),
    };
    final stats = await R.i.statsRange(start, today);
    final daily = await R.i.dailySales(_days);
    final top = await R.i.topProducts(_days, limit: 8);
    final mix = await R.i.paymentMix(_days);
    _target = switch (_period) {
      'daily' => await R.i.getDouble(SK.targetDaily, 0),
      'weekly' => await R.i.getDouble(SK.targetWeekly, 0),
      _ => await R.i.getDouble(SK.targetMonthly, 0),
    };
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _daily = daily;
      _top = top;
      _mix = mix;
      _loading = false;
    });
  }

  ChartSpec get _chartSpec {
    final labels = _daily.map((r) {
      final d = (r['d'] as String).split('-');
      return '${d[2]}/${d[1]}';
    }).toList();
    return ChartSpec(
      type: 'bar',
      title: 'Penjualan $_days hari terakhir',
      labels: labels,
      values: _daily.map((r) => (r['t'] as num?)?.toDouble() ?? 0).toList(),
      series1: 'Omzet',
    );
  }

  Future<void> _setTarget() async {
    final ctrl = TextEditingController(text: _target > 0 ? numId(_target) : '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Target ${_period == 'daily' ? 'Harian' : _period == 'weekly' ? 'Mingguan' : 'Bulanan'}'),
        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(prefixText: 'Rp ', labelText: 'Target omzet')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true) {
      final v = double.tryParse(ctrl.text) ?? 0;
      _target = v;
      await switch (_period) {
        'daily' => R.i.setSetting(SK.targetDaily, v.toStringAsFixed(0)),
        'weekly' => R.i.setSetting(SK.targetWeekly, v.toStringAsFixed(0)),
        _ => R.i.setSetting(SK.targetMonthly, v.toStringAsFixed(0)),
      };
      setState(() {});
    }
  }

  Future<void> _pdfReport() async {
    final user = context.read<AppState>().role;
    final title = switch (_period) {
      'daily' => 'Laporan Harian',
      'weekly' => 'Laporan Mingguan',
      _ => 'Laporan Bulanan',
    };
    // Optional AI narrative when a key is configured.
    String narrative = '';
    final key = await R.i.getSetting('gemini_api_key');
    if (key != null && key.isNotEmpty) {
      try {
        final ai = AiService(apiKey: key);
        narrative = await ai.generateNarrative(title, _stats, _top);
      } catch (_) {
        narrative = '';
      }
    }
    final pdf = await PrintService.reportPdf(
      title: '$title - KASIRIN',
      subtitle: 'Dibuat ${fmtDateTime(DateTime.now())}',
      stats: [
        ('Omzet', rp(_stats['revenue'] ?? 0)),
        ('Laba', rp(_stats['profit'] ?? 0)),
        ('Transaksi', '${(_stats['count'] ?? 0).toInt()}'),
        ('Tunai', rp(_stats['cash'] ?? 0)),
        ('QRIS', rp(_stats['qris'] ?? 0)),
        ('Kasbon', rp(_stats['kasbon'] ?? 0)),
        ('Pengeluaran', rp(_stats['expense'] ?? 0)),
        ('Target', _target > 0 ? rp(_target) : '-'),
      ],
      tableHeader: ['Produk', 'Qty', 'Omzet'],
      table: _top.map((t) => {'Produk': '${t['name']}', 'Qty': '${t['qty']}', 'Omzet': rp((t['sales'] as num?) ?? 0)}).toList(),
      narrative: narrative,
    );
    await PrintService.shareReport(pdf, title.toLowerCase().replaceAll(' ', '-'));
    await R.i.logAudit('REPORT_PDF', title, user: user);
  }

  @override
  Widget build(BuildContext context) {
    final isOwner = context.watch<AppState>().isOwner;
    final targetPct = _target > 0 ? ((_stats['revenue'] ?? 0) / _target * 100).clamp(0, 200) : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'daily', label: Text('Harian')),
                    ButtonSegment(value: 'weekly', label: Text('Mingguan')),
                    ButtonSegment(value: 'monthly', label: Text('Bulanan')),
                  ],
                  selected: {_period},
                  onSelectionChanged: (s) {
                    setState(() => _period = s.first);
                    _load();
                  },
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.8,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [
                    StatCard(icon: Icons.payments_outlined, label: 'Omzet', value: rp(_stats['revenue'] ?? 0)),
                    if (isOwner) StatCard(icon: Icons.trending_up, label: 'Laba', value: rp(_stats['profit'] ?? 0), color: const Color(0xFF2E7D32)),
                    StatCard(icon: Icons.receipt_long_outlined, label: 'Transaksi', value: '${(_stats['count'] ?? 0).toInt()}'),
                    if (isOwner) StatCard(icon: Icons.money_off_outlined, label: 'Pengeluaran', value: rp(_stats['expense'] ?? 0), color: const Color(0xFFC62828)),
                  ],
                ),
                if (isOwner)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      Expanded(child: StatCard(icon: Icons.payments, label: 'Tunai', value: rp(_stats['cash'] ?? 0))),
                      const SizedBox(width: 8),
                      Expanded(child: StatCard(icon: Icons.qr_code_2, label: 'QRIS', value: rp(_stats['qris'] ?? 0))),
                      const SizedBox(width: 8),
                      Expanded(child: StatCard(icon: Icons.credit_score, label: 'Kasbon', value: rp(_stats['kasbon'] ?? 0), color: const Color(0xFFC62828))),
                    ]),
                  ),
                if (_target > 0 && isOwner)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
                    child: Row(children: [
                      const Text('Target tercapai', style: TextStyle(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      TextButton(onPressed: _setTarget, child: const Text('Ubah target')),
                    ]),
                  ),
                if (_target > 0 && isOwner)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      LinearProgressIndicator(
                        value: (targetPct! / 100).clamp(0, 1).toDouble(),
                        backgroundColor: Theme.of(context).dividerColor,
                        minHeight: 10,
                      ),
                      const SizedBox(height: 6),
                      Text('${rp(_stats['revenue'] ?? 0)} / ${rp(_target)} (${targetPct.toStringAsFixed(1)}%)', style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
                if (_target == 0 && isOwner) Padding(padding: const EdgeInsets.only(top: 8), child: TextButton(onPressed: _setTarget, child: const Text('Atur target omzet'))),
                const SizedBox(height: 14),
                if (_daily.isNotEmpty) ChartRenderer(spec: _chartSpec, height: 220),
                const SizedBox(height: 14),
                if (isOwner && _mix.isNotEmpty) ChartRenderer(
                  spec: ChartSpec(
                    type: 'donut',
                    title: 'Metode Pembayaran ($_days hari)',
                    labels: _mix.keys.toList(),
                    values: _mix.values.toList(),
                  ),
                  height: 200,
                ),
                const SizedBox(height: 14),
                const Text('Produk Terlaris', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ..._top.map((t) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${t['name']}'),
                      trailing: Text('${t['qty']}x - ${rp((t['sales'] as num?) ?? 0)}'),
                    )),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: ElevatedButton.icon(onPressed: _pdfReport, icon: const Icon(Icons.share), label: const Text('PDF / WhatsApp'))),
                  const SizedBox(width: 8),
                  Expanded(child: ElevatedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClosingScreen())), icon: const Icon(Icons.lock_outline), label: const Text('Tutup Buku'))),
                ]),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LedgerScreen())), icon: const Icon(Icons.menu_book_outlined), label: const Text('Buku Besar Otomatis')),
                ),
                const SponsorFooter(),
              ],
            ),
    );
  }
}
