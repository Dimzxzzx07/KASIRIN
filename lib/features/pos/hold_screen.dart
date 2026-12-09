import 'package:material_ui/material_ui.dart';

import '../../core/utils.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';

/// Hold transactions: save a running cart with a label and resume it later.
class HoldScreen extends StatelessWidget {
  const HoldScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Transaksi Ditahan (Hold)')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: R.i.holds(),
        builder: (ctx, snap) {
          final holds = snap.data ?? [];
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (holds.isEmpty) {
            return const EmptyState(
              icon: Icons.pause_circle_outline,
              title: 'Tidak ada transaksi ditahan',
              subtitle: 'Gunakan tombol "Tahan" di keranjang kasir untuk menyimpan transaksi sementara',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: holds.length,
            itemBuilder: (ctx, i) {
              final h = holds[i];
              final count = (h['items_json'] as String).length; // raw length as rough size
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.pause_circle_outline),
                  title: Text('${h['label']}'),
                  subtitle: Text('${fmtDateTime(DateTime.parse(h['created_at'] as String))} - promo: ${h['promo'] ?? '-'} ($count char)'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    TextButton(onPressed: () => Navigator.pop(context, h), child: const Text('Lanjutkan')),
                    TextButton(onPressed: () async {
                      await R.i.deleteHold(h['id'] as int);
                      if (context.mounted) Navigator.pop(context, null);
                    }, child: const Text('Hapus', style: TextStyle(color: Color(0xFFC62828)))),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
