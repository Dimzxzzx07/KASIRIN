import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/models/models.dart';
import '../../providers/product_provider.dart';
import '../../widgets/common_widgets.dart';

/// Riwayat Harga: every capital/sell price change with date, time and user.
class PriceHistoryScreen extends StatelessWidget {
  final Product product;
  const PriceHistoryScreen({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('Riwayat Harga - ${product.name}')),
      body: FutureBuilder<void>(
        future: context.read<ProductProvider>().loadPriceHistory(product.id),
        builder: (BuildContext ctx, AsyncSnapshot<void> snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<PriceChange> history =
              context.watch<ProductProvider>().priceHistory;
          if (history.isEmpty) {
            return const EmptyState(
                icon: Icons.history,
                title: 'Belum ada perubahan harga',
                subtitle:
                    'Setiap perubahan harga modal/jual tercatat otomatis dengan tanggal, jam, dan pengguna.');
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: history.length,
            itemBuilder: (BuildContext cc, int i) {
              final PriceChange h = history[i];
              return Card(
                child: ListTile(
                  leading: Icon(Icons.sell_outlined, color: c.accentDeep),
                  title: Text(
                      'Jual ${Fmt.rp(h.oldSell)} -> ${Fmt.rp(h.newSell)}',
                      style: const TextStyle(fontSize: 13,
                          fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      'Modal ${Fmt.rp(h.oldCapital)} -> ${Fmt.rp(h.newCapital)}\n'
                      'oleh ${h.userName} - ${Fmt.dateTime(Fmt.parseDate(h.changedAt))}',
                      style: const TextStyle(fontSize: 11.5, height: 1.4)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
