import 'package:uuid/uuid.dart';

import '../database/database_helper.dart';

/// Full activity audit trail: who did what, when (date + exact time).
class AuditService {
  static Future<void> log(
    String action,
    String detail, {
    String userName = 'Sistem',
    String role = 'system',
  }) async {
    await DatabaseHelper.instance.insert('auditLogs', {
      'id': const Uuid().v4(),
      'userName': userName,
      'role': role,
      'action': action,
      'detail': detail,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }
}
