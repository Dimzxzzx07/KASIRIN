import 'package:material_ui/material_ui.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import '../../data/repo_ext.dart';

/// Consignment (Konsinyasi): supplier goods stored in our shop.
/// Shows consignment stock per supplier and estimated payable
/// (sold value minus settlements), with a settle action.
class ConsignmentScreen extends StatefulWidget {
  const ConsignmentScreen({super.key});
  @override
  State<ConsignmentScreen> createState() => _ConsignmentScreenState();
}

class _ConsignmentScreenState extends State<ConsignmentScreen> {
  Future<void> _reload() async { setState(() {}); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Konsinyasi')),
      body: FutureBuilder<List<dynamic>>(
        future: Future.wait([R.i.consignmentStock(), R.i.consignmentPayable(), R.i.suppliers()]),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final stock = snap.data?[0] as List<Map<String, dynamic>>;
          final payable = snap.data?[1] as Map<String, double>;
          final suppliers = snap.data?[2] as List<Supplier>;
          if (stock.isEmpty) {
            return const EmptyState(
              icon: Icons.store_mall_directory_outlined,
              title: 'Belum ada stok konsinyasi',
              subtitle: 'Tandai produk "Konsinyasi" + pilih supplier di form produk',
            );
          }
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              ...suppliers.where((s) => stock.any((p) => p['supplier_id'] == s.id)).map((s) {
                final items = stock.where((p) => p['supplier_id'] == s.id).toList();
                final pay = payable['${s.id}'] ?? 0;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.store, size: 18),
                        const SizedBox(width: 6),
                        Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800))),
                        Text('Est. bayar: ${rp(pay < 0 ? 0 : pay)}', style: TextStyle(fontWeight: FontWeight.w800, color: pay > 0 ? const Color(0xFFC62828) : const Color(0xFF2E7D32))),
                      ]),
                      const SizedBox(height: 8),
                      ...items.map((p) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${p['name']}'),
                            subtitle: Text('Stok toko: ${p['stock']} ${p['unit']} - modal ${rp((p['cost_price'] as num?) ?? 0)}'),
                          )),
                      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                        TextButton(
                          onPressed: pay <= 0
                              ? null
                              : () => confirmDialog(
                                    context,
                                    title: 'Setor ke supplier?',
                                    message: 'Catat penyelesaian ${rp(pay)} untuk ${s.name}?',
                                    onYes: () async {
                                      await R.i.settleConsignment(s.id!, pay);
                                      _reload();
                                    },
                                  ),
                          child: const Text('Setor / Settle'),
                        ),
                      ]),
                    ]),
                  ),
                );
              }),
              const SponsorFooter(),
            ],
          );
        },
      ),
    );
  }
}
