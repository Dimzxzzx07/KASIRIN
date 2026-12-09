import 'package:material_ui/material_ui.dart';

import '../../core/utils.dart';
import '../../data/repo.dart';
import '../../services/print_service.dart';
import '../../widgets/common.dart';
import '../../data/repo_ext.dart';

/// Automatic general ledger: journal of sales (cash/QRIS/kasbon),
/// QRIS admin fees and expenses for a chosen date. Exportable as PDF.
class LedgerScreen extends StatefulWidget {
  const LedgerScreen({super.key});
  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  DateTime _date = DateTime.now();
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _rows = await R.i.ledger(dateKey(_date));
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final total = _rows.fold<double>(0, (s, r) => s + ((r['amount'] as num?) ?? 0));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Buku Besar Otomatis'),
        actions: [
          IconButton(
            onPressed: () async {
              final d = await showDatePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(2100), initialDate: _date);
              if (d != null) {
                _date = d;
                _load();
              }
            },
            icon: const Icon(Icons.calendar_month),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Text('Jurnal ${fmtDate(_date)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const Spacer(),
                  Text('${_rows.length} entri', style: TextStyle(color: Theme.of(context).hintColor)),
                ]),
              ),
              Expanded(
                child: _rows.isEmpty
                    ? const EmptyState(icon: Icons.menu_book_outlined, title: 'Belum ada entri di tanggal ini')
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        itemCount: _rows.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final r = _rows[i];
                          return ListTile(
                            dense: true,
                            leading: Text(r['time'] ?? '', style: const TextStyle(fontSize: 11)),
                            title: Text('${r['desc']}', style: const TextStyle(fontSize: 12.5)),
                            subtitle: Text('Debit: ${r['debit']} - Kredit: ${r['credit']}', style: const TextStyle(fontSize: 10.5)),
                            trailing: Text(rp((r['amount'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                          );
                        },
                      ),
              ),
              Container(
                padding: const EdgeInsets.all(14),
                color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2A1F1B) : const Color(0xFFFFF8E1),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Total mutasi', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text(rp(total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  TextButton.icon(
                    onPressed: () async {
                      final pdf = await PrintService.reportPdf(
                        title: 'Buku Besar',
                        subtitle: fmtDate(_date),
                        stats: [('Total mutasi', rp(total)), ('Jumlah entri', '${_rows.length}')],
                        tableHeader: ['Jam', 'Keterangan', 'Debit', 'Kredit', 'Jumlah'],
                        table: _rows.map((r) => {
                              'Jam': '${r['time']}', 'Keterangan': '${r['desc']}',
                              'Debit': '${r['debit']}', 'Kredit': '${r['credit']}',
                              'Jumlah': rp((r['amount'] as num?) ?? 0),
                            }).toList(),
                      );
                      await PrintService.shareReport(pdf, 'buku-besar-${dateKey(_date)}');
                    },
                    icon: const Icon(Icons.share, size: 16),
                    label: const Text('PDF'),
                  ),
                ]),
              ),
            ]),
    );
  }
}
