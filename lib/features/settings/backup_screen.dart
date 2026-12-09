import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../services/backup_service.dart';
import '../../widgets/common.dart';
import 'package:provider/provider.dart';

/// Backup Center: export every SQLite table to JSON and restore.
class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Backup Center')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.file_download_outlined),
              title: const Text('Export Backup'),
              subtitle: const Text('Semua tabel SQLite ke satu file JSON. Bagikan ke WhatsApp/Drive/email untuk simpanan luar perangkat.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                try {
                  final user = context.read<AppState>().role;
                  final file = await BackupService.exportAll(user: user);
                  await BackupService.shareBackup(file);
                  if (context.mounted) toast(context, 'Backup dibuat: ${file.path.split('/').last}');
                } catch (e) {
                  if (context.mounted) toast(context, 'Gagal: $e');
                }
              },
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.restore),
              title: const Text('Restore Backup'),
              subtitle: const Text('PERHATIAN: seluruh data saat ini akan DIGANTI dengan isi file backup.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => confirmDialog(
                context,
                title: 'Restore backup?',
                message: 'Semua data sekarang akan dihapus dan diganti data dari file backup. Lanjutkan?',
                onYes: () async {
                  try {
                    final msg = await BackupService.importAndRestore();
                    if (context.mounted) toast(context, msg);
                  } catch (e) {
                    if (context.mounted) toast(context, 'Gagal: $e');
                  }
                },
                yesText: 'Restore',
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Data tersimpan 100% lokal di SQLite perangkat (offline penuh). '
            'Sinkronisasi antar perangkat dilakukan lewat file backup ini - '
            'data tidak pernah dikirim ke server mana pun tanpa izin Anda.',
            style: TextStyle(fontSize: 12),
          ),
          const SponsorFooter(),
        ],
      ),
    );
  }
}
