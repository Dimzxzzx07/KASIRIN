import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import 'consignment_screen.dart';
import 'opname_screen.dart';
import 'po_screen.dart';

/// Inventory hub: low stock, expiry tracking, stock opname, purchase
/// orders and consignment.
class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stok & Inventori')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _tile(context, Icons.warning_amber_outlined, 'Stok Menipis', 'Produk dengan stok <= stok minimal', () async {
            final lows = await R.i.lowStock();
            if (!context.mounted) return;
            _listSheet(context, 'Stok Menipis', lows.map((p) => ListTile(
              title: Text(p.name),
              trailing: Badge('Sisa ${p.stock} ${p.unit}', color: p.isCritical ? const Color(0xFFC62828) : const Color(0xFFF9A825)),
            )).toList());
          }),
          _tile(context, Icons.event_busy_outlined, 'Kadaluarsa', 'Produk mendekati / lewat masa berlaku', () async {
            final exp = await R.i.expiring(30);
            if (!context.mounted) return;
            _listSheet(context, 'Kadaluarsa (30 hari)', exp.map((p) {
              final d = DateTime.parse(p.expiryDate!);
              final days = d.difference(DateTime.now()).inDays;
              return ListTile(
                title: Text(p.name),
                subtitle: Text('${fmtDate(d)} - ${days < 0 ? 'KADALUARSA' : '$days hari lagi'}'),
                trailing: Badge('${p.stock} ${p.unit}', color: days < 0 ? const Color(0xFFC62828) : const Color(0xFFF9A825)),
              );
            }).toList());
          }),
          _tile(context, Icons.rule_outlined, 'Stock Opname', 'Selisih fisik vs sistem + alasan', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OpnameScreen()))),
          _tile(context, Icons.assignment_outlined, 'Purchase Order', 'draft -> dipesan -> sebagian -> selesai (otomatis stok & utang)', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PoScreen()))),
          _tile(context, Icons.store_mall_directory_outlined, 'Konsinyasi', 'Stok titipan supplier & estimasi bayar', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ConsignmentScreen()))),
          _tile(context, Icons.inventory_outlined, 'Nilai Stok', 'Total nilai modal seluruh stok', () async {
            final v = await R.i.stockValue();
            final c = await R.i.productCount();
            if (!context.mounted) return;
            _listSheet(context, 'Nilai Stok', [
              ListTile(title: const Text('Total nilai modal'), trailing: Text(rp(v), style: const TextStyle(fontWeight: FontWeight.w800))),
              ListTile(title: const Text('Jumlah produk'), trailing: Text('$c')),
            ]);
          }),
        ],
      ),
      bottomNavigationBar: const Padding(padding: EdgeInsets.all(10), child: SponsorFooter(compact: true)),
    );
  }

  Widget _tile(BuildContext ctx, IconData icon, String title, String sub, VoidCallback onTap) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: Theme.of(ctx).colorScheme.primary.withOpacity(.1),
          child: Icon(icon, color: Theme.of(ctx).colorScheme.primary),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(sub, style: const TextStyle(fontSize: 11.5)),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  void _listSheet(BuildContext ctx, String title, List<Widget> items) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      builder: (b) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .6,
        builder: (b, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 8),
            ...(items.isEmpty ? [const EmptyState(icon: Icons.check_circle_outline, title: 'Aman, tidak ada item')] : items),
          ],
        ),
      ),
    );
  }
}
