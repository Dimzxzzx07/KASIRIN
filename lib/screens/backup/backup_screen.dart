import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/backup_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 3 - Pusat Backup: export/import SQLite database file,
/// automatic local backups, restore & device-to-device transfer
/// (via shared file, e.g. WhatsApp/Drive).
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  List<Map<String, Object>> _backups = <Map<String, Object>>[];
  String _lastBackup = '-';
  bool _auto = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _backups = await BackupService.listBackups();
    final SharedPreferences sp = await SharedPreferences.getInstance();
    final String? last = sp.getString('lastBackupAt');
    if (!mounted) return;
    setState(() {
      _lastBackup =
          (last != null && last.isNotEmpty) ? Fmt.dateTime(DateTime.parse(last)) : '-';
      _auto = _backups.isNotEmpty || _auto;
    });
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pusat Backup')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: c.cardYellow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.border)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Data utama tersimpan lokal di perangkat (SQLite).',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: c.text)),
                const SizedBox(height: 4),
                Text(
                    'Backup berkala agar data aman jika HP/laptop hilang. File backup bisa dikirim ke HP lain lalu diimpor untuk sinkronisasi antar perangkat.',
                    style: TextStyle(
                        fontSize: 11.5,
                        color: c.subtext,
                        height: 1.4)),
                const SizedBox(height: 6),
                Text('Backup terakhir: $_lastBackup',
                    style: TextStyle(fontSize: 11.5, color: c.text)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: () async {
              await BackupService.exportDatabase();
              await _load();
            },
            icon: const Icon(Icons.file_upload_outlined),
            label: const Text('Export Database (Share / WA / Drive)'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final String res = await BackupService.importDatabase();
              if (!mounted) return;
              if (res == 'ok') {
                showSnack(context,
                    'Database dipulihkan. Tutup & buka ulang aplikasi agar data termuat ulang.');
              } else if (res != 'cancelled') {
                showSnack(context, res, error: true);
              }
            },
            icon: const Icon(Icons.file_download_outlined),
            label: const Text('Impor / Restore Database (.db)'),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            title: const Text('Backup otomatis harian (lokal)'),
            subtitle: const Text(
                'Menyimpan salinan ke penyimpanan aplikasi, 7 backup terakhir disimpan'),
            value: _auto,
            onChanged: (bool v) {
              setState(() => _auto = v);
              BackupService.setAutoBackup(v);
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              await BackupService.backupNow(label: 'manual');
              await _load();
              if (mounted) showSnack(context, 'Backup manual tersimpan');
            },
            icon: const Icon(Icons.save),
            label: const Text('Backup Manual Sekarang'),
          ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'File Backup Tersimpan'),
          ..._backups.map((Map<String, Object> b) => ListTile(
                dense: true,
                leading:
                    Icon(Icons.saved_search, color: c.primary, size: 20),
                title: Text((b['name'] ?? '') as String,
                    style: const TextStyle(fontSize: 12.5)),
                subtitle: Text(
                    '${Fmt.dateTime(b['modified']! as DateTime)} - ${((((b['size'] ?? 0) as int)) / 1024).toStringAsFixed(0)} KB',
                    style: const TextStyle(fontSize: 10.5)),
              )),
          if (_backups.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Belum ada file backup lokal',
                  style: TextStyle(fontSize: 12, color: c.subtext)),
            ),
        ],
      ),
    );
  }
}
