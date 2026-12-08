import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/database_helper.dart';
import '../utils/formatters.dart';

/// Backup & restore center: export/import the local SQLite file,
/// automatic daily backups kept in app storage (last 7 kept).
class BackupService {
  static Future<Directory> backupDir() async {
    final Directory support = await getApplicationSupportDirectory();
    final Directory dir = Directory(p.join(support.path, 'kasirin_backups'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Copies the live database (safely closed during the copy) into a dated file.
  static Future<File> backupNow({String? label}) async {
    final String path = await DatabaseHelper.instance.dbPath;
    await DatabaseHelper.instance.close();
    final Directory dir = await backupDir();
    final String stamp =
        '${DateTime.now().year}${Fmt.two(DateTime.now().month)}${Fmt.two(DateTime.now().day)}-${Fmt.two(DateTime.now().hour)}${Fmt.two(DateTime.now().minute)}';
    final File dest = File(p.join(dir.path, 'kasirin-$stamp${label != null ? '-$label' : ''}.db'));
    await File(path).copy(dest.path);
    final SharedPreferences sp = await SharedPreferences.getInstance();
    await sp.setString('lastBackupAt', DateTime.now().toIso8601String());
    return dest;
  }

  /// Auto backup on app start (when enabled); keeps only the 7 newest.
  static Future<void> autoBackupIfEnabled() async {
    try {
      final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
          .raw("SELECT value FROM settings WHERE key = 'autoBackup'");
      final String enabled = ((rows.first['value'] ?? '1') as String);
      if (enabled != '1') return;
      final SharedPreferences sp = await SharedPreferences.getInstance();
      final String? last = sp.getString('lastBackupAt');
      if (last != null &&
          DateTime.tryParse(last) != null &&
          DateTime.now().difference(DateTime.parse(last)).inHours < 20) {
        return;
      }
      await backupNow(label: 'auto');
      await _pruneOldBackups();
    } catch (_) {
      // Never crash the app for a backup issue.
    }
  }

  static Future<void> setAutoBackup(bool enabled) async {
    await DatabaseHelper.instance.rawUpdate(
      'INSERT OR REPLACE INTO settings(key, value) VALUES(?, ?)',
      ['autoBackup', enabled ? '1' : '0']);
    if (enabled) {
      final SharedPreferences sp = await SharedPreferences.getInstance();
      await sp.setString('lastBackupAt', DateTime.now().toIso8601String());
    }
  }

  static Future<void> _pruneOldBackups() async {
    final Directory dir = await backupDir();
    final List<File> files = (await dir.list().toList())
        .whereType<File>()
        .toList()
      ..sort((File a, File b) => b.statSync().modified.compareTo(a.statSync().modified));
    for (int i = 7; i < files.length; i++) {
      try {
        await files[i].delete();
      } catch (_) {}
    }
  }

  static Future<List<Map<String, Object>>> listBackups() async {
    final Directory dir = await backupDir();
    final List<File> files = (await dir.list().toList())
        .whereType<File>()
        .where((File f) => f.path.endsWith('.db'))
        .toList()
      ..sort((File a, File b) => b.statSync().modified.compareTo(a.statSync().modified));
    return files
        .map((File f) => {
              'path': f.path,
              'name': p.basename(f.path),
              'size': f.lengthSync(),
              'modified': f.statSync().modified,
            })
        .toList();
  }

  /// Shares the current database file (WhatsApp/Drive/etc) or saves it
  /// through the platform save dialog.
  static Future<void> exportDatabase() async {
    final File backup = await backupNow(label: 'export');
    await Share.shareXFiles([XFile(backup.path, mimeType: 'application/octet-stream')],
        text: 'Backup database KASIRIN');
  }

  /// Picks a .db file and restores it. App should restart afterwards.
  static Future<String> importDatabase() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      dialogTitle: 'Pilih file backup database KASIRIN (.db)',
    );
    if (result == null || result.files.isEmpty) return 'cancelled';
    final String? source = result.files.single.path;
    if (source == null) return 'error: file tidak valid';
    try {
      final String path = await DatabaseHelper.instance.dbPath;
      await DatabaseHelper.instance.close();
      final File f = File(path);
      if (await f.exists()) await f.delete();
      await File(source).copy(path);
      return 'ok';
    } catch (e) {
      return 'error: $e';
    }
  }
}
