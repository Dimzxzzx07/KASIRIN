import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import '../../data/repo_ext.dart';

/// Add/edit product with:
/// - barcode scan (mobile_scanner) -> local SQLite first
/// - Open Food Facts fallback (name + image URL fetched & cached)
/// - internal barcode generator
/// - consignment flag, expiry tracking, min stock, supplier link
class ProductFormScreen extends StatefulWidget {
  final Product? product;
  const ProductFormScreen({super.key, this.product});
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _barcode = TextEditingController();
  final _name = TextEditingController();
  final _cost = TextEditingController();
  final _sell = TextEditingController();
  final _stock = TextEditingController();
  final _minStock = TextEditingController();
  final _imageUrl = TextEditingController();
  int _catId = 0;
  int? _supplierId;
  String _unit = 'pcs';
  bool _consignment = false;
  DateTime? _expiry;
  int _expiryAlertDays = 7;
  List<Map<String, dynamic>> _cats = [];
  List<Supplier> _suppliers = [];
  bool _saving = false;
  bool _fetching = false;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _cats = await R.i.categories();
    _suppliers = await R.i.suppliers();
    final p = widget.product;
    if (p != null) {
      _barcode.text = p.barcode;
      _name.text = p.name;
      _cost.text = p.costPrice.toStringAsFixed(0);
      _sell.text = p.sellPrice.toStringAsFixed(0);
      _stock.text = p.stock.toString();
      _minStock.text = p.minStock.toString();
      _imageUrl.text = p.imageUrl ?? '';
      _catId = p.categoryId;
      _supplierId = p.supplierId;
      _unit = p.unit;
      _consignment = p.isConsignment == 1;
      _expiry = p.expiryDate != null && p.expiryDate!.isNotEmpty ? DateTime.parse(p.expiryDate!) : null;
      _expiryAlertDays = p.expiryAlertDays;
    } else {
      _catId = (_cats.isNotEmpty) ? (_cats.first['id'] as int) : 0;
    }
    if (mounted) setState(() {});
  }

  Future<void> _scanBarcode() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Scan Barcode Produk')),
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
    if (code == null || code.isEmpty) return;
    _barcode.text = code;
    setState(() => _status = 'Barcode $code terdeteksi. Mencari di database lokal...');
    // 1) Local SQLite first.
    final local = await R.i.productByBarcode(code);
    if (local != null) {
      if (!mounted) return;
      setState(() => _status = 'SUDAH ADA di database: ${local.name} (${rp(local.sellPrice)}). Tidak boleh dobel.');
      return;
    }
    // 2) Open Food Facts fallback.
    setState(() => _status = 'Tidak ada lokal. Mengambil data dari Open Food Facts...');
    await _fetchOpenFoodFacts(code);
  }

  Future<void> _fetchOpenFoodFacts(String code) async {
    setState(() => _fetching = true);
    try {
      final res = await http.get(Uri.parse('${App.openFoodFactsBase}/$code.json'))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final product = data['product'] as Map<String, dynamic>?;
        if (product != null) {
          final name = (product['product_name'] ?? product['product_name_id'] ?? product['product_name_en']) as String? ?? '';
          final img = (product['image_front_small_url'] ?? product['image_url']) as String? ?? '';
          if (name.isNotEmpty) {
            setState(() {
              _name.text = name;
              if (img.isNotEmpty) _imageUrl.text = img;
              _status = 'Data ditemukan di Open Food Facts & di-cache ke form. Lengkapi harga lalu simpan.';
            });
          } else {
            setState(() => _status = 'Barcode tidak ditemukan di Open Food Facts. Isi manual.');
          }
        } else {
          setState(() => _status = 'Produk tidak ada di Open Food Facts. Isi manual.');
        }
      } else {
        setState(() => _status = 'Open Food Facts error HTTP ${res.statusCode}');
      }
    } catch (e) {
      setState(() => _status = 'Gagal mengambil dari internet: $e (bisa diisi offline)');
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _generateBarcode() async {
    final seq = await R.i.nextProductSeq();
    setState(() {
      _barcode.text = nextBarcode(seq);
      _status = 'Barcode internal dibuat: ${_barcode.text}';
    });
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      toast(context, 'Nama produk wajib diisi');
      return;
    }
    setState(() => _saving = true);
    final p = Product(
      id: widget.product?.id,
      barcode: _barcode.text.trim(),
      name: _name.text.trim(),
      categoryId: _catId,
      costPrice: double.tryParse(_cost.text) ?? 0,
      sellPrice: double.tryParse(_sell.text) ?? 0,
      stock: int.tryParse(_stock.text) ?? 0,
      minStock: int.tryParse(_minStock.text) ?? 5,
      unit: _unit,
      imageUrl: _imageUrl.text.trim().isEmpty ? null : _imageUrl.text.trim(),
      supplierId: _supplierId,
      isConsignment: _consignment ? 1 : 0,
      expiryDate: _expiry != null ? dateKey(_expiry!) : null,
      expiryAlertDays: _expiryAlertDays,
    );
    if (widget.product != null) {
      final old = widget.product!;
      if (old.sellPrice != p.sellPrice || old.costPrice != p.costPrice) {
        await R.i.recordPriceChange(old.id!, old.sellPrice, p.sellPrice, old.costPrice, p.costPrice);
      }
    }
    await R.i.saveProduct(p);
    await R.i.logAudit('PRODUCT_SAVE', '${p.name} (${p.barcode.isEmpty ? '-' : p.barcode})');
    if (!mounted) return;
    toast(context, 'Produk tersimpan');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.product == null ? 'Tambah Produk' : 'Edit Produk')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (_status.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF332622) : const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: _fetching
                  ? const Row(children: [SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 8), Text('Mengambil data...', style: TextStyle(fontSize: 12))])
                  : Text(_status, style: const TextStyle(fontSize: 12)),
            ),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _barcode,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Barcode'),
              ),
            ),
            IconButton(onPressed: _scanBarcode, icon: const Icon(Icons.qr_code_scanner), tooltip: 'Scan'),
            IconButton(onPressed: _generateBarcode, icon: const Icon(Icons.auto_fix_high), tooltip: 'Generate barcode'),
          ]),
          const SizedBox(height: 10),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nama Produk *')),
          if (_imageUrl.text.isNotEmpty) ...[
            const SizedBox(height: 8),
            Center(child: _imageUrl.text.startsWith('http')
                ? Image.network(_imageUrl.text, height: 70, errorBuilder: (_, __, ___) => const SizedBox.shrink())
                : const SizedBox.shrink()),
          ],
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextField(controller: _cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga Modal (Rp)'))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _sell, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga Jual (Rp) *'))),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: TextField(controller: _stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stok'))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _minStock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Stok Minimal'))),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _unit,
                decoration: const InputDecoration(labelText: 'Satuan'),
                items: ['pcs', 'kg', 'gr', 'btl', 'pack', 'sak', 'dus', 'liter'].map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                onChanged: (v) => setState(() => _unit = v ?? 'pcs'),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                initialValue: _catId,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: [
                  ..._cats.map((c) => DropdownMenuItem(value: c['id'] as int, child: Text('${c['name']}'))),
                ],
                onChanged: (v) => setState(() => _catId = v ?? 0),
              ),
            ),
            TextButton(
              onPressed: () async {
                final ctrl = TextEditingController();
                final name = await showDialog<String>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Kategori Baru'),
                    content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(labelText: 'Nama kategori')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
                      FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('Tambah')),
                    ],
                  ),
                );
                if (name != null && name.isNotEmpty) {
                  final id = await R.i.addCategory(name);
                  _cats = await R.i.categories();
                  setState(() => _catId = id);
                }
              },
              child: const Text('+ Kategori'),
            ),
          ]),
          const SizedBox(height: 10),
          DropdownButtonFormField<int?>(
            initialValue: _supplierId,
            decoration: const InputDecoration(labelText: 'Supplier (untuk konsinyasi / PO)'),
            items: [const DropdownMenuItem(value: null, child: Text('- tanpa supplier -')), ..._suppliers.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))],
            onChanged: (v) => setState(() => _supplierId = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Konsinyasi (titipan supplier)'),
            subtitle: const Text('Stok titipan: bayar ke supplier hanya saat terjual'),
            value: _consignment,
            activeThumbColor: const Color(0xFFF9A825),
            onChanged: (v) => setState(() => _consignment = v),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_busy_outlined),
            title: Text(_expiry == null ? 'Tanggal kadaluarsa (opsional)' : 'Kadaluarsa: ${fmtDate(_expiry!)}'),
            trailing: TextButton(onPressed: () async {
              final d = await showDatePicker(context: context, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
              if (d != null) setState(() => _expiry = d);
            }, child: const Text('Pilih')),
          ),
          if (_expiry != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.notifications_active_outlined),
              title: Text('Ingatkan $_expiryAlertDays hari sebelum kadaluarsa'),
              trailing: SizedBox(
                width: 90,
                child: TextField(
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(isDense: true),
                  controller: TextEditingController(text: '$_expiryAlertDays'),
                  onChanged: (v) => _expiryAlertDays = int.tryParse(v) ?? 7,
                ),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save),
            label: const Text('Simpan Produk'),
          ),
        ],
      ),
    );
  }
}
