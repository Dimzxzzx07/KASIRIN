import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/database.dart';
import '../data/repo.dart';

/// Backup Center: full export of every SQLite table to a JSON file and
/// restore back into the device. Data never leaves the device unless the
/// user explicitly shares the backup file.
class BackupService {
  static Future<File> exportAll({String user = 'owner'}) async {
    final db = DBHelper.db;
    const tables = [
      'settings', 'stores', 'categories', 'products', 'price_changes',
      'customers', 'transactions', 'transaction_items', 'holds', 'kasbon',
      'kasbon_payments', 'promos', 'expenses', 'suppliers', 'supplier_debts',
      'purchase_orders', 'po_items', 'stock_opnames', 'stock_opname_items',
      'stock_movements', 'audit_logs', 'notifications', 'daily_closings',
    ];
    final data = <String, dynamic>{};
    data['app'] = 'KASIRIN';
    data['exported_at'] = DateTime.now().toIso8601String();
    data['format'] = 'kasirin-backup-v1';
    for (final t in tables) {
      data[t] = await db.query(t);
    }
    final dir = await getApplicationDocumentsDirectory();
    final ts = DateTime.now().toIso8601String().replaceAll(RegExp(r'[:\-.]'), '').substring(0, 14);
    final file = File('${dir.path}/KASIRIN-backup-$ts.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    await R.i.logAudit('BACKUP', 'Export ${file.path}', user: user);
    return file;
  }

  static Future<void> shareBackup(File file) async {
    await Share.shareXFiles([XFile(file.path)], text: 'Backup KASIRIN');
  }

  static Future<String> importAndRestore({String user = 'owner'}) async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.any);
    final path = picked?.files.single.path;
    if (path == null) return 'Dibatalkan';
    final raw = await File(path).readAsString();
    final data = jsonDecode(raw) as Map<String, dynamic>;
    if (data['format'] != 'kasirin-backup-v1') return 'File bukan backup KASIRIN';
    await DBHelper.wipeAll();
    final db = DBHelper.db;
    const tables = [
      'settings', 'stores', 'categories', 'products', 'price_changes',
      'customers', 'transactions', 'transaction_items', 'holds', 'kasbon',
      'kasbon_payments', 'promos', 'expenses', 'suppliers', 'supplier_debts',
      'purchase_orders', 'po_items', 'stock_opnames', 'stock_opname_items',
      'stock_movements', 'audit_logs', 'notifications', 'daily_closings',
    ];
    final batch = db.batch();
    for (final t in tables) {
      final rows = (data[t] as List?) ?? [];
      for (final r in rows) {
        batch.insert(t, Map<String, dynamic>.from(r as Map));
      }
    }
    await batch.commit(noResult: true);
    await R.i.logAudit('BACKUP', 'Restore dari $path', user: user);
    return 'Restore berhasil: ${tables.length} tabel dipulihkan';
  }
}
