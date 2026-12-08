import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:connectivity_plus/connectivity_plus.dart';

import '../database/database_helper.dart';

/// Offline-first sync queue. Transactions/expenses created while offline are
/// stored locally in SQLite and queued; when internet is available the queue
/// is flushed (to a configured endpoint, or marked synced for local-only mode).
class SyncService {
  static Future<bool> isOnline() async {
    try {
      final List<ConnectivityResult> results =
          await Connectivity().checkConnectivity();
      return !results.contains(ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  static Future<void> enqueue(String entity, Map<String, dynamic> payload) async {
    await DatabaseHelper.instance.insert('syncQueue', {
      'id': '${entity}-${DateTime.now().microsecondsSinceEpoch}',
      'entity': entity,
      'payload': jsonEncode(payload),
      'createdAt': DateTime.now().toIso8601String(),
      'syncedAt': '',
    });
  }

  static Future<int> pendingCount() async {
    final List<Map<String, dynamic>> rows = await DatabaseHelper.instance
        .raw("SELECT COUNT(*) AS c FROM syncQueue WHERE syncedAt = ''");
    return (rows.first['c'] ?? 0) as int;
  }

  static Future<List<Map<String, dynamic>>> pending() => DatabaseHelper.instance
      .raw("SELECT * FROM syncQueue WHERE syncedAt = '' ORDER BY createdAt ASC");

  /// Flushes the queue. If an endpoint is configured it POSTs the batch,
  /// otherwise items are marked synced (local-first mode).
  /// Returns the number of synced items.
  static Future<int> syncNow({http.Client? client}) async {
    if (!await isOnline()) return 0;
    final List<Map<String, dynamic>> items = await pending();
    if (items.isEmpty) return 0;

    final List<Map<String, dynamic>> endpointRows = await DatabaseHelper.instance
        .raw("SELECT value FROM settings WHERE key = 'syncEndpoint'");
    final String endpoint =
        ((endpointRows.first['value'] ?? '') as String).trim();

    if (endpoint.isNotEmpty) {
      try {
        final http.Response resp = await http.post(
          Uri.parse(endpoint),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'device': 'kasirin',
            'items': items.map((Map<String, dynamic> e) => e['payload']).toList(),
          }),
        ).timeout(const Duration(seconds: 30));
        if (resp.statusCode >= 400) return 0;
      } catch (_) {
        return 0;
      }
    }

    for (final Map<String, dynamic> item in items) {
      await DatabaseHelper.instance.rawUpdate(
        "UPDATE syncQueue SET syncedAt = ? WHERE id = ?",
        [DateTime.now().toIso8601String(), item['id']],
      );
      final String entity = (item['entity'] ?? '') as String;
      String refId = '';
      try {
        refId = ((jsonDecode((item['payload'] ?? '{}') as String)
                as Map<String, dynamic>)['refId'] ?? '') as String;
      } catch (_) {}
      if (refId.isNotEmpty && entity == 'transaction') {
        await DatabaseHelper.instance.rawUpdate(
          'UPDATE transactions SET synced = 1 WHERE id = ?', [refId]);
      }
    }
    return items.length;
  }
}
