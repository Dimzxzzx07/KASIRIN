import 'package:material_ui/material_ui.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import '../../data/repo_ext.dart';

/// Purchase Orders: draft -> dipesan -> sebagian -> selesai.
/// Receiving goods automatically adds stock and creates supplier debt
/// when the supplier uses credit terms.
class PoScreen extends StatefulWidget {
  const PoScreen({super.key});
  @override
  State<PoScreen> createState() => _PoScreenState();
}

class _PoScreenState extends State<PoScreen> {
  Future<void> _reload() async { setState(() {}); }

  Future<void> _createPo() async {
    final suppliers = await R.i.suppliers();
    if (!mounted) return;
    if (suppliers.isEmpty) {
      toast(context, 'Tambah supplier dulu di menu Supplier');
      return;
    }
    Supplier? sup = suppliers.first;
    final items = <_PoDraft>[];
    final products = await R.i.products();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => SizedBox(
          height: MediaQuery.of(ctx).size.height * .85,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: DropdownButtonFormField<Supplier>(
                initialValue: sup,
                decoration: const InputDecoration(labelText: 'Supplier'),
                items: suppliers.map((s) => DropdownMenuItem(value: s, child: Text('${s.name} (term ${s.termDays} hari)'))).toList(),
                onChanged: (v) => setD(() => sup = v),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final p in products)
                    ListTile(
                      dense: true,
                      title: Text(p.name),
                      subtitle: Text('Modal ${rp(p.costPrice)} - stok ${p.stock}'),
                      trailing: items.where((e) => e.pid == p.id).isEmpty
                          ? TextButton(onPressed: () => setD(() => items.add(_PoDraft(p.id!, p.name, p.costPrice, 1))), child: const Text('+'))
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(onPressed: () => setD(() {
                                final it = items.firstWhere((e) => e.pid == p.id);
                                it.qty += 1;
                              }), icon: const Icon(Icons.add_circle_outline, size: 18)),
                              Text('${items.firstWhere((e) => e.pid == p.id).qty}'),
                              IconButton(onPressed: () => setD(() {
                                final idx = items.indexWhere((e) => e.pid == p.id);
                                if (idx >= 0) {
                                  final it = items[idx];
                                  it.qty -= 1;
                                  if (it.qty <= 0) items.removeAt(idx);
                                }
                              }), icon: const Icon(Icons.remove_circle_outline, size: 18)),
                            ]),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: FilledButton(
                onPressed: items.isEmpty
                    ? null
                    : () async {
                        final id = await R.i.createPO(
                          supplierId: sup!.id!,
                          items: items.map((e) => PoItem(productId: e.pid, name: e.name, qty: e.qty, cost: e.cost)).toList(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (!mounted) return;
                        toast(context, 'PO #$id dibuat (draft)');
                        _reload();
                      },
                child: Text('Simpan PO (${items.length} item)'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _receive(PurchaseOrder po) async {
    final items = await R.i.poItems(po.id!);
    final received = <int, int>{};
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => SizedBox(
          height: MediaQuery.of(ctx).size.height * .7,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Terima barang ${po.poNo}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: items.where((it) => it.productId != null).map((it) {
                  final pid = it.productId!;
                  final pending = it.qty - it.qtyReceived;
                  received[pid] ??= 0;
                  return ListTile(
                    dense: true,
                    title: Text(it.name),
                    subtitle: Text('Dipesan ${it.qty} - diterima ${it.qtyReceived} - sisa $pending'),
                    trailing: SizedBox(
                      width: 110,
                      child: TextField(
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: '0', isDense: true),
                        onChanged: (v) => setD(() => received[pid] = int.tryParse(v) ?? 0),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: FilledButton(
                onPressed: () async {
                  final msg = await R.i.receivePO(poId: po.id!, received: received, user: 'owner');
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (!mounted) return;
                  toast(context, msg);
                  _reload();
                },
                child: const Text('Terima Barang'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Color statusColor(String s) => switch (s) {
          'draft' => const Color(0xFF757575),
          'dipesan' => const Color(0xFF1565C0),
          'sebagian' => const Color(0xFFF9A825),
          'selesai' => const Color(0xFF2E7D32),
          _ => const Color(0xFF757575),
        };
    return Scaffold(
      appBar: AppBar(title: const Text('Purchase Order')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _createPo, icon: const Icon(Icons.add), label: const Text('PO Baru')),
      body: FutureBuilder<List<PurchaseOrder>>(
        future: R.i.poList(),
        builder: (ctx, snap) {
          final pos = snap.data ?? [];
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (pos.isEmpty) {
            return const EmptyState(icon: Icons.assignment_outlined, title: 'Belum ada PO', subtitle: 'Buat PO untuk pesan barang ke supplier');
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: pos.length,
            itemBuilder: (ctx, i) {
              final po = pos[i];
              return Card(
                child: ListTile(
                  title: Text(po.poNo, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text('${fmtDate(DateTime.parse(po.createdAt))} - total ${rp(po.total)}'),
                  trailing: BadgePill(po.status.toUpperCase(), color: statusColor(po.status)),
                  onTap: () => _receive(po),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _PoDraft {
  final int pid;
  final String name;
  final double cost;
  int qty;
  _PoDraft(this.pid, this.name, this.cost, this.qty);
}
