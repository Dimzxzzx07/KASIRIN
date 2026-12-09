import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../services/print_service.dart';
import '../../widgets/common.dart';

/// Transaction history with filters, detail view, void (owner only),
/// and receipt re-print / PDF share.
class TransactionsScreen extends StatefulWidget {
  final bool embedded;
  const TransactionsScreen({super.key, this.embedded = false});
  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  String _filter = '';
  String _q = '';
  List<Txn> _txns = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final t = await R.i.transactions(paymentType: _filter.isEmpty ? null : _filter, query: _q.isEmpty ? null : _q);
    if (!mounted) return;
    setState(() {
      _txns = t;
      _loading = false;
    });
  }

  Future<void> _detail(Txn t) async {
    final app = context.read<AppState>();
    final items = await R.i.txnItems(t.id!);
    final isOwner = app.isOwner;
    final user = app.role;
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .75,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            Text(t.invoiceNo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            Text('${fmtDateTime(DateTime.parse(t.createdAt))} - kasir: ${t.cashier} - ${t.paymentType.toUpperCase()}'),
            const Divider(),
            ...items.map((it) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Expanded(child: Text('${it.name} x${it.qty}')),
                    Text(rp(it.subtotal)),
                  ]),
                )),
            const Divider(),
            _row('Subtotal', rp(t.subtotal)),
            if (t.discount > 0) _row('Diskon', '- ${rp(t.discount)}'),
            if (t.tax > 0) _row('PPN', rp(t.tax)),
            if (t.adminFee > 0) _row('Admin QRIS', rp(t.adminFee)),
            _row('Total', rp(t.total), bold: true),
            _row('Bayar', rp(t.paid)),
            if (t.changeAmount > 0) _row('Kembali', rp(t.changeAmount)),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: FilledButton.icon(onPressed: () => _reprint(t, items), icon: const Icon(Icons.share), label: const Text('PDF'))),
              const SizedBox(width: 8),
              Expanded(child: FilledButton.icon(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close), label: const Text('Tutup'))),
            ]),
            if (isOwner)
              TextButton.icon(
                onPressed: () => confirmDialog(ctx,
                    title: 'Void Transaksi?',
                    message: 'Stok produk akan dikembalikan dan transaksi ditandai VOID. Aksi tercatat di audit log.',
                    onYes: () async {
                      await R.i.voidTransaction(t.id!, user);
                      if (ctx.mounted) Navigator.pop(ctx);
                      _load();
                    }, yesText: 'Void'),
                icon: const Icon(Icons.block, color: Color(0xFFC62828)),
                label: const Text('Void Transaksi (Pemilik)', style: TextStyle(color: Color(0xFFC62828))),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _reprint(Txn t, List<TxnItem> items) async {
    final store = await R.i.activeStore();
    final pdf = await PrintService.receiptPdf(
      txn: t, items: items,
      storeName: store?.name ?? 'KASIRIN', storeAddress: store?.address ?? '', storePhone: store?.phone ?? '',
      paperMm: await R.i.getInt('paper_width', 58),
    );
    await PrintService.shareReceiptPdf(pdf, t.invoiceNo);
  }

  Widget _row(String k, String v, {bool bold = false}) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(k, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w400)),
      Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w400)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(children: [
      if (!widget.embedded)
        AppBar(title: const Text('Transaksi'), automaticallyImplyLeading: false)
      else
        const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: TextField(
          onChanged: (v) {
            _q = v;
            _load();
          },
          decoration: const InputDecoration(hintText: 'Cari no. invoice...', prefixIcon: Icon(Icons.search), isDense: true),
        ),
      ),
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(10),
          children: [
            ...['', 'tunai', 'qris', 'kasbon', 'campuran'].map((f) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(f.isEmpty ? 'Semua' : f.toUpperCase()),
                  selected: _filter == f,
                  onSelected: (_) {
                    setState(() => _filter = f);
                    _load();
                  },
                ),
              );
            }),
          ],
        ),
      ),
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _txns.isEmpty
                ? const EmptyState(icon: Icons.receipt_long, title: 'Belum ada transaksi')
                : ListView.builder(
                    padding: const EdgeInsets.all(10),
                    itemCount: _txns.length,
                    itemBuilder: (ctx, i) {
                      final t = _txns[i];
                      return Card(
                        child: ListTile(
                          onTap: () => _detail(t),
                          leading: Icon(switch (t.paymentType) {
                            'tunai' => Icons.payments_outlined,
                            'kasbon' => Icons.credit_score,
                            'qris' => Icons.qr_code_2,
                            _ => Icons.call_merge,
                          }),
                          title: Text(t.invoiceNo, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${fmtDateTime(DateTime.parse(t.createdAt))} - ${t.cashier}'),
                          trailing: Text(rp(t.total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        ),
                      );
                    },
                  ),
      ),
    ]);
    return widget.embedded
        ? body
        : Scaffold(
            appBar: AppBar(title: const Text('Transaksi')),
            body: body,
          );
  }
}
