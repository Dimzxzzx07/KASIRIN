import 'package:material_ui/material_ui.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import '../../data/repo_ext.dart';

/// Supplier management: profiles, cross-supplier price comparison
/// (cheapest highlight + diff), credit debts & due alerts.
class SupplierScreen extends StatefulWidget {
  const SupplierScreen({super.key});
  @override
  State<SupplierScreen> createState() => _SupplierScreenState();
}

class _SupplierScreenState extends State<SupplierScreen> {
  Future<void> _reload() async { setState(() {}); }

  Future<void> _addSupplier() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final address = TextEditingController();
    final term = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supplier Baru'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama *')),
          const SizedBox(height: 8),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Telepon/WhatsApp')),
          const SizedBox(height: 8),
          TextField(controller: address, decoration: const InputDecoration(labelText: 'Alamat')),
          const SizedBox(height: 8),
          TextField(controller: term, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jatuh tempo kredit (hari, 0=tunai)')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await R.i.saveSupplier(Supplier(name: name.text.trim(), phone: phone.text.trim(), address: address.text.trim(), termDays: int.tryParse(term.text) ?? 0));
      await R.i.logAudit('SUPPLIER_ADD', name.text.trim());
      _reload();
    }
  }

  Future<void> _compare() async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bandingkan Harga Supplier'),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'Nama produk (mis: Indomie)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final rows = await R.i.comparePrices(ctrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              if (!mounted) return;
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (b) => DraggableScrollableSheet(
                  expand: false,
                  initialChildSize: .6,
                  builder: (b, scroll) => ListView(
                    controller: scroll,
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text('Perbandingan: ${ctrl.text.trim()}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      if (rows.isEmpty) const EmptyState(icon: Icons.search_off, title: 'Tidak ada supplier yang menjual produk ini'),
                      ...rows.map((r) {
                        final cheapest = (r['cheapest'] as int?) == 1;
                        return ListTile(
                          leading: Icon(cheapest ? Icons.emoji_events : Icons.local_offer, color: cheapest ? const Color(0xFFF9A825) : Theme.of(context).hintColor),
                          title: Text('${r['sname']} ${cheapest ? '- PALING MURAH' : ''}', style: TextStyle(fontWeight: cheapest ? FontWeight.w800 : FontWeight.w400)),
                          subtitle: Text('Modal ${rp((r['cost_price'] as num?) ?? 0)} - term ${(r['term_days'] as int?) ?? 0} hari'),
                          trailing: cheapest
                              ? const BadgePill('TERMURAH')
                              : Text('+${numId((r['diff_pct'] as num?) ?? 0)}%', style: const TextStyle(color: Color(0xFFC62828), fontWeight: FontWeight.w700)),
                        );
                      }),
                    ],
                  ),
                ),
              );
            },
            child: const Text('Cari'),
          ),
        ],
      ),
    );
  }

  Future<void> _debts() async {
    final rows = await R.i.supplierDebts();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (b) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        builder: (b, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Utang Supplier (Kredit)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 8),
            if (rows.isEmpty) const EmptyState(icon: Icons.check_circle_outline, title: 'Tidak ada utang supplier'),
            ...rows.map((d) {
              final remaining = ((d['amount'] as num?) ?? 0) - ((d['paid_amount'] as num?) ?? 0);
              final due = (d['due_date'] as String?);
              final near = due != null && due.isNotEmpty && DateTime.parse(due).isBefore(DateTime.now().add(const Duration(days: 3)));
              return ListTile(
                title: Text('${d['sname'] ?? '-'} - ${d['ref']}'),
                subtitle: Text('Sisa ${rp(remaining)}${due != null && due.isNotEmpty ? ' - tempo ${fmtDate(DateTime.parse(due))}' : ''}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (near && remaining > 0) const BadgePill('TEMPO!', color: Color(0xFFC62828)),
                  TextButton(
                    onPressed: remaining <= 0
                        ? null
                        : () async {
                            await R.i.paySupplierDebt(d['id'] as int, remaining.toDouble());
                            if (b.mounted) Navigator.pop(b);
                            _reload();
                          },
                    child: const Text('Bayar'),
                  ),
                ]),
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Supplier'),
        actions: [
          IconButton(onPressed: _compare, icon: const Icon(Icons.compare_arrows), tooltip: 'Bandingkan Harga'),
          IconButton(onPressed: _debts, icon: const Icon(Icons.account_balance_wallet_outlined), tooltip: 'Utang Supplier'),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _addSupplier, icon: const Icon(Icons.add), label: const Text('Supplier')),
      body: FutureBuilder<List<Supplier>>(
        future: R.i.suppliers(),
        builder: (ctx, snap) {
          final list = snap.data ?? [];
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (list.isEmpty) {
            return const EmptyState(icon: Icons.local_shipping_outlined, title: 'Belum ada supplier', subtitle: 'Tambah supplier untuk PO, kredit, dan konsinyasi');
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            itemBuilder: (ctx, i) {
              final s = list[i];
              return Card(
                child: ListTile(
                  title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${s.phone.isEmpty ? '-' : s.phone} - ${s.address.isEmpty ? '-' : s.address}\nTerm: ${s.termDays == 0 ? 'tunai' : '${s.termDays} hari'}'),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'delete') {
                        await R.i.deleteSupplier(s.id!);
                        _reload();
                      }
                    },
                    itemBuilder: (_) => const [PopupMenuItem(value: 'delete', child: Text('Hapus'))],
                  ),
                ),
              );
            },
          );
        },
      ),
      bottomNavigationBar: const Padding(padding: EdgeInsets.all(10), child: SponsorFooter(compact: true)),
    );
  }
}
