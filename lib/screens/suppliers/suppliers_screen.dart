import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/branch_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/supplier_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 2 - Supplier: data supplier, perbandingan harga antar supplier,
/// riwayat kulakan, utang & jatuh tempo, Purchase Order dan konsinyasi.
class SuppliersScreen extends StatelessWidget {
  const SuppliersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Supplier & PO'),
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Supplier'),
            Tab(text: 'Bandingkan Harga'),
            Tab(text: 'Purchase Order'),
            Tab(text: 'Konsinyasi'),
          ]),
        ),
        body: const TabBarView(
          children: [
            _SuppliersTab(),
            _CompareTab(),
            _PoTab(),
            _ConsignmentTab(),
          ],
        ),
      ),
    );
  }
}

class _SuppliersTab extends StatelessWidget {
  const _SuppliersTab();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final SupplierProvider prov = context.watch<SupplierProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Utang Supplier Aktif',
                value: Fmt.rp(prov.supplierDebts()
                    .fold<double>(0, (double s, PurchaseOrder o) => s + o.remaining)),
                icon: Icons.local_shipping_outlined,
                color: c.danger,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...prov.suppliers.map((Supplier s) => Card(
              child: ListTile(
                leading: Icon(Icons.local_shipping_outlined, color: c.primary),
                title: Text(s.name,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    '${s.contact} - ${s.phone}\n${s.address}'),
                isThreeLine: true,
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    Text(Fmt.rp(prov.unpaidDueTotal(s.id)),
                        style: TextStyle(fontSize: 11,
                            color: c.accentDeep, fontWeight: FontWeight.w700)),
                    Text('konsinyasi', style: TextStyle(fontSize: 9.5,
                        color: c.subtext)),
                  ],
                ),
                onTap: () => _detail(context, s, prov, auth),
              ),
            )),
        if (prov.suppliers.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
                icon: Icons.local_shipping_outlined,
                title: 'Belum ada supplier',
                subtitle:
                    'Tambahkan supplier untuk menyimpan kontak, daftar produk yang dipasok, dan mencatat kulakan.'),
          ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => _addSupplier(context),
          icon: const Icon(Icons.add_business),
          label: const Text('Tambah Supplier'),
        ),
        if (!auth.isOwner) ...[
          const SizedBox(height: 10),
          Text('Mode Kasir: data harga supplier tersembunyi.',
              style: TextStyle(fontSize: 11, color: c.subtext)),
        ],
      ],
    );
  }

  void _detail(BuildContext context, Supplier s, SupplierProvider prov,
      AuthProvider auth) {
    final KP c = KP.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(s.name, style: TextStyle(fontWeight: FontWeight.w900,
                fontSize: 16, color: c.text)),
            Text('Kontak: ${s.contact} - ${s.phone}\n${s.address}',
                style: TextStyle(fontSize: 12, color: c.subtext)),
            const SizedBox(height: 12),
            const Text('Harga produk yang dipasok:',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ...prov.prices
                .where((SupplierPrice p) => p.supplierId == s.id)
                .map((SupplierPrice p) => ListTile(
                      dense: true,
                      title: Text(p.productName,
                          style: const TextStyle(fontSize: 13)),
                      trailing: Text(Fmt.rp(p.price),
                          style: TextStyle(fontWeight: FontWeight.w800,
                              color: c.accentDeep)),
                    )),
            if (auth.isOwner) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.edit, size: 18),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final bool ok = await confirmDialog(
                          context, 'Hapus Supplier',
                          'Hapus ${s.name}?');
                      if (ok) {
                        await prov.deleteSupplier(s);
                        if (ctx.mounted) Navigator.pop(ctx);
                      }
                    },
                    icon: Icon(Icons.delete_outline, size: 18, color: c.danger),
                    label: Text('Hapus', style: TextStyle(color: c.danger)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _addSupplier(BuildContext context) async {
    final SupplierProvider prov = context.read<SupplierProvider>();
    final TextEditingController name = TextEditingController();
    final TextEditingController contact = TextEditingController();
    final TextEditingController phone = TextEditingController();
    final TextEditingController addr = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 16, right: 16, top: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Supplier Baru',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                    color: Theme.of(ctx).colorScheme.primary)),
            const SizedBox(height: 10),
            TextField(controller: name,
                decoration: const InputDecoration(labelText: 'Nama Supplier *')),
            TextField(controller: contact,
                decoration: const InputDecoration(labelText: 'Nama Kontak')),
            TextField(controller: phone,
                decoration: const InputDecoration(labelText: 'Telepon')),
            TextField(controller: addr,
                decoration: const InputDecoration(labelText: 'Alamat')),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                await prov.addSupplier(
                    name.text, contact.text, phone.text, addr.text, '');
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// Perbandingan harga barang yang sama dari berbagai supplier + rekomendasi termurah.
class _CompareTab extends StatelessWidget {
  const _CompareTab();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final SupplierProvider prov = context.watch<SupplierProvider>();
    final ProductProvider products = context.watch<ProductProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();
    final List<String> productIds = prov.prices
        .map((SupplierPrice p) => p.productId)
        .toSet()
        .toList();

    if (!auth.isOwner) {
      return const EmptyState(
          icon: Icons.lock_outline,
          title: 'Khusus Mode Pemilik',
          subtitle:
              'Perbandingan harga supplier hanya tersedia untuk pemilik toko.');
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: c.cardYellow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.border)),
          child: Text(
            'Bandingkan harga barang yang sama dari berbagai supplier. Supplier termurah otomatis diberi rekomendasi beserta selisih harganya.',
            style: TextStyle(fontSize: 11.5, color: c.text, height: 1.4),
          ),
        ),
        const SizedBox(height: 10),
        ...productIds.map((String pid) {
          final List<SupplierPrice> list = prov.comparison(pid);
          if (list.isEmpty) return const SizedBox.shrink();
          final SupplierPrice cheapest = list.first;
          final double max = list.last.price;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(list.first.productName,
                      style: TextStyle(fontWeight: FontWeight.w800,
                          fontSize: 13.5, color: c.text)),
                  const SizedBox(height: 8),
                  ...list.map((SupplierPrice p) {
                    final bool best = identical(p, cheapest);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Icon(best ? Icons.verified : Icons.circle_outlined,
                              size: 15,
                              color: best ? c.success : c.subtext),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(p.supplierName,
                                style: TextStyle(fontSize: 12.5,
                                    color: c.text,
                                    fontWeight:
                                        best ? FontWeight.w800 : FontWeight.w400)),
                          ),
                          Text(Fmt.rp(p.price),
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: best ? c.success : c.text)),
                          if (!best)
                            SizedBox(
                              width: 84,
                              child: Text(
                                  '+${Fmt.rp(p.price - cheapest.price)}',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                      fontSize: 10.5, color: c.danger)),
                            ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 6),
                  Text(
                    'Rekomendasi: ${cheapest.supplierName} (${Fmt.rp(cheapest.price)} - hemat ${Fmt.rp(max - cheapest.price)}/unit dibanding termahal)',
                    style: TextStyle(fontSize: 11, color: c.success,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          );
        }),
        if (productIds.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
                icon: Icons.compare_arrows,
                title: 'Belum ada data harga supplier',
                subtitle:
                    'Simpan harga beli dari tiap supplier untuk mulai membandingkan.'),
          ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => _addPrice(context, prov, products),
          icon: const Icon(Icons.price_check),
          label: const Text('Catat Harga Supplier'),
        ),
      ],
    );
  }

  Future<void> _addPrice(BuildContext context, SupplierProvider prov,
      ProductProvider products) async {
    Supplier? sup;
    Product? prod;
    final TextEditingController price = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(bctx).viewInsets.bottom,
              left: 16, right: 16, top: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Catat Harga Supplier',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                      color: Theme.of(bctx).colorScheme.primary)),
              const SizedBox(height: 10),
              DropdownButtonFormField<Supplier>(
                value: sup,
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'Supplier'),
                items: prov.suppliers
                    .map((Supplier s) => DropdownMenuItem<Supplier>(
                        value: s, child: Text(s.name)))
                    .toList(),
                onChanged: (Supplier? v) => setM(() => sup = v),
              ),
              DropdownButtonFormField<Product>(
                value: prod,
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'Produk'),
                items: products.products
                    .map((Product p) => DropdownMenuItem<Product>(
                        value: p, child: Text(p.name)))
                    .toList(),
                onChanged: (Product? v) => setM(() => prod = v),
              ),
              TextField(controller: price,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Harga beli (Rp)')),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  final double p =
                      double.tryParse(price.text.replaceAll('.', '')) ?? 0;
                  if (sup == null || prod == null || p <= 0) return;
                  prov.savePrice(sup!.id, sup!.name, prod!, p);
                  Navigator.pop(bctx);
                },
                child: const Text('Simpan Harga'),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// Purchase Orders: draft -> dipesan -> diterima sebagian -> selesai.
