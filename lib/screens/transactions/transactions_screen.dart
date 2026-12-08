import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/models/models.dart';
import '../../core/services/report_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/branch_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../widgets/common_widgets.dart';
import '../pos/receipt_screen.dart';

/// Tingkat 1 - Transaksi: history with filters, invoice search, receipt view,
/// reprint & owner-only void. Cashier cannot edit/delete history.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BranchProvider branch = context.read<BranchProvider>();
      context.read<TransactionProvider>().reload(branchId: branch.activeId);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final TransactionProvider tx = context.watch<TransactionProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Transaksi'),
        actions: [
          IconButton(
            tooltip: 'Laporan PDF',
            onPressed: () async {
              await ReportService.shareDailyReport(DateTime.now());
            },
            icon: const Icon(Icons.picture_as_pdf),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: TextField(
              controller: _search,
              onChanged: (String v) {
                tx.setSearch(v);
                tx.reload(
                    branchId: context.read<BranchProvider>().activeId);
              },
              decoration: const InputDecoration(
                  hintText: 'Cari nomor invoice / pelanggan / kasir',
                  prefixIcon: Icon(Icons.search)),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: <String>['Hari ini', '7 Hari', '30 Hari', 'Semua']
                  .map((String f) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f),
                          selected: tx.filter == f,
                          onSelected: (bool v) {
                            tx.setFilter(f);
                            tx.reload(
                                branchId:
                                    context.read<BranchProvider>().activeId);
                          },
                          selectedColor: c.accent,
                        ),
                      ))
                  .toList(),
            ),
          ),
          Expanded(
            child: tx.sales.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long,
                    title: 'Belum ada transaksi',
                    subtitle:
                        'Transaksi kasir akan tampil di sini lengkap dengan invoice, kasir, metode pembayaran dan status.')
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: tx.sales.length,
                    itemBuilder: (BuildContext ctx, int i) {
                      final Sale s = tx.sales[i];
                      return Card(
                        child: ListTile(
                          leading: Icon(
                            s.status == 'void'
                                ? Icons.cancel_outlined
                                : (s.status == 'debt'
                                    ? Icons.book_online
                                    : Icons.receipt_long),
                            color: s.status == 'void'
                                ? c.danger
                                : (s.status == 'debt'
                                    ? c.info
                                    : c.success),
                          ),
                          title: Text(
                            '${s.invoiceNo}  ${s.status == 'void' ? '(VOID)' : ''}',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: s.status == 'void'
                                    ? c.danger
                                    : c.text),
                          ),
                          subtitle: Text(
                              '${Fmt.dateTime(s.dt)}\n${s.cashierName} - ${s.paymentMethod}${s.customerName.isNotEmpty ? ' - ${s.customerName}' : ''}',
                              style: const TextStyle(fontSize: 11.5, height: 1.4)),
                          trailing: Text(Fmt.rp(s.total),
                              style: TextStyle(
                                  fontWeight: FontWeight.w900, color: c.text)),
                          onTap: () => _showDetail(context, s, auth.isOwner),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showDetail(BuildContext context, Sale s, bool owner) {
    final KP c = KP.of(context);
    final TransactionProvider tx = context.read<TransactionProvider>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            FutureBuilder<List<SaleItem>>(
          future: tx.itemsOf(s.id),
          builder: (BuildContext fctx,
              AsyncSnapshot<List<SaleItem>> snap) {
            final List<SaleItem> items = snap.data ?? <SaleItem>[];
            return Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.of(bctx).viewInsets.bottom,
                  left: 16, right: 16, top: 16),
              child: SizedBox(
                height: MediaQuery.of(bctx).size.height * 0.75,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(s.invoiceNo,
                            style: TextStyle(fontWeight: FontWeight.w900,
                                fontSize: 16, color: c.text)),
                        const Spacer(),
                        StatusChip(
                          label: s.status == 'void'
                              ? 'VOID'
                              : (s.status == 'debt' ? 'KASBON' : 'LUNAS'),
                          color: s.status == 'void'
                              ? c.danger
                              : (s.status == 'debt' ? c.info : c.success),
                        ),
                      ],
                    ),
                    Text('${Fmt.dateTime(s.dt)} oleh ${s.cashierName}',
                        style: TextStyle(fontSize: 11.5, color: c.subtext)),
                    const Divider(),
                    Expanded(
                      child: ListView(
                        children: [
                          ...items.map((SaleItem it) => ListTile(
                                dense: true,
                                title: Text(it.productName,
                                    style: const TextStyle(fontSize: 13)),
                                subtitle: Text(
                                    '${Fmt.num2(it.qty)} x ${Fmt.rp(it.unitPrice)}',
                                    style: const TextStyle(fontSize: 11.5)),
                                trailing: Text(Fmt.rp(it.subtotal),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5)),
                              )),
                          const Divider(),
                          _kv(c, 'Subtotal', Fmt.rp(s.subtotal)),
                          if (s.discount > 0)
                            _kv(c, 'Diskon', '-${Fmt.rp(s.discount)}'),
                          _kv(c, 'PPN', Fmt.rp(s.ppnAmount)),
                          if (s.adminFee > 0)
                            _kv(c, 'Biaya admin', Fmt.rp(s.adminFee)),
                          _kv(c, 'TOTAL', Fmt.rp(s.total), bold: true),
                          _kv(c, 'Bayar', Fmt.rp(s.paidAmount)),
                          _kv(c, 'Kembali', Fmt.rp(s.changeAmount)),
                          if (s.pointsEarned > 0)
                            _kv(c, 'Poin didapat', '+${s.pointsEarned}'),
                          _kv(c, 'Metode', s.paymentMethod),
                          if (owner && s.status != 'void')
                            _kv(c, 'Laba', Fmt.rp(s.profit)),
                        ],
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(bctx).pop();
                            Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (BuildContext cc) =>
                                    ReceiptScreen(sale: s)));
                          },
                          icon: const Icon(Icons.visibility, size: 18),
                          label: const Text('Lihat Struk'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final List<SaleItem> its = await tx.itemsOf(s.id);
                            await ReportService.shareReceiptPdf(s, its);
                          },
                          icon: const Icon(Icons.share, size: 18),
                          label: const Text('PDF / WA'),
                        ),
                        if (owner && s.status != 'void')
                          OutlinedButton.icon(
                            onPressed: () async {
                              final AuthProvider auth =
                                  context.read<AuthProvider>();
                              final BranchProvider branch =
                                  context.read<BranchProvider>();
                              final ProductProvider products =
                                  context.read<ProductProvider>();
                              final String res = await tx.voidSale(s,
                                  auth: auth,
                                  branch: branch,
                                  products: products);
                              if (bctx.mounted) {
                                Navigator.pop(bctx);
                                showSnack(context,
                                    res == 'ok'
                                        ? 'Transaksi dibatalkan, stok dikembalikan'
                                        : res,
                                    error: res != 'ok');
                              }
                            },
                            icon: Icon(Icons.cancel_outlined,
                                size: 18, color: c.danger),
                            label: Text('Batalkan (Void)',
                                style: TextStyle(color: c.danger)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _kv(KP c, String k, String v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(k, style: TextStyle(fontSize: 12.5, color: c.subtext)),
          const Spacer(),
          Text(v,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
                  color: c.text)),
        ],
      ),
    );
  }
}
