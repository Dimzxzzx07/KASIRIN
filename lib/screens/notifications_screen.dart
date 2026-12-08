import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../providers/notification_provider.dart';
import '../widgets/common_widgets.dart';

/// Pusat Notifikasi: all real-time alerts (low stock, expiry, debts,
/// supplier due dates, sync queue, security) + alarm silencer.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final NotificationProvider notif = context.watch<NotificationProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pusat Notifikasi'),
        actions: [
          if (notif.alarmPlaying)
            TextButton.icon(
              onPressed: () => notif.stopAlarm(),
              icon: const Icon(Icons.volume_off, size: 18),
              label: const Text('Matikan Alarm'),
            ),
          IconButton(
            tooltip: 'Tandai semua dibaca',
            onPressed: () => notif.markAllRead(),
            icon: const Icon(Icons.done_all),
          ),
          IconButton(
            tooltip: 'Hapus semua',
            onPressed: () async {
              if (await confirmDialog(context, 'Hapus Notifikasi',
                  'Hapus semua notifikasi?')) {
                await notif.clearAll();
              }
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: notif.items.isEmpty
          ? const EmptyState(
              icon: Icons.notifications_none,
              title: 'Belum ada notifikasi',
              subtitle:
                  'Peringatan stok, kedaluwarsa, jatuh tempo kasbon/utang supplier, dan alert keamanan akan muncul di sini secara real-time.')
          : RefreshIndicator(
              onRefresh: () async => notif.refresh(),
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: notif.items.length,
                itemBuilder: (BuildContext ctx, int i) {
                  final n = notif.items[i];
                  return Container(
                    margin: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: n.isRead == 0 ? c.cardYellow : c.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.border),
                    ),
                    child: ListTile(
                      leading: Icon(_icon(n.type),
                          color: _color(n.type, c), size: 26),
                      title: Text(n.title,
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: n.isRead == 0
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: c.text)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 2),
                          Text(n.body,
                              style: TextStyle(
                                  fontSize: 12, color: c.subtext)),
                          const SizedBox(height: 3),
                          Text(Fmt.dateTime(n.dt),
                              style: TextStyle(
                                  fontSize: 10, color: c.subtext)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  IconData _icon(String type) => switch (type) {
        'stock' => Icons.inventory_2_outlined,
        'expiry' => Icons.event_busy,
        'debt' => Icons.account_balance_wallet_outlined,
        'supplier' => Icons.local_shipping_outlined,
        'sync' => Icons.cloud_sync,
        'security' => Icons.security,
        _ => Icons.info_outline,
      };

  Color _color(String type, KP c) => switch (type) {
        'stock' => c.danger,
        'expiry' => c.accentDeep,
        'debt' => c.info,
        'supplier' => c.primary,
        'sync' => c.info,
        'security' => c.danger,
        _ => c.subtext,
      };
}
