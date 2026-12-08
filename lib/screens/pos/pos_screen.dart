import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/responsive.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/product_provider.dart';
import '../../widgets/common_widgets.dart';
import 'cart_panel.dart';
import 'payment_sheet.dart';
import 'receipt_screen.dart';

/// Halaman Home/Kasir: product grid with photo, price, stock, category filter,
/// real-time multi-criteria search and quick scan. Cart panel beside it.
class PosScreen extends StatefulWidget {
  final bool autoScan;
  const PosScreen({super.key, this.autoScan = false});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().setSearch('');
      if (widget.autoScan) _scan();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _hasCamera {
    try {
      return Platform.isAndroid || Platform.isIOS;
    } catch (_) {
      return false;
    }
  }

  Future<void> _scan() async {
    if (_hasCamera) {
      final String? code = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(builder: (BuildContext c) => const ScannerScreen()),
      );
      if (code != null && code.isNotEmpty) _handleBarcode(code);
    } else {
      final String? code = await inputDialog(context, 'Input Barcode Manual',
          hint: 'Scan dengan scanner USB / ketik kode barcode',
          keyboard: TextInputType.number);
      if (code != null && code.isNotEmpty) _handleBarcode(code);
    }
  }

  Future<void> _handleBarcode(String code) async {
    final ProductProvider products = context.read<ProductProvider>();
    final CartProvider cart = context.read<CartProvider>();
    final Product? p = products.byBarcode(code.trim()) ??
        await products.lookupMaster(code.trim());
    if (!mounted) return;
    if (p == null || p.id.isEmpty) {
      showSnack(context,
          'Barcode $code belum ada di database/master. Tambahkan lewat menu Produk (scan kemasan akan menarik data Open Food Facts).',
          error: true);
      return;
    }
    cart.addProduct(p);
    showSnack(context, '${p.name} masuk keranjang');
  }

  double _subtotal(CartProvider cart) =>
      cart.lines.fold<double>(0, (double s, CartLine l) => s + l.subtotal);

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final ProductProvider products = context.watch<ProductProvider>();
    final CartProvider cart = context.watch<CartProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();
    final bool wide = Responsive.isDesktop(context);
    final List<String> cats = <String>['Semua', ...AppConstants.categories];

    return Scaffold(
      backgroundColor: c.bg,
      body: wide
          ? Row(
              children: [
                Expanded(flex: 7, child: _productArea(c, products, cats)),
                const VerticalDivider(width: 1),
                SizedBox(
                    width: 400,
                    child: CartPanel(
                        isOwner: auth.isOwner, onCheckout: _openPayment)),
              ],
            )
          : Column(
              children: [
                Expanded(child: _productArea(c, products, cats)),
                _mobileCartBar(c, cart),
              ],
            ),
      floatingActionButton: !wide
          ? FloatingActionButton.extended(
              backgroundColor: c.accent,
              onPressed: () => _openCartSheet(context, auth.isOwner),
              icon: Badge(
                isLabelVisible: cart.itemCount > 0,
                label: Text('${cart.itemCount}'),
                child: const Icon(Icons.shopping_cart_outlined),
              ),
              label: Text(
                  cart.isEmpty ? 'Keranjang' : Fmt.rp(_subtotal(cart)),
                  style: const TextStyle(
                      color: Color(0xFF3E2723),
                      fontWeight: FontWeight.w800)),
            )
          : null,
    );
  }

  Widget _productArea(KP c, ProductProvider products, List<String> cats) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (String v) => products.setSearch(v),
                  decoration: const InputDecoration(
                    hintText:
                        'Cari produk (nama, barcode 899..., kategori, kata kunci)',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _scan,
                icon: const Icon(Icons.qr_code_scanner, size: 20),
                label: const Text('Scan'),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            itemCount: cats.length,
            separatorBuilder: (BuildContext _, int i) => const SizedBox(width: 8),
            itemBuilder: (BuildContext _, int i) {
              final bool sel = products.category == cats[i];
              return ChoiceChip(
                label: Text(cats[i]),
                selected: sel,
                onSelected: (bool v) => products.setCategory(cats[i]),
                selectedColor: c.accent,
                labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: sel ? const Color(0xFF3E2723) : c.subtext),
              );
            },
          ),
        ),
        Expanded(
          child: products.filtered.isEmpty
              ? const EmptyState(
                  icon: Icons.search_off,
                  title: 'Produk tidak ditemukan',
                  subtitle:
                      'Coba kata kunci lain, atau tambahkan produk baru di menu Produk.')
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: Responsive.gridColumns(context,
                        phone: 2, tablet: 3, desktop: 4),
                    childAspectRatio: 0.82,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: products.filtered.length,
                  itemBuilder: (BuildContext ctx, int i) {
                    final Product p = products.filtered[i];
                    return _productCard(c, p);
                  },
                ),
        ),
      ],
    );
  }

  Widget _productCard(KP c, Product p) {
    final CartProvider cart = context.read<CartProvider>();
    final bool out = p.isOut;
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: p.isCritical || p.isLow
                ? c.danger.withOpacity(0.4)
                : c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(13)),
                    child: ProductImage(imageUrl: p.imageUrl, size: 200),
                  ),
                ),
                if (p.isConsignment == 1)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: StatusChip(label: 'Titipan', color: c.info),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: c.text)),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: Text(Fmt.rp(p.sellPrice),
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: c.accentDeep)),
                    ),
                    Text(
                      out
                          ? 'Habis'
                          : (p.isCritical
                              ? 'SISA 1!'
                              : 'Sisa ${Fmt.num2(p.stock)}'),
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: out || p.isCritical ? c.danger : c.subtext),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: ElevatedButton(
                    onPressed: out ? null : () => cart.addProduct(p),
                    style: ElevatedButton.styleFrom(padding: EdgeInsets.zero),
                    child: Text(out ? 'Stok Habis' : '+ Keranjang',
                        style: const TextStyle(fontSize: 12.5)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobileCartBar(KP c, CartProvider cart) {
    if (cart.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: c.primaryDeep,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Icon(Icons.shopping_cart_outlined,
                color: Colors.white.withOpacity(0.9)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${cart.itemCount} item di keranjang',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 11)),
                  Text(Fmt.rp(_subtotal(cart)),
                      style: const TextStyle(
                          color: Color(0xFFFBC02D),
                          fontWeight: FontWeight.w900,
                          fontSize: 16)),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () =>
                  _openCartSheet(context, context.read<AuthProvider>().isOwner),
              child: const Text('Bayar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCartSheet(BuildContext context, bool isOwner) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.78,
          child: CartPanel(isOwner: isOwner, onCheckout: _openPayment),
        ),
      ),
    );
  }

  Future<void> _openPayment(BuildContext context) async {
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    final Sale? sale = await Navigator.of(context).push<Sale>(
      MaterialPageRoute<Sale>(builder: (BuildContext cc) => const PaymentSheet()),
    );
    if (sale != null && mounted) {
      await context.read<ProductProvider>().reload();
      await context.read<CustomerProvider>().reload();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
          builder: (BuildContext cc) => ReceiptScreen(sale: sale)));
    }
  }
}

/// Barcode camera scanner (mobile_scanner package, Android/iOS).
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  bool _fired = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Barcode Produk'),
        actions: [
          TextButton(
            onPressed: () async {
              final String? code = await inputDialog(context,
                  'Input Manual Barcode',
                  keyboard: TextInputType.number);
              if (context.mounted) Navigator.pop(context, code);
            },
            child: const Text('Manual'),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            onDetect: (BarcodeCapture capture) {
              if (_fired) return;
              for (final Barcode b in capture.barcodes) {
                final String? code = b.rawValue;
                if (code != null && code.isNotEmpty) {
                  _fired = true;
                  Navigator.pop(context, code);
                  break;
                }
              }
            },
          ),
          Positioned(
            bottom: 24,
            left: 24,
            right: 24,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(12)),
              child: const Text(
                'Arahkan kamera ke barcode kemasan produk',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


/// Wrapper entry used by the Command Center quick actions.
class CashierEntry extends StatelessWidget {
  final bool autoScan;
  const CashierEntry({super.key, this.autoScan = false});

  @override
  Widget build(BuildContext context) => PosScreen(autoScan: autoScan);
}
