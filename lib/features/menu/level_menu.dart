import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../widgets/common.dart';

/// Three-level feature menu — features are grouped by level, never all
/// dumped on one screen at once.
class LevelMenuScreen extends StatelessWidget {
  const LevelMenuScreen({super.key});

  IconData _icon(String key) => switch (key) {
        'pos' => Icons.point_of_sale,
        'product' => Icons.inventory_2_outlined,
        'stock' => Icons.assignment_outlined,
        'receipt' => Icons.receipt_long_outlined,
        'people' => Icons.people_outline,
        'expense' => Icons.money_off_outlined,
        'report' => Icons.bar_chart,
        'supplier' => Icons.local_shipping_outlined,
        'ai' => Icons.psychology_outlined,
        'store' => Icons.store_outlined,
        'qris' => Icons.qr_code_2,
        'security' => Icons.security_outlined,
        'printer' => Icons.print_outlined,
        'backup' => Icons.backup_outlined,
        'info' => Icons.info_outline,
        _ => Icons.chevron_right,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menu Fitur - 3 Level')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: LevelMenu.levels.map((lvl) {
          final isAdvanced = lvl['level'] == 3;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              color: isAdvanced && Theme.of(context).brightness == Brightness.light
                  ? const Color(0xFFFFF8E1)
                  : null,
              child: ExpansionTile(
                initiallyExpanded: lvl['level'] == 1,
                title: Text(lvl['title'], style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(lvl['subtitle']),
                childrenPadding: const EdgeInsets.only(bottom: 10),
                children: (lvl['items'] as List).map((it) {
                  final item = it as Map<String, dynamic>;
                  return ListTile(
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: .1),
                      child: Icon(_icon(item['icon']), size: 19, color: Theme.of(context).colorScheme.primary),
                    ),
                    title: Text(item['label'], style: const TextStyle(fontWeight: FontWeight.w600)),
                    onTap: () {
                      final route = item['route'] as String;
                      if (route == '/settings/qris') {
                        Navigator.pushNamed(context, '/settings/qris');
                      } else if (route.startsWith('/settings')) {
                        Navigator.pushNamed(context, route);
                      } else if (route == '/reports') {
                        Navigator.pushNamed(context, '/reports');
                      } else {
                        Navigator.pushNamed(context, route);
                      }
                    },
                  );
                }).toList(),
              ),
            ),
          );
        }).toList(),
      ),
      bottomNavigationBar: const Padding(padding: EdgeInsets.all(10), child: SponsorFooter(compact: true)),
    );
  }
}
