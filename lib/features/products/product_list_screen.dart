import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../services/print_service.dart';
import '../../widgets/common.dart';
import 'product_form_screen.dart';
import 'package:provider/provider.dart';

/// Product list: multi-condition search (name / barcode), owner sees cost
/// & margin, entry point to add/edit, price history, barcode labels.
class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});
  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  String _q = '';
  int? _cat;
  List<Product> _products = [];
  List<Map<String, dynamic>> _cats = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ps = await R.i.products(query: _q, categoryId: _cat);
    final cs = await R.i.categories();
    if (!mounted) return;
    setState(() {
      _products = ps;
      _cats = cs;
      _loading = false;
    });
  }

  Future<void> _priceHistory(Product p) async {
    final rows = await R.i.priceHistory(p.id!);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView(padding: const EdgeInsets.all(16), children: [
        Text('Riwayat Harga - ${p.name}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 8),
        if (rows.isEmpty) const Text('Belum ada perubahan harga'),
        ...rows.map((r) => ListTile(
              dense: true,
              title: Text('Jual: ${rp((r['old_sell'] as num?) ?? 0)} -> ${rp((r['new_sell'] as num?) ?? 0)}'),
              subtitle: Text('Modal: ${rp((r['old_cost'] as num?) ?? 0)} -> ${rp((r['new_cost'] as num?) ?? 0)} - ${fmtDateTime(DateTime.parse(r['changed_at'] as String))}', style: const TextStyle(fontSize: 11)),
            )),
      ]),
    );
  }

  Future<void> _printLabel(Product p) async {
    if (p.barcode.isEmpty) {
      toast(context, 'Produk belum punya barcode. Generate di form produk.');
      return;
    }
    final pdf = await PrintService.labelPdf(p);
    await PrintService.printPdfDialog(pdf, 'label-${p.name}');
  }

  @override
  Widget build(BuildContext context) {
    final isOwner = context.watch<AppState>().isOwner;
    return Scaffold(
      appBar: AppBar(title: const Text('Produk')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductFormScreen()));
          _load();
        },
        icon: const Icon(Icons.add),
        label: const Text('Produk'),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: TextField(
            onChanged: (v) {
              _q = v;
              _load();
            },
            decoration: const InputDecoration(hintText: 'Cari nama / barcode (mis: Indomie, 899...)', prefixIcon: Icon(Icons.search)),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(label: const Text('Semua'), selected: _cat == null, onSelected: (_) { setState(() => _cat = null); _load(); }),
              ),
              ..._cats.map((c) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text('${c['name']}'),
                      selected: _cat == c['id'],
                      onSelected: (_) { setState(() => _cat = c['id'] as int); _load(); },
                    ),
                  )),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: _products.length,
                  itemBuilder: (ctx, i) {
                    final p = _products[i];
                    String catName = '-';
                    for (final c in _cats) {
                      if (c['id'] == p.categoryId) {
                        catName = '${c['name']}';
                        break;
                      }
                    }
                    return Card(
                      child: ListTile(
                        onTap: () async {
                          await Navigator.push(context, MaterialPageRoute(builder: (_) => ProductFormScreen(product: p)));
                          _load();
                        },
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${rp(p.sellPrice)} - $catName - ${p.barcode.isEmpty ? 'tanpa barcode' : p.barcode}'
                          '${isOwner ? '\nModal ${rp(p.costPrice)} - margin ${rp(p.margin)}' : ''}',
                          style: const TextStyle(fontSize: 11.5),
                          maxLines: isOwner ? 3 : 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          BadgePill(p.isLow ? 'Stok ${p.stock}!' : 'Stok ${p.stock}', color: p.isLow ? const Color(0xFFC62828) : const Color(0xFF2E7D32)),
                          const SizedBox(height: 6),
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(icon: const Icon(Icons.history, size: 18), onPressed: () => _priceHistory(p), tooltip: 'Riwayat Harga'),
                            if (isOwner) IconButton(icon: const Icon(Icons.label_outline, size: 18), onPressed: () => _printLabel(p), tooltip: 'Label Barcode'),
                          ]),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
