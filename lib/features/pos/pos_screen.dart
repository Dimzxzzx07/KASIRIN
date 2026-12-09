import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/app_state.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import 'hold_screen.dart';
import 'payment_screen.dart';
import 'package:provider/provider.dart';

/// POS / Kasir: product grid with live search, category filter, barcode
/// scanning, +qty repeat-tap cart, hold transactions and promo codes.
class PosScreen extends StatefulWidget {
  const PosScreen({super.key});
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  List<Product> _products = [];
  List<Map<String, dynamic>> _cats = [];
  int? _cat;
  String _q = '';
  final Map<int, CartItem> _cart = {};
  String? _promoCode;
  double _discount = 0;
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

  void _add(Product p) {
    setState(() {
      final ex = _cart[p.id];
      if (ex != null) {
        ex.qty += 1;
      } else {
        _cart[p.id!] = CartItem(p);
      }
    });
  }

  void _dec(int pid) {
    setState(() {
      final ex = _cart[pid];
      if (ex == null) return;
      ex.qty -= 1;
      if (ex.qty <= 0) _cart.remove(pid);
    });
  }

  double get _subtotal => _cart.values.fold<double>(0, (s, c) => s + c.subtotal);

  Future<void> _scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Scan Barcode')),
          body: MobileScanner(
            onDetect: (capture) {
              for (final b in capture.barcodes) {
                if (b.rawValue != null && b.rawValue!.isNotEmpty) {
                  Navigator.pop(context, b.rawValue);
                  return;
                }
              }
            },
          ),
        ),
      ),
    );
    if (code == null) return;
    final p = await R.i.productByBarcode(code);
    if (!mounted) return;
    if (p != null) {
      _add(p);
      toast(context, '${p.name} masuk keranjang');
    } else {
      toast(context, 'Barcode $code belum terdaftar. Tambahkan di menu Produk.');
    }
  }

  String _catNameOf(Product p) {
    for (final c in _cats) {
      if (c['id'] == p.categoryId) return '${c['name']}';
    }
    return '-';
  }

  Future<void> _openCart() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _CartSheet(
        cart: _cart,
        subtotal: _subtotal,
        promoCode: _promoCode,
        discount: _discount,
        isOwner: context.read<AppState>().isOwner,
        onQty: _dec,
        onHold: () async {
          final ctrl = TextEditingController();
          final label = await showDialog<String>(
            context: ctx,
            builder: (c) => AlertDialog(
              title: const Text('Simpan Transaksi (Hold)'),
              content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'Label, mis: "Bu Ani - nanti bayar sore"')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
                FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim().isEmpty ? 'Hold ${fmtTime(DateTime.now())}' : ctrl.text.trim()), child: const Text('Simpan')),
              ],
            ),
          );
          if (label != null) {
            await R.i.saveHold(label, _cart.values.toList(), _promoCode, _discount);
            if (ctx.mounted) Navigator.pop(ctx, {'action': 'hold'});
          }
        },
      ),
    );
    if (result == null) return;
    if (!mounted) return;
    if (result['action'] == 'hold') {
      setState(() {
        _cart.clear();
        _promoCode = null;
        _discount = 0;
      });
      toast(context, 'Transaksi disimpan (Hold)');
    } else if (result['action'] == 'pay') {
      setState(() => _discount = (result['discount'] as num?)?.toDouble() ?? _discount);
      final done = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentScreen(
            cart: _cart.values.toList(),
            discount: _discount,
            promoCode: _promoCode,
          ),
        ),
      );
      if (done == true) {
        setState(() {
          _cart.clear();
          _promoCode = null;
          _discount = 0;
        });
      }
    } else if (result['action'] == 'promo') {
      setState(() {
        _promoCode = result['code'] as String?;
        _discount = (result['discount'] as num?)?.toDouble() ?? 0;
      });
    }
  }

  Future<void> _openHolds() async {
    final hold = await Navigator.push<Map<String, dynamic>>(context, MaterialPageRoute(builder: (_) => const HoldScreen()));
    if (hold == null) return;
    // Resume held cart.
    final items = (hold['items'] as List).cast<Map<String, dynamic>>();
    setState(() {
      _cart.clear();
      _discount = (hold['discount'] as num?)?.toDouble() ?? 0;
      _promoCode = hold['promo'] as String?;
    });
    for (final it in items) {
      final p = await R.i.productById((it['pid'] as num?)?.toInt() ?? 0);
      if (p != null) {
        setState(() {
          _cart[p.id!] = CartItem(p, qty: (it['qty'] as num?)?.toInt() ?? 1, manualPrice: (it['price'] as num?)?.toDouble());
        });
      }
    }
    await R.i.deleteHold(hold['id'] as int);
    if (!mounted) return;
    toast(context, 'Transaksi dilanjutkan');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kasir'),
        actions: [
          IconButton(onPressed: _openHolds, icon: const Icon(Icons.pause_circle_outline), tooltip: 'Transaksi Ditahan'),
          IconButton(onPressed: _scan, icon: const Icon(Icons.qr_code_scanner), tooltip: 'Scan'),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: TextField(
            onChanged: (v) {
              _q = v;
              _load();
            },
            decoration: const InputDecoration(
              hintText: 'Cari nama / barcode (mis: Indomie, 899...)',
              prefixIcon: Icon(Icons.search),
            ),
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
                child: ChoiceChip(
                  label: const Text('Semua'),
                  selected: _cat == null,
                  onSelected: (_) {
                    setState(() => _cat = null);
                    _load();
                  },
                ),
              ),
              ..._cats.map((c) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text('${c['name']}'),
                      selected: _cat == c['id'],
                      onSelected: (_) {
                        setState(() => _cat = c['id'] as int);
                        _load();
                      },
                    ),
                  )),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _products.isEmpty
                  ? const EmptyState(icon: Icons.inventory_2, title: 'Produk tidak ditemukan', subtitle: 'Tambah produk di menu Produk')
                  : GridView.builder(
                      padding: const EdgeInsets.all(10),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 1.25, mainAxisSpacing: 8, crossAxisSpacing: 8),
                      itemCount: _products.length,
                      itemBuilder: (ctx, i) {
                        final p = _products[i];
                        final low = p.isLow;
                        return InkWell(
                          onTap: () => _add(p),
                          onLongPress: () {
                            showDialog(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: Text(p.name),
                                content: Text(
                                  'Barcode: ${p.barcode.isEmpty ? '- (konsinyasi/internal)' : p.barcode}\n'
                                  'Harga: ${rp(p.sellPrice)}\n'
                                  '${context.read<AppState>().isOwner ? 'Modal: ${rp(p.costPrice)}\nMargin: ${rp(p.margin)}\n' : ''}'
                                  'Stok: ${p.stock} ${p.unit} (min ${p.minStock})\n'
                                  'Kategori: ${_catNameOf(p)}'
                                  '${p.expiryDate != null ? '\nKadaluarsa: ${fmtDate(DateTime.parse(p.expiryDate!))}' : ''}',
                                ),
                                actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tutup'))],
                              ),
                            );
                          },
                          child: Card(
                            margin: EdgeInsets.zero,
                            color: Theme.of(context).brightness == Brightness.dark ? null : const Color(0xFFFFF8E1),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
                                    const Spacer(),
                                    Text(rp(p.sellPrice), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Theme.of(context).colorScheme.primary)),
                                  ]),
                                ),
                                const SizedBox(height: 6),
                                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                  BadgePill(low ? 'Stok ${p.stock}' : '${p.stock} ${p.unit}', color: low ? const Color(0xFFC62828) : const Color(0xFF2E7D32)),
                                  if (_cart[p.id] != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(10)),
                                      child: Text('x${_cart[p.id]!.qty}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                                    ),
                                ]),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ]),
      bottomNavigationBar: _cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2A1F1B) : const Color(0xFF5D4037),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text('${_cart.length} produk - ${_cart.values.fold(0, (s, c) => s + c.qty)} item',
                          style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                      Text(rp(_subtotal), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                  ElevatedButton(onPressed: _openCart, child: const Text('Keranjang')),
                ]),
              ),
            ),
    );
  }
}

