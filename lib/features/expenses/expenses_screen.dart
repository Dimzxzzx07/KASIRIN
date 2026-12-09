import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import 'package:provider/provider.dart';

/// Expenses with public/business vs private separation (used for
/// cash reconciliation and the general ledger).
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  List<Expense> _list = [];
  double _monthTotal = 0;
  double _monthPrivate = 0;
  static const _cats = ['Belanja Barang', 'Sewa', 'Listrik & Air', 'Gaji', 'Transport', 'Privat', 'Lainnya'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _list = await R.i.expenses();
    final n = DateTime.now();
    final start = dateKey(DateTime(n.year, n.month, 1));
    final end = dateKey(n);
    _monthTotal = await R.i.expenseTotal(start, end);
    _monthPrivate = await R.i.expenseTotal(start, end, includePrivate: false);
    if (mounted) setState(() {});
  }

  Future<void> _add() async {
    final desc = TextEditingController();
    final amount = TextEditingController();
    String cat = _cats.first;
    bool priv = false;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Pengeluaran Baru', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: _cats.map((c) => ChoiceChip(
                    label: Text(c),
                    selected: cat == c,
                    onSelected: (_) => setD(() => cat = c),
                  )).toList(),
            ),
            const SizedBox(height: 10),
            TextField(controller: desc, decoration: const InputDecoration(labelText: 'Keterangan')),
            const SizedBox(height: 8),
            TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Jumlah (Rp)', prefixText: 'Rp ')),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Pengeluaran Pribadi'), subtitle: const Text('Dipisah dari kas usaha (tidak masuk laba usaha)'), value: priv, onChanged: (v) => setD(() => priv = v)),
            FilledButton(
              onPressed: () {
                if (double.tryParse(amount.text) == null) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Simpan'),
            ),
          ]),
        ),
      ),
    );
    if (ok == true) {
      await R.i.saveExpense(Expense(
        category: cat,
        description: desc.text.trim(),
        amount: double.parse(amount.text),
        isPrivate: priv ? 1 : 0,
      ));
      await R.i.logAudit('EXPENSE_ADD', '$cat: ${rp(double.parse(amount.text))} ${priv ? '(pribadi)' : ''}');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isOwner = context.watch<AppState>().isOwner;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengeluaran')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Catat')),
      body: Column(children: [
        if (isOwner)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Expanded(child: StatCard(icon: Icons.money_off, label: 'Bulan Ini (usaha)', value: rp(_monthTotal - _monthPrivate))),
              const SizedBox(width: 8),
              Expanded(child: StatCard(icon: Icons.lock_person, label: 'Pribadi', value: rp(_monthPrivate), color: const Color(0xFFC62828))),
            ]),
          ),
        Expanded(
          child: _list.isEmpty
              ? const EmptyState(icon: Icons.money_off_csred_outlined, title: 'Belum ada pengeluaran')
              : ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: _list.length,
                  itemBuilder: (ctx, i) {
                    final e = _list[i];
                    return Card(
                      child: ListTile(
                        leading: Icon(e.isPrivate == 1 ? Icons.lock_person : Icons.storefront),
                        title: Text('${e.category} - ${e.description.isEmpty ? 'tanpa keterangan' : e.description}'),
                        subtitle: Text(fmtDateTime(DateTime.parse(e.createdAt!))),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(rp(e.amount), style: const TextStyle(fontWeight: FontWeight.w800)),
                          IconButton(
                            onPressed: () async {
                              await R.i.deleteExpense(e.id!);
                              _load();
                            },
                            icon: const Icon(Icons.delete_outline, size: 20),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
