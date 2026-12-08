import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/models/models.dart';
import '../../core/services/openfoodfacts_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/supplier_provider.dart';
import '../../widgets/common_widgets.dart';
import 'price_history_screen.dart';

/// Product list + search + add/edit form with mobile_scanner barcode capture,
/// internal SQLite check first, then automatic Open Food Facts fallback
/// (cached into the local database), auto barcode generator, expiry,
/// consignment and price history.
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final ProductProvider products = context.watch<ProductProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();
    final bool owner = auth.isOwner;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Produk'),
        actions: [
          if (owner)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Tambah Produk',
              onPressed: () => _openForm(context),
            ),
        ],
      ),
      floatingActionButton: owner
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Produk'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              controller: _search,
              onChanged: (String v) => products.setSearch(v),
              decoration: const InputDecoration(
                hintText: 'Cari nama / barcode / kategori / kata kunci',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: products.filtered.isEmpty
                ? const EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'Belum ada produk',
                    subtitle:
                        'Tambahkan produk pertama: scan barcode kemasan, data nama & foto otomatis ditarik dari database internal atau Open Food Facts.')
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 90),
                    itemCount: products.filtered.length,
                    itemBuilder: (BuildContext ctx, int i) {
                      final Product p = products.filtered[i];
                      return Card(
                        child: ListTile(
                          leading: ProductImage(imageUrl: p.imageUrl),
                          title: Text(p.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${p.category} - ${p.unit}'),
                              Text('Barcode: ${p.barcode.isEmpty ? '-' : p.barcode}'),
                              if (owner)
                                Text(
                                    'Modal ${Fmt.rp(p.capitalPrice)} | Jual ${Fmt.rp(p.sellPrice)} | Margin ${Fmt.rp(p.margin)}',
                                    style: TextStyle(
                                        fontSize: 11, color: c.subtext)),
                              if (p.expiryDate.isNotEmpty)
                                Text(
                                    'Kedaluwarsa: ${Fmt.date(Fmt.parseDate(p.expiryDate))}',
                                    style: TextStyle(
                                        fontSize: 11, color: c.accentDeep)),
                            ],
                          ),
                          trailing: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(Fmt.rp(p.sellPrice),
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: c.accentDeep)),
                              Text(
                                p.isOut
                                    ? 'HABIS'
                                    : (p.isCritical
                                        ? 'SISA 1!'
                                        : 'Stok ${Fmt.num2(p.stock)}'),
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        p.isOut || p.isCritical ? c.danger : c.subtext),
                              ),
                              if (p.isConsignment == 1)
                                const Text('Titipan',
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontStyle: FontStyle.italic)),
                            ],
                          ),
                          isThreeLine: true,
                          onTap: () => _showDetail(context, p, owner),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _openForm(BuildContext context, [Product? existing]) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (BuildContext cc) => ProductFormScreen(existing: existing)));
  }

  void _showDetail(BuildContext context, Product p, bool owner) {
    final KP c = KP.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(p.name,
                style: TextStyle(fontWeight: FontWeight.w900,
                    fontSize: 16, color: c.text)),
            const SizedBox(height: 4),
            Text(
                'Kategori: ${p.category} | Unit: ${p.unit} | Barcode: ${p.barcode.isEmpty ? '-' : p.barcode}',
                style: TextStyle(fontSize: 12, color: c.subtext)),
            const SizedBox(height: 10),
            if (owner) ...[
              Text('Harga modal: ${Fmt.rp(p.capitalPrice)}',
                  style: const TextStyle(fontSize: 13)),
              Text('Harga jual: ${Fmt.rp(p.sellPrice)}',
                  style: const TextStyle(fontSize: 13)),
              Text('Margin/unit: ${Fmt.rp(p.margin)}',
                  style: const TextStyle(fontSize: 13)),
            ],
            Text('Stok: ${Fmt.num2(p.stock)} (min ${Fmt.num2(p.minStock)})',
                style: const TextStyle(fontSize: 13)),
            if (p.supplierName.isNotEmpty)
              Text('Supplier: ${p.supplierName}${p.isConsignment == 1 ? ' (stok titipan)' : ''}',
                  style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (owner)
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openForm(context, p);
                    },
                    icon: const Icon(Icons.edit, size: 18),
                    label: const Text('Edit'),
                  ),
                if (owner)
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (BuildContext cc) =>
                              PriceHistoryScreen(product: p)));
                    },
                    icon: const Icon(Icons.history, size: 18),
                    label: const Text('Riwayat Harga'),
                  ),
                if (owner)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ProductProvider products =
                          context.read<ProductProvider>();
                      Navigator.pop(ctx);
                      final bool ok = await confirmDialog(
                          context, 'Hapus Produk',
                          'Hapus ${p.name} dari database?');
                      if (ok) {
                        final AuthProvider auth = context.read<AuthProvider>();
                        await products.deleteProduct(p,
                            userName: auth.currentUserName,
                            role: auth.currentRole);
                      }
                    },
                    icon: Icon(Icons.delete_outline,
                        size: 18, color: c.danger),
                    label: Text('Hapus', style: TextStyle(color: c.danger)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Add/Edit product with barcode scan + OFF fallback + auto generator.
class ProductFormScreen extends StatefulWidget {
  final Product? existing;
  const ProductFormScreen({super.key, this.existing});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final TextEditingController _barcode = TextEditingController();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _capital = TextEditingController();
  final TextEditingController _sell = TextEditingController();
  final TextEditingController _stock = TextEditingController();
  final TextEditingController _minStock = TextEditingController();
  final TextEditingController _unit = TextEditingController();
  final TextEditingController _imageUrl = TextEditingController();
  String _category = AppConstants.categories.first;
  String _expiry = '';
  int _consignment = 0;
  String? _supplierId;
  String? _supplierName;
  bool _checking = false;
  String? _info;

  @override
  void initState() {
    super.initState();
    final Product? e = widget.existing;
    if (e != null) {
      _barcode.text = e.barcode;
      _name.text = e.name;
      _capital.text = e.capitalPrice.round().toString();
      _sell.text = e.sellPrice.round().toString();
      _stock.text = e.stock.toString();
      _minStock.text = e.minStock.round().toString();
      _unit.text = e.unit;
      _imageUrl.text = e.imageUrl;
      _category = e.category;
      _expiry = e.expiryDate;
      _consignment = e.isConsignment;
      _supplierId = e.supplierId.isEmpty ? null : e.supplierId;
      _supplierName = e.supplierName.isEmpty ? null : e.supplierName;
    }
  }

  bool get _hasCamera {
    try {
      return Platform.isAndroid || Platform.isIOS;
    } catch (_) {
      return false;
    }
  }

  /// a) Check internal SQLite first (products + shared master data),
  /// b) fallback to Open Food Facts public API and cache the result.
  Future<void> _lookup(String barcode) async {
    if (barcode.trim().length < 4) return;
    final ProductProvider products = context.read<ProductProvider>();
    final Product? existing = products.byBarcode(barcode.trim());
    if (existing != null && existing.id.isNotEmpty) {
      setState(() {
        _name.text = existing.name;
        _capital.text = existing.capitalPrice.round().toString();
        _sell.text = existing.sellPrice.round().toString();
        _stock.text = existing.stock.toString();
        _minStock.text = existing.minStock.round().toString();
        _unit.text = existing.unit;
        _imageUrl.text = existing.imageUrl;
        _category = existing.category;
        _info = 'Ditemukan di database internal: ${existing.name}. '
            'Cek foto, nama, harga modal/jual, stok & kategori sudah terisi otomatis.';
      });
      return;
    }
    setState(() {
      _checking = true;
      _info = null;
    });
    final Product? master = await products.lookupMaster(barcode.trim());
    if (!mounted) return;
    if (master != null && master.id.isEmpty) {
      setState(() {
        _name.text = master.name;
        _category = master.category;
        _info = 'Ditemukan di master data bersama: ${master.name}.';
        _checking = false;
      });
      return;
    }
    final OffProduct? off = await OpenFoodFactsService.lookup(barcode.trim());
    if (!mounted) return;
    setState(() => _checking = false);
    if (off != null) {
      setState(() {
        _name.text = off.name;
        _imageUrl.text = off.imageUrl;
        _info =
            'Diambil dari Open Food Facts dan otomatis tersimpan (cache) ke database internal KASIRIN. Lengkapi harga modal, harga jual, stok awal, batas stok menipis, satuan & kategori.';
      });
      // Cache into internal master data (spec: simpan otomatis ke SQLite).
      await ProductProvider.cacheMaster(barcode.trim(), off.name, off.category, off.imageUrl);
    } else {
      setState(() => _info =
          'Barcode belum ada di database internal maupun Open Food Facts. Isi manual atau tekan tombol generator barcode.');
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showSnack(context, 'Nama produk wajib diisi', error: true);
      return;
    }
    final ProductProvider products = context.read<ProductProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final SupplierProvider suppliers = context.read<SupplierProvider>();
    final Product p = Product(
      id: widget.existing?.id ?? '',
      barcode: _barcode.text.trim(),
      name: _name.text.trim(),
      category: _category,
      unit: _unit.text.trim().isEmpty ? 'pcs' : _unit.text.trim(),
      capitalPrice: double.tryParse(_capital.text.replaceAll('.', '')) ?? 0,
      sellPrice: double.tryParse(_sell.text.replaceAll('.', '')) ?? 0,
      stock: double.tryParse(_stock.text) ?? 0,
      minStock: double.tryParse(_minStock.text) ?? 5,
      imageUrl: _imageUrl.text.trim(),
      expiryDate: _expiry,
      isConsignment: _consignment,
      supplierId: _consignment == 1 ? (_supplierId ?? '') : '',
      supplierName: _consignment == 1 ? (_supplierName ?? '') : '',
      createdAt: widget.existing?.createdAt ?? DateTime.now().toIso8601String(),
      updatedAt: DateTime.now().toIso8601String(),
    );
    if (widget.existing == null) {
      final Product toAdd = Product(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        barcode: p.barcode,
        name: p.name,
        category: p.category,
        unit: p.unit,
        capitalPrice: p.capitalPrice,
        sellPrice: p.sellPrice,
        stock: p.stock,
        minStock: p.minStock,
        imageUrl: p.imageUrl,
        expiryDate: p.expiryDate,
        isConsignment: p.isConsignment,
        supplierId: p.supplierId,
        supplierName: p.supplierName,
        createdAt: p.createdAt,
        updatedAt: p.updatedAt,
      );
      await products.addProduct(toAdd,
          userName: auth.currentUserName, role: auth.currentRole);
    } else {
      await products.updateProduct(widget.existing!, {
        'barcode': p.barcode,
        'name': p.name,
        'category': p.category,
        'unit': p.unit,
        'capitalPrice': p.capitalPrice,
        'sellPrice': p.sellPrice,
        'stock': p.stock,
        'minStock': p.minStock,
        'imageUrl': p.imageUrl,
        'expiryDate': p.expiryDate,
        'isConsignment': p.isConsignment,
        'supplierId': p.supplierId,
        'supplierName': p.supplierName,
      }, userName: auth.currentUserName, role: auth.currentRole);
    }
    if (_consignment == 1 && _supplierId != null && p.sellPrice > 0) {
      // keep supplier price list in sync for comparison view
      await suppliers.savePrice(_supplierId!, _supplierName ?? '', p,
          p.capitalPrice);
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickExpiry() async {
    final DateTime initial =
        _expiry.isEmpty ? DateTime.now() : Fmt.parseDate(_expiry);
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      setState(() => _expiry = d.toIso8601String().substring(0, 10));
    }
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final SupplierProvider suppliers = context.watch<SupplierProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null
            ? 'Tambah Produk'
            : 'Edit Produk'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _barcode,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Barcode',
                        hintText: 'Scan kemasan / input manual'),
                    onChanged: (String v) => _lookup(v),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Scan barcode kemasan',
                  onPressed: () async {
                    if (_hasCamera) {
                      final String? code = await Navigator.of(context)
                          .push<String>(MaterialPageRoute<String>(
                              builder: (BuildContext cc) =>
                                  const _FormScanner()));
                      if (code != null && code.isNotEmpty) {
                        _barcode.text = code;
                        await _lookup(code);
                      }
                    } else {
                      await _lookup(_barcode.text);
                      if (mounted) {
                        showSnack(context,
                            'Perangkat tanpa kamera: gunakan input manual atau scanner USB.');
                      }
                    }
                  },
                  icon: const Icon(Icons.qr_code_scanner),
                ),
                IconButton.outlined(
                  tooltip: 'Generator barcode otomatis (produk tanpa barcode)',
                  onPressed: () {
                    final String code = Fmt.generateEan13(_name.text);
                    _barcode.text = code;
                    showSnack(context,
                        'Barcode internal dibuat: $code (cek checksum EAN-13 valid)');
                  },
                  icon: const Icon(Icons.auto_fix_high),
                ),
              ],
            ),
            if (_checking)
              const Padding(
                padding: EdgeInsets.all(10),
                child: Row(children: [
                  SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Text('Mengecek database internal & Open Food Facts...'),
                ]),
              ),
            if (_info != null)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: c.cardYellow,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border)),
                child: Text(_info!,
                    style: TextStyle(fontSize: 11.5, color: c.text)),
              ),
            const SizedBox(height: 12),
            TextField(
                controller: _name,
                decoration:
                    const InputDecoration(labelText: 'Nama Produk *')),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: AppConstants.categories
                  .map((String cat) => DropdownMenuItem<String>(
                      value: cat, child: Text(cat)))
                  .toList(),
              onChanged: (String? v) => setState(() => _category = v ?? 'Lainnya'),
            ),
            const SizedBox(height: 10),
            if (context.watch<AuthProvider>().isOwner) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _capital,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Harga Modal (Rp) *'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _sell,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Harga Jual (Rp) *'),
                    ),
                  ),
                ],
              ),
            ] else
              TextField(
                controller: _sell,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Harga Jual (Rp) *'),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _stock,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration:
                        const InputDecoration(labelText: 'Stok Awal'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _minStock,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Batas Stok Menipis'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _unit,
                    decoration: const InputDecoration(labelText: 'Satuan'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _imageUrl,
              decoration: const InputDecoration(
                  labelText: 'URL Foto Produk (opsional)'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickExpiry,
                    icon: const Icon(Icons.event, size: 18),
                    label: Text(_expiry.isEmpty
                        ? 'Tanggal Kedaluwarsa (opsional)'
                        : 'Kedaluwarsa: ${_expiry}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              title: const Text('Stok Konsinyasi (titipan supplier)'),
              subtitle: const Text(
                  'Pemilikian stok dipisahkan: terjual = kewajiban setor ke supplier'),
              value: _consignment == 1,
              onChanged: (bool v) => setState(() => _consignment = v ? 1 : 0),
            ),
            if (_consignment == 1)
              DropdownButtonFormField<String>(
                value: _supplierId,
                decoration:
                    const InputDecoration(labelText: 'Supplier Pemilik Stok'),
                items: suppliers.suppliers
                    .map((Supplier s) => DropdownMenuItem<String>(
                        value: s.id,
                        child: Text('${s.name}')))
                    .toList(),
                onChanged: (String? v) {
                  setState(() {
                    _supplierId = v;
                    _supplierName = suppliers.suppliers
                        .where((Supplier s) => s.id == v)
                        .map((Supplier s) => s.name)
                        .firstOrNull;
                  });
                },
              ),
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save),
                label: const Text('Simpan Produk'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormScanner extends StatelessWidget {
  const _FormScanner();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Barcode Kemasan')),
      body: MobileScannerSafe(
        onCode: (String code) => Navigator.pop(context, code),
      ),
    );
  }
}

/// Wraps mobile_scanner so desktop never instantiates the camera widget.
class MobileScannerSafe extends StatelessWidget {
  final ValueChanged<String> onCode;
  const MobileScannerSafe({super.key, required this.onCode});

  @override
  Widget build(BuildContext context) {
    return MobileScanner(
      onDetect: (BarcodeCapture capture) {
        for (final Barcode b in capture.barcodes) {
          final String? code = b.rawValue;
          if (code != null && code.isNotEmpty) {
            onCode(code);
            break;
          }
        }
      },
    );
  }
}
