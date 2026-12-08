import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../core/models/models.dart';
import '../../providers/promo_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common_widgets.dart';

/// Cart panel: item list with qty steppers, discounts, voucher, totals,
/// Hold Transaction and the checkout button.
class CartPanel extends StatelessWidget {
  final bool isOwner;
  final void Function(BuildContext) onCheckout;
  const CartPanel({super.key, required this.isOwner, required this.onCheckout});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final CartProvider cart = context.watch<CartProvider>();
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final double total = cart.total(settings);
    final double ppn = cart.ppnAmount(settings);

    return Container(
      color: c.bg,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
            child: Row(
              children: [
                Icon(Icons.shopping_cart_outlined, color: c.primary, size: 20),
                const SizedBox(width: 8),
                Text('Keranjang (${cart.itemCount})',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: c.text)),
                const Spacer(),
                IconButton(
                  tooltip: 'Hold Transaksi',
                  onPressed: cart.isEmpty
                      ? null
                      : () => _holdDialog(context, cart),
                  icon: const Icon(Icons.pause_circle_outline, size: 20),
                ),
                IconButton(
                  tooltip: 'Transaksi Ditahan',
                  onPressed: () => _openHolds(context),
                  icon: Badge(
                      isLabelVisible: cart.holds.isNotEmpty,
                      label: Text('${cart.holds.length}'),
                      child: const Icon(Icons.list_alt, size: 20)),
                ),
                if (!cart.isEmpty)
                  IconButton(
                    tooltip: 'Kosongkan',
                    onPressed: () => cart.clear(),
                    icon: Icon(Icons.delete_outline,
                        size: 20, color: c.danger),
                  ),
              ],
            ),
          ),
          Expanded(
            child: cart.isEmpty
                ? const EmptyState(
                    icon: Icons.shopping_cart_outlined,
                    title: 'Keranjang kosong',
                    subtitle:
                        'Klik tombol + pada produk. Klik 1x = 1 item, klik 2x = 2, dst.')
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    itemCount: cart.lines.length,
                    itemBuilder: (BuildContext ctx, int i) {
                      final CartLine l = cart.lines[i];
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(l.product.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13, color: c.text)),
                                  const SizedBox(height: 2),
                                  Text(
                                      '${Fmt.rp(l.product.sellPrice)} x ${Fmt.num2(l.qty)} = ${Fmt.rp(l.subtotal)}',
                                      style: TextStyle(
                                          fontSize: 11.5, color: c.subtext)),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  cart.decrement(l.product.id),
                              icon: Icon(Icons.remove_circle_outline,
                                  size: 22, color: c.danger),
                            ),
                            Text(Fmt.num2(l.qty),
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15, color: c.text)),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  cart.increment(l.product.id),
                              icon: Icon(Icons.add_circle_outline,
                                  size: 22, color: c.success),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.cardYellow,
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: Column(
              children: [
                _row(c, 'Subtotal', Fmt.rp(cart.subtotal)),
                if (cart.discount > 0)
                  _row(c, 'Diskon', '-${Fmt.rp(cart.discount)}',
                      color: c.danger),
                _row(c, 'PPN', Fmt.rp(ppn)),
                if (cart.adminFee > 0)
                  _row(c, 'Biaya admin QRIS', Fmt.rp(cart.adminFee)),
                const Divider(height: 14),
                Row(
                  children: [
                    Text('TOTAL',
                        style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14, color: c.text)),
                    const Spacer(),
                    Text(Fmt.rp(total),
                        style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 19, color: c.accentDeep)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _voucherDialog(context, cart),
                        icon: const Icon(Icons.local_offer_outlined, size: 18),
                        label: Text(
                            cart.appliedPromo?.code ?? 'Voucher',
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    if (isOwner) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => _discountDialog(context, cart),
                        icon: const Icon(Icons.percent, size: 18),
                        label: Text(cart.manualDiscount > 0
                            ? Fmt.rp(cart.manualDiscount)
                            : 'Diskon'),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed:
                        cart.isEmpty ? null : () => onCheckout(context),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: c.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Bayar Sekarang',
                        style: TextStyle(fontSize: 15)),
                  ),
                ),
                if (cart.voucherError.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(cart.voucherError,
                        style: TextStyle(color: c.danger, fontSize: 11)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(KP c, String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: c.subtext)),
          const Spacer(),
          Text(value,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: color ?? c.text)),
        ],
      ),
    );
  }

  Future<void> _holdDialog(BuildContext context, CartProvider cart) async {
    final String? label = await inputDialog(context, 'Hold Transaksi',
        hint: 'Label (mis. pelanggan Bu Siti)');
    if (label == null) return;
    final AuthProvider auth = context.read<AuthProvider>();
    await cart.holdCurrent(label, auth.currentUserName);
    await cart.loadHolds(auth.currentUserName);
    if (context.mounted) {
      showSnack(context,
          'Transaksi ditahan. Panggil kembali lewat tombol daftar hold.');
    }
  }

  Future<void> _openHolds(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.65,
        child: const HoldListScreen(),
      ),
    );
  }

  Future<void> _voucherDialog(BuildContext context, CartProvider cart) async {
    final PromoProvider promos = context.read<PromoProvider>();
    await promos.reload();
    final KP c = KP.of(context);
    final List<Promo> usable = promos.activePromos;
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Voucher / Kupon Aktif',
                  style: TextStyle(fontWeight: FontWeight.w800,
                      fontSize: 15, color: c.text)),
            ),
            ...usable.map((Promo p) => ListTile(
                  leading: Icon(Icons.local_offer, color: c.accentDeep),
                  title: Text('${p.code} - ${p.type == 'percent' ? '${p.value.toStringAsFixed(0)}%' : Fmt.rp(p.value)}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      'Min. ${Fmt.rp(p.minPurchase)}${p.maxDiscount > 0 ? ' - max ${Fmt.rp(p.maxDiscount)}' : ''}',
                      style: const TextStyle(fontSize: 11.5)),
                  trailing: FilledButton(
                    onPressed: () async {
                      final bool ok = await cart.applyVoucher(p.code, promos.promos);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted && ok) {
                        showSnack(context, 'Voucher ${p.code} diterapkan');
                      }
                    },
                    child: const Text('Pakai'),
                  ),
                )),
            if (usable.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Belum ada voucher aktif',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.subtext)),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _discountDialog(BuildContext context, CartProvider cart) async {
    final String? v = await inputDialog(context, 'Diskon Manual (Rp)',
        keyboard: TextInputType.number);
    if (v == null) return;
    final double d = double.tryParse(v.replaceAll('.', '')) ?? 0;
    cart.setManualDiscount(d);
  }
}

