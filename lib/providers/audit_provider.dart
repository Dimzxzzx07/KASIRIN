import 'package:flutter/material.dart';

import '../core/database/database_helper.dart';
import '../core/models/models.dart';

/// Audit log viewer state (who changed what, when - to the exact minute).
class AuditProvider extends ChangeNotifier {
  List<AuditLog> _logs = <AuditLog>[];
  String _search = '';
  String _user = 'Semua';

  List<AuditLog> get logs => _logs;
  String get search => _search;
  String get user => _user;

  void setSearch(String v) {
    _search = v;
    notifyListeners();
  }

  void setUser(String u) {
    _user = u;
    notifyListeners();
  }

  Future<void> reload() async {
    final List<String> where = <String>[];
    final List<Object?> args = <Object?>[];
    if (_user != 'Semua') {
      where.add('userName = ?');
      args.add(_user);
    }
    if (_search.trim().isNotEmpty) {
      where.add('(action LIKE ? OR detail LIKE ?)');
      final String like = '%${_search.trim()}%';
      args..add(like)..add(like);
    }
    final String sql =
        'SELECT * FROM auditLogs ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')} '} ORDER BY createdAt DESC LIMIT 400';
    _logs = (await DatabaseHelper.instance.raw(sql, args))
        .map((Map<String, dynamic> m) => AuditLog.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<List<String>> userNames() async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
        .raw('SELECT DISTINCT userName FROM auditLogs');
    return <String>['Semua', ...rows.map((Map<String, dynamic> r) => (r['userName'] ?? '') as String)];
  }
}
