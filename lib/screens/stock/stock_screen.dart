import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/models/models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/product_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 1 - Stok: low stock overview + Stock Opname + Expired Tracker.
class StockScreen extends StatelessWidget {
  const StockScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Stok & Inventaris'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Ringkasan'),
            Tab(text: 'Stock Opname'),
            Tab(text: 'Expired'),
          ]),
        ),
        body: const TabBarView(
          children: [_SummaryTab(), _OpnameTab(), _ExpiryTab()],
        ),
      ),
    );
  }
}

class _SummaryTab extends StatelessWidget {
  const _SummaryTab();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final ProductProvider products = context.watch<ProductProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();
    final List<Product> low = products.lowStockProducts;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Total Produk',
                value: '${products.products.length}',
                icon: Icons.inventory_2_outlined,
                color: c.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: 'Stok Kritis/Habis',
                value: '${low.length}',
                icon: Icons.warning_amber_outlined,
                color: c.danger,
              ),
            ),
          ],
        ),
        if (auth.isOwner) ...[
          const SizedBox(height: 10),
          StatCard(
            label: 'Nilai Persediaan (modal)',
            value: Fmt.rp(products.stockValue),
            icon: Icons.savings,
            color: c.success,
            sub: 'Hanya terlihat di Mode Pemilik',
          ),
        ],
        const SizedBox(height: 12),
        const SectionHeader(title: 'Perlu Restock'),
        ...low.map((Product p) => Card(
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: (p.isOut ? c.danger : c.accent)
                        .withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.inventory_2_outlined,
                      size: 20,
                      color: p.isOut ? c.danger : c.accentDeep),
                ),
                title: Text(p.name),
                subtitle: Text(
                    'Kategori ${p.category} - min ${Fmt.num2(p.minStock)}${p.supplierName.isNotEmpty ? ' | Supplier: ${p.supplierName}' : ''}'),
                trailing: Text(
                  p.isOut
                      ? 'HABIS'
                      : (p.isCritical ? 'SISA 1!' : '${Fmt.num2(p.stock)} ${p.unit}'),
                  style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: p.isOut || p.isCritical ? c.danger : c.text),
                ),
              ),
            )),
        if (low.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: EmptyState(
                icon: Icons.check_circle,
                title: 'Semua stok aman',
                subtitle: 'Tidak ada produk di bawah batas stok menipis.'),
          ),
      ],
    );
  }
}

class _OpnameTab extends StatefulWidget {
  const _OpnameTab();

  @override
  State<_OpnameTab> createState() => _OpnameTabState();
}

class _OpnameTabState extends State<_OpnameTab> {
  Product? _selected;
  final TextEditingController _physical = TextEditingController();
  final TextEditingController _reason = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final ProductProvider products = context.watch<ProductProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();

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
            'Stock Opname: cocokkan stok fisik dengan stok sistem. Selisih dihitung otomatis, alasan penyesuaian dicatat di audit log.',
            style: TextStyle(fontSize: 11.5, color: c.text, height: 1.4),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<Product>(
          value: _selected,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Pilih Produk'),
          items: products.products
              .map((Product p) => DropdownMenuItem<Product>(
                  value: p, child: Text('${p.name} (sistem: ${Fmt.num2(p.stock)})')))
              .toList(),
          onChanged: (Product? v) {
            setState(() {
              _selected = v;
              _physical.text = v == null ? '' : Fmt.num2(v.stock);
            });
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _physical,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Stok Fisik (hasil hitung)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reason,
          decoration: const InputDecoration(
              labelText: 'Alasan penyesuaian (rusak, hilang, salah hitung...)'),
        ),
        if (_selected != null) ...[
          const SizedBox(height: 10),
          Text(
            'Selisih: ${Fmt.num2((double.tryParse(_physical.text) ?? _selected!.stock) - _selected!.stock)}',
            style: TextStyle(fontWeight: FontWeight.w800, color: c.text),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _selected == null
              ? null
              : () async {
                  final double newVal =
                      double.tryParse(_physical.text) ?? _selected!.stock;
                  if (_reason.text.trim().isEmpty) {
                    showSnack(context, 'Isi alasan penyesuaian', error: true);
                    return;
                  }
                  await products.adjustStock(_selected!, newVal,
                      _reason.text.trim(),
                      userName: auth.currentUserName,
                      role: auth.currentRole);
                  _physical.clear();
                  _reason.clear();
                  if (mounted) {
                    setState(() => _selected = null);
                    showSnack(context, 'Stok diperbarui & tercatat di audit log');
                  }
                },
          icon: const Icon(Icons.fact_check),
          label: const Text('Simpan Stock Opname'),
        ),
      ],
    );
  }
}

