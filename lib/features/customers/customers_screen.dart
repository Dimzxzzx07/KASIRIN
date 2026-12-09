import 'package:material_ui/material_ui.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';

/// Customer CRM: purchase history, visit frequency, total spend,
/// preferences and loyalty points.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String _q = '';
  List<Customer> _list = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _list = await R.i.customers(query: _q);
    if (mounted) setState(() {});
  }

  Future<void> _detail(Customer c) async {
    final history = await R.i.customerHistory(c.id!);
    final favNames = <String, int>{};
    for (final t in history) {
      for (final it in await R.i.txnItems(t.id!)) {
        favNames[it.name] = (favNames[it.name] ?? 0) + it.qty;
      }
    }
    final favs = (favNames.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).take(3).toList();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (b) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        builder: (b, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            Text(c.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            Text(c.phone.isEmpty ? 'tanpa nomor HP' : c.phone, style: TextStyle(color: Theme.of(context).hintColor)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _stat('${c.points}', 'Poin'),
              _stat('${c.visitCount}x', 'Kunjungan'),
              _stat(rp(c.totalSpent), 'Total Belanja'),
            ]),
            const SizedBox(height: 12),
            if (favs.isNotEmpty) ...[
              const Text('Produk favorit', style: TextStyle(fontWeight: FontWeight.w800)),
              ...favs.map((f) => ListTile(dense: true, leading: const Icon(Icons.favorite, size: 16, color: Color(0xFFC62828)), title: Text(f.key), trailing: Text('${f.value}x'))),
              const SizedBox(height: 6),
            ],
            const Text('Riwayat Pembelian', style: TextStyle(fontWeight: FontWeight.w800)),
            if (history.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Belum ada pembelian')),
            ...history.map((t) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.receipt_long, size: 18),
                  title: Text(t.invoiceNo),
                  subtitle: Text(fmtDate(DateTime.parse(t.createdAt))),
                  trailing: Text(rp(t.total)),
                )),
          ],
        ),
      ),
    );
  }

  Widget _stat(String v, String l) => Column(children: [
        Text(v, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        Text(l, style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pelanggan & Poin')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: TextField(
            onChanged: (v) {
              _q = v;
              _load();
            },
            decoration: const InputDecoration(hintText: 'Cari nama / nomor HP...', prefixIcon: Icon(Icons.search)),
          ),
        ),
        Expanded(
          child: _list.isEmpty
              ? const EmptyState(icon: Icons.people_outline, title: 'Belum ada pelanggan', subtitle: 'Pelanggan otomatis tercatat dari nama pembayaran atau kasbon')
              : ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: _list.length,
                  itemBuilder: (ctx, i) {
                    final c = _list[i];
                    return Card(
                      child: ListTile(
                        onTap: () => _detail(c),
                        leading: CircleAvatar(child: Text(c.name.isNotEmpty ? c.name[0].toUpperCase() : '?')),
                        title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${c.visitCount}x kunjungan - ${rp(c.totalSpent)}'),
                        trailing: BadgePill('${c.points} poin'),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