/// Hold transaction list (resume / delete).
class HoldListScreen extends StatelessWidget {
  const HoldListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final CartProvider cart = context.watch<CartProvider>();
    final ProductProvider products = context.watch<ProductProvider>();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text('Transaksi Ditahan (Hold)',
                style: TextStyle(fontWeight: FontWeight.w800,
                    fontSize: 16, color: c.text)),
          ),
          Expanded(
            child: cart.holds.isEmpty
                ? const EmptyState(
                    icon: Icons.pause_circle_outline,
                    title: 'Tidak ada transaksi ditahan',
                    subtitle:
                        'Tahan transaksi aktif agar bisa melayani pembeli lain, lalu panggil kembali di sini.')
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: cart.holds.length,
                    itemBuilder: (BuildContext ctx, int i) {
                      final HeldSale h = cart.holds[i];
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(h.label,
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14, color: c.text)),
                                  Text(
                                      '${h.cashierName} - ${Fmt.dateTime(Fmt.parseDate(h.createdAt))}',
                                      style: TextStyle(
                                          fontSize: 11, color: c.subtext)),
                                ],
                              ),
                            ),
                            FilledButton(
                              onPressed: () async {
                                final bool ok = await cart.resumeHold(h, products);
                                if (context.mounted) {
                                  if (ok) {
                                    Navigator.pop(context);
                                  } else {
                                    showSnack(context,
                                        'Selesaikan keranjang aktif dulu',
                                        error: true);
                                  }
                                }
                              },
                              child: const Text('Lanjutkan'),
                            ),
                            IconButton(
                              onPressed: () =>
                                  cart.deleteHold(h, h.cashierName),
                              icon: Icon(Icons.delete_outline,
                                  color: c.danger, size: 20),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
