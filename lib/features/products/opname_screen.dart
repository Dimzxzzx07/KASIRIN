import 'package:material_ui/material_ui.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import '../../data/repo_ext.dart';

/// Stock Opname: physical count with automatic diff calculation and
/// reason recording; finalize applies corrections to product stock.
class OpnameScreen extends StatefulWidget {
  const OpnameScreen({super.key});
  @override
  State<OpnameScreen> createState() => _OpnameScreenState();
}

class _OpnameScreenState extends State<OpnameScreen> {
  int? _activeId;
  final Map<int, TextEditingController> _actualCtrls = {};
  final Map<int, TextEditingController> _reasonCtrls = {};
  List<Product> _products = [];
  List<Opname> _history = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    _history = await R.i.opnameList();
    if (mounted) setState(() {});
  }

  Future<void> _startOpname() async {
    _products = await R.i.products();
    final id = await R.i.createOpname(note: 'Opname ${fmtDate(DateTime.now())}');
    setState(() {
      _activeId = id;
      _actualCtrls.clear();
      _reasonCtrls.clear();
      for (final p in _products) {
        _actualCtrls[p.id!] = TextEditingController(text: '${p.stock}');
        _reasonCtrls[p.id!] = TextEditingController();
      }
    });
    await _loadHistory();
  }

  Future<void> _finalize() async {
    for (final p in _products) {
      final actual = int.tryParse(_actualCtrls[p.id!]?.text ?? '') ?? p.stock;
      if (actual != p.stock) {
        await R.i.addOpnameItem(_activeId!, p, actual, _reasonCtrls[p.id!]?.text ?? 'tidak dijelaskan');
      }
    }
    final msg = await R.i.finalizeOpname(_activeId!);
    if (!mounted) return;
    toast(context, msg);
    setState(() => _activeId = null);
    _loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stock Opname')),
      body: _activeId == null ? _historyView() : _countingView(),
      bottomNavigationBar: _activeId == null
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(onPressed: _startOpname, icon: const Icon(Icons.rule), label: const Text('Mulai Opname Baru')),
            )
          : Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(onPressed: _finalize, icon: const Icon(Icons.check_circle), label: const Text('Selesaikan & Terapkan Selisih')),
            ),
    );
  }

  Widget _historyView() {
    if (_history.isEmpty) {
      return const EmptyState(icon: Icons.rule, title: 'Belum ada opname', subtitle: 'Opname membandingkan stok fisik vs sistem, otomatis hitung selisih + alasan');
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _history.length,
      itemBuilder: (ctx, i) {
        final o = _history[i];
        return Card(
          child: ListTile(
            leading: Icon(o.status == 'open' ? Icons.pending : Icons.check_circle, color: o.status == 'open' ? const Color(0xFFF9A825) : const Color(0xFF2E7D32)),
            title: Text(o.code, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${fmtDateTime(DateTime.parse(o.createdAt))} - ${o.status == 'open' ? 'belum selesai' : 'selesai'}'),
            trailing: o.status == 'open'
                ? TextButton(onPressed: () async {
                    await R.i.finalizeOpname(o.id!);
                    _loadHistory();
                  }, child: const Text('Tutup'))
                : null,
          ),
        );
      },
    );
  }

  Widget _countingView() {
    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: _products.length,
      itemBuilder: (ctx, i) {
        final p = _products[i];
        final actual = int.tryParse(_actualCtrls[p.id!]?.text ?? '') ?? p.stock;
        final diff = actual - p.stock;
        return Card(
          color: diff != 0
              ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF3A2A20) : const Color(0xFFFFF3E0))
              : null,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
                Text('Sistem: ${p.stock}', style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor)),
                const SizedBox(width: 8),
                SizedBox(
                  width: 74,
                  child: TextField(
                    controller: _actualCtrls[p.id!],
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(isDense: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                BadgePill(diff == 0 ? 'OK' : (diff > 0 ? '+$diff' : '$diff'), color: diff == 0 ? const Color(0xFF2E7D32) : (diff > 0 ? const Color(0xFF1565C0) : const Color(0xFFC62828))),
              ]),
              if (diff != 0)
                TextField(
                  controller: _reasonCtrls[p.id!],
                  decoration: const InputDecoration(hintText: 'Alasan selisih (rusak, hilang, salah catat...)', isDense: true),
                  style: const TextStyle(fontSize: 12),
                ),
            ]),
          ),
        );
      },
    );
  }
}