class _PoTab extends StatefulWidget {
  const _PoTab();

  @override
  State<_PoTab> createState() => _PoTabState();
}

class _PoTabState extends State<_PoTab> {
  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final SupplierProvider prov = context.watch<SupplierProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: auth.isOwner
          ? FloatingActionButton.extended(
              onPressed: () => _createPo(context),
              icon: const Icon(Icons.post_add),
              label: const Text('PO Baru'))
          : null,
      body: prov.orders.isEmpty
          ? const EmptyState(
              icon: Icons.post_add,
              title: 'Belum ada Purchase Order',
              subtitle:
                  'Buat pesanan pembelian ke supplier, lacak status (draft, dipesan, diterima sebagian, selesai), lalu terima barang untuk menambah stok.')
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: prov.orders.length,
              itemBuilder: (BuildContext ctx, int i) {
                final PurchaseOrder po = prov.orders[i];
                final Color col = switch (po.status) {
                  AppConstants.poDraft => c.subtext,
                  AppConstants.poOrdered => c.info,
                  AppConstants.poPartial => c.accentDeep,
                  _ => c.success,
                };
                return Card(
                  child: ListTile(
                    leading: Icon(Icons.description_outlined, color: col),
                    title: Text('${po.poNumber} - ${po.supplierName}',
                        style: const TextStyle(fontWeight: FontWeight.w700,
                            fontSize: 13.5)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            'Total ${Fmt.rp(po.total)} - dibayar ${Fmt.rp(po.paidAmount)}'),
                        if (po.isDebt && po.dueDate.isNotEmpty)
                          Text(
                              'Utang ${Fmt.rp(po.remaining)} - tempo ${Fmt.date(Fmt.parseDate(po.dueDate))} (${Fmt.daysLeft(Fmt.parseDate(po.dueDate))})',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: DateTime.parse(po.dueDate)
                                          .isBefore(DateTime.now())
                                      ? c.danger
                                      : c.subtext)),
                      ],
                    ),
                    trailing: StatusChip(label: po.status.toUpperCase(), color: col),
                    onTap: () => _poDetail(context, po),
                  ),
                );
              },
            ),
    );
  }

  void _poDetail(BuildContext context, PurchaseOrder po) {
    final KP c = KP.of(context);
    final SupplierProvider prov = context.read<SupplierProvider>();
    final ProductProvider products = context.read<ProductProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final BranchProvider branch = context.read<BranchProvider>();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => FutureBuilder<List<PurchaseOrderItem>>(
        future: prov.itemsOf(po.id),
        builder: (BuildContext fctx, AsyncSnapshot<List<PurchaseOrderItem>> snap) {
          final List<PurchaseOrderItem> items = snap.data ?? const <PurchaseOrderItem>[];
          return Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(fctx).viewInsets.bottom,
                left: 16, right: 16, top: 16),
            child: SizedBox(
              height: MediaQuery.of(fctx).size.height * 0.7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(po.poNumber, style: TextStyle(fontWeight: FontWeight.w900,
                      fontSize: 16, color: c.text)),
                  Text('${po.supplierName} - ${po.status.toUpperCase()}',
                      style: TextStyle(fontSize: 12, color: c.subtext)),
                  const Divider(),
                  Expanded(
                    child: ListView(
                      children: items.map((PurchaseOrderItem it) => ListTile(
                            dense: true,
                            title: Text(it.productName,
                                style: const TextStyle(fontSize: 13)),
                            subtitle: Text(
                                'Pesanan ${Fmt.num2(it.qty)} - diterima ${Fmt.num2(it.receivedQty)} @ ${Fmt.rp(it.unitCost)}',
                                style: const TextStyle(fontSize: 11.5)),
                          )).toList(),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      if (auth.isOwner && po.status == AppConstants.poDraft)
                        FilledButton.icon(
                          onPressed: () async {
                            await prov.markOrdered(po,
                                userName: auth.currentUserName);
                            if (fctx.mounted) Navigator.pop(fctx);
                          },
                          icon: const Icon(Icons.send, size: 18),
                          label: const Text('Kirim PO ke Supplier'),
                        ),
                      if (auth.isOwner && po.status != AppConstants.poDraft && po.status != AppConstants.poDone)
                        OutlinedButton.icon(
                          onPressed: () async {
                            Navigator.pop(fctx);
                            _receiveDialog(context, po);
                          },
                          icon: const Icon(Icons.local_shipping, size: 18),
                          label: const Text('Terima Barang'),
                        ),
                      if (auth.isOwner && po.isDebt)
                        OutlinedButton.icon(
                          onPressed: () => _payPoDialog(context, po),
                          icon: const Icon(Icons.payments, size: 18),
                          label:
                              Text('Bayar Utang ${Fmt.rp(po.remaining)}'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _createPo(BuildContext context) async {
    final KP c = KP.of(context);
    final SupplierProvider prov = context.read<SupplierProvider>();
    final ProductProvider products = context.read<ProductProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final BranchProvider branch = context.read<BranchProvider>();
    if (prov.suppliers.isEmpty || products.products.isEmpty) {
      showSnack(context, 'Tambahkan supplier & produk terlebih dulu',
          error: true);
      return;
    }
    Supplier? sup = prov.suppliers.first;
    final List<({Product product, double qty, double unitCost})> lines =
        <({Product product, double qty, double unitCost})>[];
    DateTime? due = DateTime.now().add(const Duration(days: 14));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(bctx).viewInsets.bottom,
              left: 16, right: 16, top: 16),
          child: SizedBox(
            height: MediaQuery.of(bctx).size.height * 0.75,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Purchase Order Baru',
                    style: TextStyle(fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: Theme.of(bctx).colorScheme.primary)),
                const SizedBox(height: 10),
                DropdownButtonFormField<Supplier>(
                  value: sup,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Supplier'),
                  items: prov.suppliers
                      .map((Supplier s) => DropdownMenuItem<Supplier>(
                          value: s, child: Text(s.name)))
                      .toList(),
                  onChanged: (Supplier? v) => setM(() => sup = v),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    children: [
                      ...lines.asMap().entries.map((entry) => ListTile(
                            dense: true,
                            title: Text(entry.value.product.name),
                            subtitle: Text(
                                '${Fmt.num2(entry.value.qty)} x ${Fmt.rp(entry.value.unitCost)} = ${Fmt.rp(entry.value.qty * entry.value.unitCost)}'),
                            trailing: IconButton(
                              icon: Icon(Icons.remove_circle_outline,
                                  color: c.danger),
                              onPressed: () => setM(() =>
                                  lines.removeAt(entry.key)),
                            ),
                          )),
                      TextButton.icon(
                        onPressed: () => _pickPoItem(bctx, setM, lines, products, prov),
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah Item Produk'),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () async {
                    final DateTime? d = await showDatePicker(
                      context: bctx,
                      initialDate: due!,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 180)),
                    );
                    if (d != null) setM(() => due = d);
                  },
                  child: Text('Jatuh tempo pembayaran: ${Fmt.date(due!)}'),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () async {
                    if (lines.isEmpty) {
                      showSnack(bctx, 'Tambahkan minimal 1 item', error: true);
                      return;
                    }
                    final PurchaseOrder po = await prov.createPO(sup!, lines,
                        due, '',
                        userName: auth.currentUserName,
                        branchId: branch.activeId);
                    await prov.markOrdered(po,
                        userName: auth.currentUserName);
                    if (bctx.mounted) Navigator.pop(bctx);
                    if (context.mounted) {
                      showSnack(context, 'PO ${po.poNumber} dibuat & dikirim');
                    }
                  },
                  child: Text(lines.isEmpty
                      ? 'Simpan PO'
                      : 'Simpan PO (${Fmt.rp(lines.fold<double>(0, (double s, l) => s + l.qty * l.unitCost))})'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickPoItem(
      BuildContext bctx,
      void Function(void Function()) setM,
      List<({Product product, double qty, double unitCost})> lines,
      ProductProvider products,
      SupplierProvider prov) async {
    final KP c = KP.of(bctx);
    Product? prod = products.products.first;
    final TextEditingController qty = TextEditingController(text: '12');
    final SupplierPrice? known = prov.prices
        .where((SupplierPrice p) => p.productId == prod!.id)
        .toList()
        .firstOrNull;
    final TextEditingController cost = TextEditingController(
        text: known != null ? known.price.round().toString() : '');

    await showDialog<void>(
      context: bctx,
      builder: (BuildContext dctx) => StatefulBuilder(
        builder: (BuildContext dctx2, void Function(void Function()) setD) =>
            AlertDialog(
          title: const Text('Item PO'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<Product>(
                value: prod,
                isExpanded: true,
                items: products.products
                    .map((Product p) => DropdownMenuItem<Product>(
                        value: p, child: Text(p.name)))
                    .toList(),
                onChanged: (Product? v) {
                  setD(() {
                    prod = v;
                    final SupplierPrice? k = prov.prices
                        .where((SupplierPrice p) => p.productId == v!.id)
                        .toList()
                        .firstOrNull;
                    cost.text = k != null ? k.price.round().toString() : '';
                  });
                },
              ),
              TextField(controller: qty,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Jumlah kulakan')),
              TextField(controller: cost,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Harga satuan (Rp) - dari supplier')),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dctx),
                child: const Text('Batal')),
            ElevatedButton(
              onPressed: () {
                final double q = double.tryParse(qty.text) ?? 0;
                final double p =
                    double.tryParse(cost.text.replaceAll('.', '')) ?? 0;
                if (prod != null && q > 0 && p > 0) {
                  setM(() => lines.add(
                      (product: prod!, qty: q, unitCost: p)));
                }
                Navigator.pop(dctx);
              },
              child: const Text('Tambah'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _receiveDialog(BuildContext context, PurchaseOrder po) async {
    final SupplierProvider prov = context.read<SupplierProvider>();
    final ProductProvider products = context.read<ProductProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final BranchProvider branch = context.read<BranchProvider>();
    final List<PurchaseOrderItem> items = await prov.itemsOf(po.id);
    final Map<String, TextEditingController> ctrls = <String, TextEditingController>{
      for (final PurchaseOrderItem it in items)
        it.id: TextEditingController(
            text: (it.qty - it.receivedQty).round().toString()),
    };
    bool updateCapital = true;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(bctx).viewInsets.bottom,
              left: 16, right: 16, top: 16),
          child: SizedBox(
            height: MediaQuery.of(bctx).size.height * 0.7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Terima Barang - ${po.poNumber}',
                    style: TextStyle(fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: Theme.of(bctx).colorScheme.primary)),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    children: items.map((PurchaseOrderItem it) {
                      final double remaining = it.qty - it.receivedQty;
                      return ListTile(
                        dense: true,
                        title: Text(it.productName),
                        subtitle: Text('Sisa belum diterima: ${Fmt.num2(remaining)}'),
                        trailing: SizedBox(
                          width: 90,
                          child: TextField(
                            controller: ctrls[it.id],
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'Terima',
                                isDense: true),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                SwitchListTile(
                  title: const Text('Perbarui harga modal produk'),
                  value: updateCapital,
                  onChanged: (bool v) => setM(() => updateCapital = v),
                ),
                FilledButton(
                  onPressed: () async {
                    final Map<String, double> received = <String, double>{
                      for (final MapEntry<String, TextEditingController> e
                          in ctrls.entries)
                        e.key: double.tryParse(e.value.text) ?? 0,
                    };
                    await prov.receivePO(po, received, updateCapital,
                        auth: auth, branch: branch, products: products);
                    if (bctx.mounted) {
                      Navigator.pop(bctx);
                      showSnack(context,
                          'Barang diterima, stok bertambah & status PO diperbarui');
                    }
                  },
                  child: const Text('Konfirmasi Penerimaan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _payPoDialog(BuildContext context, PurchaseOrder po) async {
    final SupplierProvider prov = context.read<SupplierProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final BranchProvider branch = context.read<BranchProvider>();
    final TextEditingController amount = TextEditingController(
        text: po.remaining.round().toString());
    String method = 'Tunai';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(bctx).viewInsets.bottom,
              left: 16, right: 16, top: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Bayar Utang PO ${po.poNumber}',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                      color: Theme.of(bctx).colorScheme.primary)),
              Text('Sisa: ${Fmt.rp(po.remaining)}',
                  style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 8),
              TextField(controller: amount,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Nominal (Rp)')),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(value: 'Tunai', label: Text('Tunai')),
                  ButtonSegment<String>(value: 'QRIS', label: Text('QRIS')),
                ],
                selected: <String>{method},
                onSelectionChanged: (Set<String> s) =>
                    setM(() => method = s.first),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: () async {
                  final double a =
                      double.tryParse(amount.text.replaceAll('.', '')) ?? 0;
                  final String res = await prov.payPO(po, a, method,
                      auth: auth, branch: branch);
                  if (bctx.mounted) {
                    Navigator.pop(bctx);
                    if (context.mounted) {
                      showSnack(context,
                          res == 'ok' ? 'Pembayaran PO tersimpan' : res,
                          error: res != 'ok');
                    }
                  }
                },
                child: const Text('Bayar'),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }
}

/// Konsinyasi: kepemilikan stok titipan + kewajiban setor ke supplier.
class _ConsignmentTab extends StatelessWidget {
  const _ConsignmentTab();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final SupplierProvider prov = context.watch<SupplierProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();
    final List<String> supplierIds = prov.consignments
        .where((ConsignmentDue cd) => cd.status == 'unpaid')
        .map((ConsignmentDue cd) => cd.supplierId)
        .toSet()
        .toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: c.cardYellow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.border)),
          child: Text(
            'Stok titipan (konsinyasi) dipisahkan dari stok milik toko. Setiap penjualan barang titipan otomatis mencatat kewajiban setor ke supplier.',
            style: TextStyle(fontSize: 11.5, color: c.text, height: 1.4),
          ),
        ),
        const SizedBox(height: 12),
        ...supplierIds.map((String sid) {
          final List<ConsignmentDue> dues = prov.duesFor(sid);
          final double total = dues.fold<double>(0, (double s, ConsignmentDue d) => s + d.amount);
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dues.first.supplierName,
                      style: TextStyle(fontWeight: FontWeight.w800,
                          fontSize: 13.5, color: c.text)),
                  ...dues.map((ConsignmentDue d) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(
                                child: Text(
                                    '${d.productName} x ${Fmt.num2(d.qty)}',
                                    style: TextStyle(
                                        fontSize: 12, color: c.text))),
                            Text(Fmt.rp(d.amount),
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: c.accentDeep)),
                          ],
                        ),
                      )),
                  const Divider(),
                  Row(
                    children: [
                      Text('Total kewajiban setor: ${Fmt.rp(total)}',
                          style: TextStyle(fontWeight: FontWeight.w800,
                              fontSize: 13, color: c.text)),
                      const Spacer(),
                      if (auth.isOwner)
                        FilledButton(
                          onPressed: () async {
                            final String res = await prov.settleConsignment(
                                sid, dues.first.supplierName,
                                auth: auth,
                                branch: context.read<BranchProvider>());
                            if (context.mounted) {
                              showSnack(context, res);
                            }
                          },
                          child: const Text('Setor ke Supplier'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        if (supplierIds.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
                icon: Icons.inventory,
                title: 'Tidak ada kewajiban konsinyasi',
                subtitle:
                    'Tandai produk sebagai stok titipan saat menambah produk. Penjualan barang titipan akan muncul di sini.'),
          ),
      ],
    );
  }
}
