import 'package:material_ui/material_ui.dart';

import '../../core/utils.dart';
import '../../data/repo.dart';
import '../../services/print_service.dart';
import '../../widgets/common.dart';
import '../../data/repo_ext.dart';

/// One-tap end-of-day closing: turnover, cash/QRIS/kasbon/expense/profit,
/// cash reconciliation (expected vs counted), auto-saved to ledger.
class ClosingScreen extends StatefulWidget {
  const ClosingScreen({super.key});
  @override
  State<ClosingScreen> createState() => _ClosingScreenState();
}

class _ClosingScreenState extends State<ClosingScreen> {
  Map<String, dynamic>? _closing;
  bool _loading = true;
  final _counted = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await R.i.computeClosing(dateKey(DateTime.now()));
    if (!mounted) return;
    setState(() {
      _closing = c;
      _loading = false;
    });
  }

  Future<void> _save() async {
    final counted = double.tryParse(_counted.text.replaceAll('.', '')) ?? 0;
    await R.i.saveClosing(_closing!, counted, _note.text.trim());
    if (!mounted) return;
    toast(context, 'Tutup buku tersimpan. Selisih kas: ${rp(counted - ((_closing!['expected_cash'] as num?)?.toDouble() ?? 0))}');
    Navigator.pop(context);
  }

  Future<void> _pdf() async {
    final c = _closing!;
    final pdf = await PrintService.reportPdf(
      title: 'Laporan Tutup Buku',
      subtitle: dateKey(DateTime.now()),
      stats: [
        ('Omzet', rp((c['revenue'] as num?) ?? 0)),
        ('Tunai', rp((c['cash'] as num?) ?? 0)),
        ('QRIS', rp((c['qris'] as num?) ?? 0)),
        ('Kasbon', rp((c['kasbon'] as num?) ?? 0)),
        ('Pengeluaran', rp((c['expense'] as num?) ?? 0)),
        ('Laba', rp((c['profit'] as num?) ?? 0)),
        ('Kas seharusnya', rp((c['expected_cash'] as num?) ?? 0)),
        ('Jumlah trx', '${((c['count'] as num?) ?? 0).toInt()}'),
      ],
    );
    await PrintService.shareReport(pdf, 'tutup-buku-${dateKey(DateTime.now())}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tutup Buku (Hari Ini)')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.8,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [
                    StatCard(icon: Icons.payments_outlined, label: 'Omzet', value: rp(((_closing!['revenue'] as num?) ?? 0).toDouble())),
                    StatCard(icon: Icons.trending_up, label: 'Laba', value: rp(((_closing!['profit'] as num?) ?? 0).toDouble()), color: const Color(0xFF2E7D32)),
                    StatCard(icon: Icons.payments, label: 'Tunai', value: rp(((_closing!['cash'] as num?) ?? 0).toDouble())),
                    StatCard(icon: Icons.qr_code_2, label: 'QRIS', value: rp(((_closing!['qris'] as num?) ?? 0).toDouble())),
                    StatCard(icon: Icons.credit_score, label: 'Kasbon', value: rp(((_closing!['kasbon'] as num?) ?? 0).toDouble()), color: const Color(0xFFC62828)),
                    StatCard(icon: Icons.money_off, label: 'Pengeluaran', value: rp(((_closing!['expense'] as num?) ?? 0).toDouble())),
                  ],
                ),
                const SizedBox(height: 12),
                Card(
                  color: Theme.of(context).brightness == Brightness.dark ? null : const Color(0xFFFFF8E1),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Rekonsiliasi Kas', style: TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text('Kas seharusnya (tunai - pengeluaran):', style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
                      Text(rp(((_closing!['expected_cash'] as num?) ?? 0).toDouble()), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _counted,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Kas dihitung fisik (Rp)', prefixText: 'Rp '),
                        onChanged: (v) => setState(() {}),
                      ),
                      if (double.tryParse(_counted.text.replaceAll('.', '')) != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Builder(builder: (ctx) {
                            final diff = (double.tryParse(_counted.text.replaceAll('.', '')) ?? 0) - ((_closing!['expected_cash'] as num?)?.toDouble() ?? 0);
                            return Text(
                              'Selisih: ${diff == 0 ? 'PAS' : (diff > 0 ? 'Lebih ' : 'Kurang ')}${rp(diff.abs())}',
                              style: TextStyle(fontWeight: FontWeight.w800, color: diff == 0 ? const Color(0xFF2E7D32) : const Color(0xFFC62828)),
                            );
                          }),
                        ),
                      const SizedBox(height: 8),
                      TextField(controller: _note, decoration: const InputDecoration(hintText: 'Catatan (mis: uang dipakai belanja sore)')),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(onPressed: _save, icon: const Icon(Icons.check_circle), label: const Text('Simpan Tutup Buku')),
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: _pdf, icon: const Icon(Icons.share), label: const Text('Kirim PDF ke WhatsApp')),
                const SponsorFooter(),
              ],
            ),
    );
  }
}