class _CartSheet extends StatefulWidget {
  final Map<int, CartItem> cart;
  final double subtotal;
  final String? promoCode;
  final double discount;
  final bool isOwner;
  final void Function(int) onQty;
  final Future<void> Function() onHold;
  const _CartSheet({
    required this.cart,
    required this.subtotal,
    required this.promoCode,
    required this.discount,
    required this.isOwner,
    required this.onQty,
    required this.onHold,
  });

  @override
  State<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends State<_CartSheet> {
  late String? promo = widget.promoCode;
  late double discount = widget.discount;
  final _promoCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    double subtotal = widget.cart.values.fold<double>(0, (s, c) => s + c.subtotal);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * .78,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const Text('Keranjang', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const Spacer(),
              TextButton.icon(onPressed: widget.onHold, icon: const Icon(Icons.pause_circle_outline, size: 18), label: const Text('Tahan')),
            ]),
          ),
          Expanded(
            child: widget.cart.isEmpty
                ? const EmptyState(icon: Icons.shopping_cart_outlined, title: 'Keranjang kosong', subtitle: 'Tap produk untuk menambah')
                : ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: widget.cart.entries.map((e) {
                      final c = e.value;
                      return Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.product.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            Text('${rp(c.manualPrice)} x ${c.qty} = ${rp(c.subtotal)}', style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor)),
                          ]),
                        ),
                        IconButton(onPressed: () {
                          widget.onQty(e.key);
                          setState(() {});
                        }, icon: const Icon(Icons.remove_circle_outline)),
                        Text('${c.qty}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        IconButton(
                          onPressed: () {
                            c.qty += 1;
                            setState(() {});
                          },
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ]);
                    }).toList(),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (promo != null)
                Row(children: [
                  const Icon(Icons.local_offer, size: 16, color: Color(0xFFF9A825)),
                  const SizedBox(width: 6),
                  Text('Promo: $promo', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  TextButton(onPressed: () => setState(() => promo = null), child: const Text('Hapus')),
                ]),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _promoCtrl,
                    decoration: const InputDecoration(hintText: 'Kode promo', isDense: true),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final p = await R.i.promoByCode(_promoCtrl.text.trim().toUpperCase());
                    if (!context.mounted) return;
                    if (p == null) {
                      toast(context, 'Kode promo tidak valid');
                      return;
                    }
                    if (subtotal < p.minPurchase) {
                      toast(context, 'Min. belanja ${rp(p.minPurchase)} untuk promo ini');
                      return;
                    }
                    final disc = p.type == 'percent' ? subtotal * p.value / 100 : p.value;
                    setState(() {
                      promo = p.code;
                      discount = disc > subtotal ? subtotal : disc;
                    });
                    if (context.mounted) {
                      Navigator.pop(context, {'action': 'promo', 'code': p.code, 'discount': discount});
                    }
                  },
                  child: const Text('Pakai'),
                ),
              ]),
              if (widget.isOwner) ...[
                const SizedBox(height: 4),
                TextField(
                  decoration: InputDecoration(hintText: 'Diskon manual (Rp)${discount > 0 ? ' - saat ini ${numId(discount)}' : ''}', isDense: true),
                  keyboardType: TextInputType.number,
                  onChanged: (v) => discount = double.tryParse(v) ?? 0,
                ),
              ],
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Total', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                Text(rp((subtotal - discount).clamp(0, double.infinity)), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF5D4037))),
              ]),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: widget.cart.isEmpty
                    ? null
                    : () => Navigator.pop(context, {'action': 'pay', 'discount': discount}),
                icon: const Icon(Icons.payments),
                label: const Text('Bayar Sekarang'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
