import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/database/database_helper.dart';
import '../core/models/models.dart';
import '../core/services/audit_service.dart';
import 'auth_provider.dart';

/// Promo / voucher / coupon management with min-purchase rules.
class PromoProvider extends ChangeNotifier {
  List<Promo> _promos = <Promo>[];

  List<Promo> get promos => _promos;
  List<Promo> get activePromos => _promos.where((Promo p) => p.usable).toList();

  Future<void> reload() async {
    _promos = (await DatabaseHelper.instance
            .query('promos', orderBy: 'createdAt DESC'))
        .map((Map<String, dynamic> m) => Promo.fromMap(m))
        .toList();
    notifyListeners();
  }

  Future<void> addPromo(Promo p, {required AuthProvider auth}) async {
    await DatabaseHelper.instance.insert('promos', p.toMap());
    await AuditService.log('PROMO_ADD',
        '${p.code} (${p.type} ${p.value}, min ${p.minPurchase})',
        userName: auth.currentUserName, role: auth.currentRole);
    await reload();
  }

  Future<void> updatePromo(Promo p, Map<String, dynamic> patch,
      {required AuthProvider auth}) async {
    await DatabaseHelper.instance.update('promos', {...p.toMap(), ...patch}, p.id);
    await AuditService.log('PROMO_EDIT', '${p.code} diperbarui',
        userName: auth.currentUserName, role: auth.currentRole);
    await reload();
  }

  Future<void> deletePromo(Promo p, {required AuthProvider auth}) async {
    await DatabaseHelper.instance.delete('promos', p.id);
    await AuditService.log('PROMO_DELETE', '${p.code} dihapus',
        userName: auth.currentUserName, role: auth.currentRole);
    await reload();
  }

  static Promo build({
    required String code,
    required String type,
    required double value,
    double minPurchase = 0,
    double maxDiscount = 0,
    DateTime? from,
    DateTime? until,
    int usageLimit = 0,
    String description = '',
  }) =>
      Promo(
        id: const Uuid().v4(),
        code: code.toUpperCase().trim(),
        type: type,
        value: value,
        minPurchase: minPurchase,
        maxDiscount: maxDiscount,
        activeFrom: from?.toIso8601String() ?? '',
        activeUntil: until?.toIso8601String() ?? '',
        isActive: 1,
        usageLimit: usageLimit,
        description: description,
        createdAt: DateTime.now().toIso8601String(),
      );
}
