import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/models/models.dart';
import '../../core/services/print_service.dart';
import '../../core/services/report_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/promo_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 3 - Promo, voucher & kupon with min-purchase rules, printing to
/// Bluetooth thermal printers and PDF sharing.
class PromoScreen extends StatelessWidget {
  const PromoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final PromoProvider prov = context.watch<PromoProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Promo, Voucher & Kupon')),
      floatingActionButton: auth.isOwner
          ? FloatingActionButton.extended(
              onPressed: () => _form(context, null),
              icon: const Icon(Icons.add),
              label: const Text('Promo Baru'))
          : null,
      body: prov.promos.isEmpty
          ? const EmptyState(
              icon: Icons.local_offer_outlined,
              title: 'Belum ada promo/voucher',
              subtitle:
                  'Buat promo diskon produk/transaksi atau voucher dengan syarat minimal pembelian. Voucher bisa dicetak langsung ke printer Bluetooth atau dibagikan sebagai PDF.')
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: prov.promos.length,
              itemBuilder: (BuildContext ctx, int i) {
                final Promo p = prov.promos[i];
                return Card(
                  child: ListTile(
                    leading: Icon(Icons.local_offer,
                        color: p.usable ? c.accentDeep : c.subtext),
                    title: Text('${p.code} - ${p.type == 'percent' ? '${p.value.toStringAsFixed(0)}%' : Fmt.rp(p.value)}',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: p.usable ? c.text : c.subtext)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Min. belanja ${Fmt.rp(p.minPurchase)}'
                            '${p.maxDiscount > 0 ? ' | max ${Fmt.rp(p.maxDiscount)}' : ''}'),
                        if (p.activeUntil.isNotEmpty)
                          Text(
                              'Berlaku s.d. ${Fmt.date(Fmt.parseDate(p.activeUntil))} - terpakai ${p.usedCount}x'),
                      ],
                    ),
                    trailing: StatusChip(
                      label: p.usable
                          ? 'AKTIF'
                          : 'NONAKTIF',
                      color: p.usable ? c.success : c.subtext,
                    ),
                    onTap: () => _actions(context, p),
                  ),
                );
              },
            ),
    );
  }

  void _actions(BuildContext context, Promo p) {
    final KP c = KP.of(context);
    final PromoProvider prov = context.read<PromoProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Icon(Icons.print, color: c.primary),
              title: const Text('Cetak Voucher ke Printer Bluetooth'),
              onTap: () async {
                Navigator.pop(ctx);
                final SettingsProvider settings =
                    context.read<SettingsProvider>();
                if (!PrintService.bluetoothSupported) {
                  showSnack(context,
                      'Cetak Bluetooth tersedia di Android. Gunakan PDF di platform lain.',
                      error: true);
                  return;
                }
                if (settings.printerMac.isEmpty) {
                  showSnack(context, 'Atur printer di Print Center dulu.',
                      error: true);
                  return;
                }
                final bool ok = await PrintService.connect(settings.printerMac);
                if (!ok) {
                  if (context.mounted) {
                    showSnack(context, 'Gagal terhubung printer', error: true);
                  }
                  return;
                }
                final List<int> bytes =
                    await PrintService.voucherBytes(p, settings.storeName);
                await PrintService.printBytes(bytes);
                if (context.mounted) {
                  showSnack(context, 'Voucher dikirim ke printer');
                }
              },
            ),
            ListTile(
              leading: Icon(Icons.picture_as_pdf, color: c.danger),
              title: const Text('Bagikan PDF Voucher (WhatsApp)'),
              onTap: () async {
                Navigator.pop(ctx);
                await ReportService.shareVoucherPdf(p);
              },
            ),
            if (auth.isOwner) ...[
              ListTile(
                leading: Icon(p.isActive == 1 ? Icons.pause : Icons.play_arrow,
                    color: c.info),
                title: Text(p.isActive == 1
                    ? 'Nonaktifkan Promo'
                    : 'Aktifkan Promo'),
                onTap: () async {
                  await prov.updatePromo(p,
                      {'isActive': p.isActive == 1 ? 0 : 1}, auth: auth);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
              ListTile(
                leading: Icon(Icons.edit, color: c.primary),
                title: const Text('Edit'),
                onTap: () {
                  Navigator.pop(ctx);
                  _form(context, p);
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline, color: c.danger),
                title: Text('Hapus', style: TextStyle(color: c.danger)),
                onTap: () async {
                  Navigator.pop(ctx);
                  if (await confirmDialog(context, 'Hapus Promo',
                      'Hapus voucher ${p.code}?')) {
                    await prov.deletePromo(p, auth: auth);
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _form(BuildContext context, Promo? existing) async {
    final PromoProvider prov = context.read<PromoProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final TextEditingController code =
        TextEditingController(text: existing?.code ?? '');
    final TextEditingController value = TextEditingController(
        text: existing != null ? existing.value.toStringAsFixed(0) : '');
    final TextEditingController minP = TextEditingController(
        text: existing != null ? existing.minPurchase.round().toString() : '0');
    final TextEditingController maxD = TextEditingController(
        text: existing != null ? existing.maxDiscount.round().toString() : '0');
    final TextEditingController desc =
        TextEditingController(text: existing?.description ?? '');
    String type = existing?.type ?? 'nominal';
    DateTime until = existing != null && existing.activeUntil.isNotEmpty
        ? Fmt.parseDate(existing.activeUntil)
        : DateTime.now().add(const Duration(days: 30));

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(bctx).viewInsets.bottom,
              left: 16, right: 16, top: 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(existing == null ? 'Promo / Voucher Baru' : 'Edit Promo',
                    style: TextStyle(fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: Theme.of(bctx).colorScheme.primary)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: TextField(
                        controller: code,
                        decoration: const InputDecoration(
                            labelText: 'Kode Voucher *',
                            hintText: 'mis. GRISISANTAI')),
                  ),
                  IconButton(
                    onPressed: () {
                      code.text =
                          'KSR${DateTime.now().millisecondsSinceEpoch % 100000}';
                      setM(() {});
                    },
                    icon: const Icon(Icons.auto_fix_high),
                    tooltip: 'Generate kode',
                  ),
                ]),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment<String>(
                        value: 'nominal', label: Text('Nominal (Rp)')),
                    ButtonSegment<String>(
                        value: 'percent', label: Text('Persen (%)')),
                  ],
                  selected: <String>{type},
                  onSelectionChanged: (Set<String> s) =>
                      setM(() => type = s.first),
                ),
                TextField(controller: value,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: type == 'percent'
                            ? 'Nilai diskon (%)'
                            : 'Nilai diskon (Rp)')),
                TextField(controller: minP,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Syarat minimal pembelian (Rp) *')),
                TextField(controller: maxD,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Max diskon (Rp, 0 = tanpa batas)')),
                TextField(controller: desc,
                    decoration: const InputDecoration(
                        labelText: 'Keterangan')),
                OutlinedButton(
                  onPressed: () async {
                    final DateTime? d = await showDatePicker(
                      context: bctx,
                      initialDate: until,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) setM(() => until = d);
                  },
                  child: Text('Berlaku sampai: ${Fmt.date(until)}'),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () async {
                    if (code.text.trim().isEmpty ||
                        (double.tryParse(value.text) ?? 0) <= 0) {
                      showSnack(bctx, 'Kode & nilai diskon wajib diisi',
                          error: true);
                      return;
                    }
                    final Promo p = PromoProvider.build(
                      code: code.text,
                      type: type,
                      value: double.tryParse(value.text) ?? 0,
                      minPurchase:
                          double.tryParse(minP.text.replaceAll('.', '')) ?? 0,
                      maxDiscount:
                          double.tryParse(maxD.text.replaceAll('.', '')) ?? 0,
                      until: until,
                      description: desc.text,
                    );
                    if (existing == null) {
                      await prov.addPromo(p, auth: auth);
                    } else {
                      await prov.updatePromo(existing, {
                        'code': code.text.toUpperCase(),
                        'type': type,
                        'value': double.tryParse(value.text) ?? 0,
                        'minPurchase':
                            double.tryParse(minP.text.replaceAll('.', '')) ?? 0,
                        'maxDiscount':
                            double.tryParse(maxD.text.replaceAll('.', '')) ?? 0,
                        'activeUntil': until.toIso8601String(),
                        'description': desc.text,
                      }, auth: auth);
                    }
                    if (bctx.mounted) Navigator.pop(bctx);
                  },
                  child: const Text('Simpan Promo'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
