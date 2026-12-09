import 'package:material_ui/material_ui.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../services/print_service.dart';
import '../../widgets/common.dart';

/// Promo & coupon management: minimum purchase rules, printable coupons.
class PromoScreen extends StatefulWidget {
  const PromoScreen({super.key});
  @override
  State<PromoScreen> createState() => _PromoScreenState();
}

class _PromoScreenState extends State<PromoScreen> {
  Future<void> _reload() async { setState(() {}); }

  Future<void> _add() async {
    final code = TextEditingController();
    final name = TextEditingController();
    final value = TextEditingController();
    final minP = TextEditingController();
    String type = 'nominal';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        return AlertDialog(
          title: const Text('Promo Baru'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: code, decoration: const InputDecoration(labelText: 'Kode (mis: LEBARAN10)')),
              const SizedBox(height: 8),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama promo')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Tipe'),
                items: const [
                  DropdownMenuItem(value: 'nominal', child: Text('Potongan Rp')),
                  DropdownMenuItem(value: 'percent', child: Text('Diskon %')),
                ],
                onChanged: (v) => setD(() => type = v ?? 'nominal'),
              ),
              const SizedBox(height: 8),
              TextField(controller: value, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nilai (Rp atau %)')),
              const SizedBox(height: 8),
              TextField(controller: minP, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Minimal belanja (Rp)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
          ],
        );
      }),
    );
    if (ok != true) return;
    if (!mounted) return;
    if (code.text.trim().isEmpty || double.tryParse(value.text) == null) {
      toast(context, 'Kode dan nilai wajib diisi');
      return;
    }
    await R.i.savePromo(Promo(
      code: code.text.trim().toUpperCase(),
      name: name.text.trim().isEmpty ? code.text.trim() : name.text.trim(),
      type: type,
      value: double.parse(value.text),
      minPurchase: double.tryParse(minP.text) ?? 0,
    ));
    await R.i.logAudit('PROMO_ADD', code.text.trim().toUpperCase());
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Promo & Kupon')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Promo')),
      body: FutureBuilder<List<Promo>>(
        future: R.i.promos(),
        builder: (ctx, snap) {
          final promos = snap.data ?? [];
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (promos.isEmpty) {
            return const EmptyState(icon: Icons.local_offer_outlined, title: 'Belum ada promo', subtitle: 'Buat promo: potongan Rp atau diskon % dengan minimal belanja');
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: promos.length,
            itemBuilder: (ctx, i) {
              final p = promos[i];
              return Card(
                child: ListTile(
                  leading: Icon(p.active == 1 ? Icons.local_offer : Icons.block, color: p.active == 1 ? const Color(0xFFF9A825) : Theme.of(context).hintColor),
                  title: Text('${p.code} - ${p.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '${p.type == 'percent' ? 'Diskon ${numId(p.value)}%' : 'Potongan ${rp(p.value)}'} - min. belanja ${rp(p.minPurchase)}',
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'toggle') {
                        await R.i.togglePromo(p.id!, p.active != 1);
                        _reload();
                      } else if (v == 'coupon') {
                        final pdf = await PrintService.couponPdf(p);
                        await PrintService.shareReport(pdf, 'kupon-${p.code}');
                      } else if (v == 'delete') {
                        await R.i.deletePromo(p.id!);
                        _reload();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'toggle', child: Text('Aktif/Nonaktif')),
                      PopupMenuItem(value: 'coupon', child: Text('Cetak/Bagikan Kupon PDF')),
                      PopupMenuItem(value: 'delete', child: Text('Hapus')),
                    ],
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
