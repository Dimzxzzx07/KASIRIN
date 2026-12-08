import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/branch_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 3 - Multi Cabang: manage branches in one ecosystem,
/// switch the active branch (data filtered per branch).
class BranchScreen extends StatelessWidget {
  const BranchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final BranchProvider prov = context.watch<BranchProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Multi Cabang')),
      floatingActionButton: auth.isOwner
          ? FloatingActionButton.extended(
              onPressed: () => _addBranch(context),
              icon: const Icon(Icons.add),
              label: const Text('Cabang Baru'))
          : null,
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: c.cardYellow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.border)),
            child: Text(
              'Kelola beberapa cabang toko dalam satu ekosistem terpadu. Produk, transaksi, dan pengeluaran ditandai per cabang dan tampil sesuai cabang aktif.',
              style: TextStyle(fontSize: 11.5, color: c.text, height: 1.4),
            ),
          ),
          const SizedBox(height: 12),
          ...prov.branches.map((Branch b) {
            final bool active = b.id == prov.activeId;
            return Card(
              child: ListTile(
                leading: Icon(
                    active ? Icons.storefront : Icons.store_outlined,
                    color: active ? c.accentDeep : c.primary),
                title: Text(b.name,
                    style: TextStyle(fontWeight: FontWeight.w800,
                        color: c.text)),
                subtitle: Text(
                    '${b.address.isEmpty ? '-' : b.address} ${b.phone.isEmpty ? '' : '- ${b.phone}'}'),
                trailing: active
                    ? StatusChip(label: 'AKTIF', color: c.success)
                    : (auth.isOwner
                        ? OutlinedButton(
                            onPressed: () => prov.setActive(b.id),
                            child: const Text('Aktifkan'))
                        : null),
              ),
            );
          }),
          if (prov.branches.length <= 1)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                  'Saat ini hanya ada 1 cabang. Tambahkan cabang kedua untuk mulai mengelola multi toko.',
                  style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Future<void> _addBranch(BuildContext context) async {
    final BranchProvider prov = context.read<BranchProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    if (!auth.isOwner) return;
    final TextEditingController name = TextEditingController();
    final TextEditingController addr = TextEditingController();
    final TextEditingController phone = TextEditingController();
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
            Text('Cabang Baru',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                    color: Theme.of(ctx).colorScheme.primary)),
            const SizedBox(height: 10),
            TextField(controller: name,
                decoration: const InputDecoration(labelText: 'Nama Cabang *')),
            TextField(controller: addr,
                decoration: const InputDecoration(labelText: 'Alamat')),
            TextField(controller: phone,
                decoration: const InputDecoration(labelText: 'Telepon')),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                await prov.add(name.text, addr.text, phone.text);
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
