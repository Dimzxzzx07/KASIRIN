import 'package:flutter/material.dart';

import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';

/// Multi-store management: add stores, switch the active one.
/// Transactions and reports are tagged with the active store.
class StoreScreen extends StatefulWidget {
  const StoreScreen({super.key});
  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  List<StoreModel> _stores = [];
  StoreModel? _active;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _stores = await R.i.stores();
    _active = await R.i.activeStore();
    if (mounted) setState(() {});
  }

  Future<void> _add() async {
    final name = TextEditingController();
    final address = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Cabang'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama cabang *')),
          const SizedBox(height: 8),
          TextField(controller: address, decoration: const InputDecoration(labelText: 'Alamat')),
          const SizedBox(height: 8),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'No. WhatsApp')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await R.i.addStore(StoreModel(name: name.text.trim(), address: address.text.trim(), phone: phone.text.trim()));
      await R.i.logAudit('STORE_ADD', name.text.trim());
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Multi Store')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Cabang')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          ..._stores.map((s) {
            final isActive = _active?.id == s.id;
            return Card(
              color: isActive
                  ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E3B2A) : const Color(0xFFE8F5E9))
                  : null,
              child: ListTile(
                leading: Icon(isActive ? Icons.store : Icons.store_outlined, color: isActive ? const Color(0xFF2E7D32) : null),
                title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${s.address.isEmpty ? '-' : s.address} ${s.phone.isNotEmpty ? '- ${s.phone}' : ''}'),
                trailing: isActive
                    ? const Badge('AKTIF', color: Color(0xFF2E7D32))
                    : TextButton(
                        onPressed: () async {
                          await R.i.activateStore(s.id!);
                          _load();
                        },
                        child: const Text('Aktifkan'),
                      ),
              ),
            );
          }),
          if (_stores.isEmpty) const EmptyState(icon: Icons.store_outlined, title: 'Belum ada cabang'),
          const SponsorFooter(),
        ],
      ),
    );
  }
}
