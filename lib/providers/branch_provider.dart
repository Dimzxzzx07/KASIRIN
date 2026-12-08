import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/database/database_helper.dart';
import '../core/models/models.dart';

/// Multi-branch support: data (products, transactions, expenses) is tagged
/// with a branchId and views filter by the active branch.
class BranchProvider extends ChangeNotifier {
  List<Branch> _branches = <Branch>[];
  String _activeId = '';
  String _activeName = '';

  List<Branch> get branches => _branches;
  String get activeId => _activeId;
  String get activeName => _activeName;

  Future<void> load() async {
    _branches = (await DatabaseHelper.instance.query('branches', orderBy: 'isDefault DESC, name ASC'))
        .map((Map<String, dynamic> m) => Branch.fromMap(m))
        .toList();
    if (_activeId.isEmpty && _branches.isNotEmpty) {
      _activeId = _branches.first.id;
      _activeName = _branches.first.name;
    }
    notifyListeners();
  }

  Future<void> setActive(String id) async {
    final Branch? b = _branches.where((Branch b) => b.id == id).firstOrNull;
    if (b == null) return;
    _activeId = id;
    _activeName = b.name;
    notifyListeners();
  }

  Future<void> add(String name, String address, String phone) async {
    final Branch b = Branch(
      id: const Uuid().v4(),
      name: name,
      address: address,
      phone: phone,
      createdAt: DateTime.now().toIso8601String(),
    );
    await DatabaseHelper.instance.insert('branches', b.toMap());
    await load();
  }

  Future<void> update(Branch b) async {
    await DatabaseHelper.instance.update('branches', b.toMap(), b.id);
    await load();
  }

  Future<void> delete(String id) async {
    if (_branches.length <= 1) return;
    if (id == _activeId) return;
    await DatabaseHelper.instance.delete('branches', id);
    await load();
  }
}
