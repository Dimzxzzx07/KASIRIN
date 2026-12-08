import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/branch_provider.dart';
import '../../providers/expense_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 2 - Pengeluaran: expense list, add form, store-vs-personal
/// wallet separation with transfers.
class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final ExpenseProvider prov = context.watch<ExpenseProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Pengeluaran & Dompet')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Catat Pengeluaran'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Hari Ini',
                  value: Fmt.rp(prov.todayTotal),
                  icon: Icons.money_off,
                  color: c.danger,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  label: 'Bulan Ini',
                  value: Fmt.rp(prov.monthTotal),
                  icon: Icons.calendar_month,
                  color: c.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const SectionHeader(title: 'Dompet (Toko vs Pribadi)'),
          ...prov.wallets.map((w) => ListTile(
                leading: Icon(
                    w.isStore ? Icons.storefront : Icons.person_outline,
                    color: w.isStore ? c.primary : c.info),
                title: Text(w.name),
                subtitle: Text(w.isStore ? 'Rekening toko' : 'Uang pribadi (dipisah dari kas toko)'),
                trailing: Text(Fmt.rp(w.balance),
                    style: TextStyle(fontWeight: FontWeight.w800,
                        fontSize: 14, color: c.text)),
              )),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: () => _transferDialog(context),
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Transfer Antar Dompet (pemilik)'),
          ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'Riwayat Pengeluaran'),
          ...prov.expenses.map((e) => Card(
                child: ListTile(
                  leading: Icon(Icons.money_off_csred_outlined,
                      color: c.danger),
                  title: Text(e.description,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      '${e.category} - ${e.wallet} - ${Fmt.dateTime(e.dt)}${auth.isOwner ? ' - ${e.userName}' : ''}',
                      style: const TextStyle(fontSize: 11.5)),
                  trailing: Text(Fmt.rp(e.amount),
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: c.danger)),
                ),
              )),
          if (prov.expenses.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: EmptyState(
                  icon: Icons.savings_outlined,
                  title: 'Belum ada pengeluaran',
                  subtitle:
                      'Catat biaya listrik, sewa, gaji, transport, dll. Pengeluaran otomatis masuk Buku Besar.'),
            ),
        ],
      ),
    );
  }

  Future<void> _addDialog(BuildContext context) async {
    final ExpenseProvider prov = context.read<ExpenseProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final BranchProvider branch = context.read<BranchProvider>();
    final TextEditingController desc = TextEditingController();
    final TextEditingController amount = TextEditingController();
    String category = AppConstants.expenseCategories.first;
    String wallet = 'Kas Toko';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(bctx).viewInsets.bottom,
              left: 16, right: 16, top: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Catat Pengeluaran',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                      color: Theme.of(bctx).colorScheme.primary)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: AppConstants.expenseCategories
                    .map((String e) => DropdownMenuItem<String>(
                        value: e, child: Text(e)))
                    .toList(),
                onChanged: (String? v) => setM(() => category = v ?? 'Lainnya'),
              ),
              TextField(controller: desc,
                  decoration:
                      const InputDecoration(labelText: 'Keterangan')),
              TextField(controller: amount,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Nominal (Rp) *')),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(value: 'Kas Toko', label: Text('Kas Toko')),
                  ButtonSegment<String>(value: 'Bank / QRIS', label: Text('Bank/QRIS')),
                  ButtonSegment<String>(value: 'Dompet Pribadi', label: Text('Pribadi')),
                ],
                selected: <String>{wallet},
                onSelectionChanged: (Set<String> s) =>
                    setM(() => wallet = s.first),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final double a =
                      double.tryParse(amount.text.replaceAll('.', '')) ?? 0;
                  final String res = await prov.addExpense(
                      category, desc.text, a, wallet,
                      auth: auth, branch: branch);
                  if (bctx.mounted) {
                    Navigator.pop(bctx);
                    if (context.mounted) {
                      showSnack(context,
                          res == 'ok' ? 'Pengeluaran dicatat' : res,
                          error: res != 'ok');
                    }
                  }
                },
                child: const Text('Simpan'),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _transferDialog(BuildContext context) async {
    final ExpenseProvider prov = context.read<ExpenseProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final BranchProvider branch = context.read<BranchProvider>();
    if (prov.wallets.length < 2) return;
    String from = prov.wallets.first.name;
    String to = prov.wallets.last.name;
    final TextEditingController amount = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(bctx).viewInsets.bottom,
              left: 16, right: 16, top: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Transfer Antar Dompet',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                      color: Theme.of(bctx).colorScheme.primary)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: from,
                decoration:
                    const InputDecoration(labelText: 'Dari Dompet'),
                items: prov.wallets
                    .map((w) => DropdownMenuItem<String>(
                        value: w.name, child: Text('${w.name} (${Fmt.rp(w.balance)})')))
                    .toList(),
                onChanged: (String? v) => setM(() => from = v ?? from),
              ),
              DropdownButtonFormField<String>(
                value: to,
                decoration:
                    const InputDecoration(labelText: 'Ke Dompet'),
                items: prov.wallets
                    .map((w) => DropdownMenuItem<String>(
                        value: w.name, child: Text(w.name)))
                    .toList(),
                onChanged: (String? v) => setM(() => to = v ?? to),
              ),
              TextField(controller: amount,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Nominal (Rp)')),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final ExpenseProvider p = context.read<ExpenseProvider>();
                  final double a =
                      double.tryParse(amount.text.replaceAll('.', '')) ?? 0;
                  final Wallet? wf = p.walletByName(from);
                  final Wallet? wt = p.walletByName(to);
                  if (wf == null || wt == null) return;
                  final String res = await p.transfer(wf, wt, a,
                      auth: auth, branch: branch);
                  if (bctx.mounted) {
                    Navigator.pop(bctx);
                    if (context.mounted) {
                      showSnack(context,
                          res == 'ok' ? 'Transfer tersimpan' : res,
                          error: res != 'ok');
                    }
                  }
                },
                child: const Text('Transfer'),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