class _ExpiryTab extends StatefulWidget {
  const _ExpiryTab();

  @override
  State<_ExpiryTab> createState() => _ExpiryTabState();
}

class _ExpiryTabState extends State<_ExpiryTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().loadBatches(null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final ProductProvider products = context.watch<ProductProvider>();
    final List<Product> withExpiry = products.products
        .where((Product p) => p.expiryDate.isNotEmpty)
        .toList()
      ..sort((Product a, Product b) => a.expiryDate.compareTo(b.expiryDate));

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const SectionHeader(title: 'Expired Date Tracker (per produk/batch)'),
        ...withExpiry.map((Product p) {
          final DateTime d = Fmt.parseDate(p.expiryDate);
          final int days = d.difference(DateTime.now()).inDays;
          final Color col =
              days < 0 ? c.danger : (days <= 7 ? c.accentDeep : c.success);
          return Card(
            child: ListTile(
              leading: Icon(Icons.event_busy, color: col),
              title: Text(p.name),
              subtitle: Text(
                  'Kedaluwarsa ${Fmt.date(d)} (${Fmt.daysLeft(d)})'),
              trailing: StatusChip(
                label: days < 0
                    ? 'EXPIRED'
                    : (days <= 7 ? 'SEGERA' : 'AMAN'),
                color: col,
              ),
            ),
          );
        }),
        const SectionHeader(title: 'Batch Produk'),
        ...products.batches.map((ProductBatch b) {
          final DateTime d = Fmt.parseDate(b.expiryDate);
          final int days = d.difference(DateTime.now()).inDays;
          return Card(
            child: ListTile(
              leading: Icon(Icons.layers, color: c.primary),
              title: Text('${b.productName} (${b.batchCode})'),
              subtitle: Text(
                  'Qty ${Fmt.num2(b.qty)} - kedaluwarsa ${Fmt.date(d)} (${Fmt.daysLeft(d)})'),
              trailing: IconButton(
                icon: Icon(Icons.delete_outline, color: c.danger, size: 20),
                onPressed: () => products.deleteBatch(b),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _addBatch(context),
          icon: const Icon(Icons.add),
          label: const Text('Tambah Batch Kedaluwarsa'),
        ),
      ],
    );
  }

  Future<void> _addBatch(BuildContext context) async {
    final KP c = KP.of(context);
    final ProductProvider products = context.read<ProductProvider>();
    if (products.products.isEmpty) return;
    Product? selected;
    DateTime expiry = DateTime.now().add(const Duration(days: 30));
    final TextEditingController qty =
        TextEditingController(text: '1');
    final TextEditingController code =
        TextEditingController(text: 'BATCH-${DateTime.now().millisecondsSinceEpoch % 10000}');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(bctx).viewInsets.bottom,
              left: 16, right: 16, top: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Tambah Batch',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                      color: c.text)),
              const SizedBox(height: 10),
              DropdownButtonFormField<Product>(
                value: selected,
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'Produk'),
                items: products.products
                    .map((Product p) => DropdownMenuItem<Product>(
                        value: p, child: Text(p.name)))
                    .toList(),
                onChanged: (Product? v) => setM(() => selected = v),
              ),
              const SizedBox(height: 8),
              TextField(
                  controller: code,
                  decoration:
                      const InputDecoration(labelText: 'Kode Batch')),
              const SizedBox(height: 8),
              TextField(
                  controller: qty,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Qty')),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  final DateTime? d = await showDatePicker(
                    context: bctx,
                    initialDate: expiry,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setM(() => expiry = d);
                },
                child: Text('Kedaluwarsa: ${Fmt.date(expiry)}'),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: selected == null
                    ? null
                    : () async {
                        await products.addBatch(ProductBatch(
                          id: DateTime.now().microsecondsSinceEpoch.toString(),
                          productId: selected!.id,
                          productName: selected!.name,
                          batchCode: code.text.trim(),
                          expiryDate: expiry.toIso8601String(),
                          qty: double.tryParse(qty.text) ?? 1,
                          createdAt: DateTime.now().toIso8601String(),
                        ));
                        if (bctx.mounted) Navigator.pop(bctx);
                      },
                child: const Text('Simpan Batch'),
              ),
              const SizedBox(height: 14),
            ],
          ),
        ),
      ),
    );
  }
}
