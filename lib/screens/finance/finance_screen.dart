import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/analytics_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/branch_provider.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 3 - Keuangan: Buku Besar Otomatis, Rekonsiliasi Kas,
/// pemisahan uang pribadi vs toko, Target Omzet.
class FinanceScreen extends StatefulWidget {
  const FinanceScreen({super.key});

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 4, vsync: this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FinanceProvider>().reload();
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Keuangan'),
        bottom: const TabBar(isScrollable: true, tabs: [
          Tab(text: 'Buku Besar'),
          Tab(text: 'Rekonsiliasi Kas'),
          Tab(text: 'Dompet Toko/Pribadi'),
          Tab(text: 'Target Omzet'),
        ]),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _LedgerTab(),
          _ReconTab(),
          _WalletTab(),
          _TargetTab(),
        ],
      ),
    );
  }
}

class _LedgerTab extends StatelessWidget {
  const _LedgerTab();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final FinanceProvider fin = context.watch<FinanceProvider>();
    final Map<String, double> balances = fin.accountBalances();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        const SectionHeader(title: 'Saldo per Akun'),
        ...balances.entries.map((MapEntry<String, double> e) => ListTile(
              dense: true,
              leading: Icon(Icons.account_balance_outlined,
                  size: 20, color: c.primary),
              title: Text(e.key,
                  style: const TextStyle(fontSize: 13,
                      fontWeight: FontWeight.w700)),
              trailing: Text(Fmt.rp(e.value),
                  style: TextStyle(fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: e.value >= 0 ? c.success : c.danger)),
            )),
        const SizedBox(height: 8),
        const SectionHeader(title: 'Jurnal (300 terakhir)'),
        ...fin.entries.map((e) => Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.border)),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${e.date} - ${e.description}',
                            style: TextStyle(fontSize: 11.5,
                                fontWeight: FontWeight.w700, color: c.text)),
                        Text(e.account,
                            style: TextStyle(
                                fontSize: 10.5, color: c.subtext)),
                      ],
                    ),
                  ),
                  if (e.debit > 0)
                    Text('D: ${Fmt.rp(e.debit)}',
                        style: TextStyle(fontSize: 11.5,
                            fontWeight: FontWeight.w700, color: c.success)),
                  if (e.credit > 0)
                    Text('K: ${Fmt.rp(e.credit)}',
                        style: TextStyle(fontSize: 11.5,
                            fontWeight: FontWeight.w700, color: c.danger)),
                ],
              ),
            )),
        if (fin.entries.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
                icon: Icons.menu_book_outlined,
                title: 'Buku besar masih kosong',
                subtitle:
                    'Setiap transaksi, pengeluaran, kasbon, PO dan rekonsiliasi otomatis tercatat double-entry di sini.'),
          ),
      ],
    );
  }
}

class _ReconTab extends StatefulWidget {
  const _ReconTab();

  @override
  State<_ReconTab> createState() => _ReconTabState();
}

class _ReconTabState extends State<_ReconTab> {
  final TextEditingController _physical = TextEditingController();
  final TextEditingController _note = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final FinanceProvider fin = context.watch<FinanceProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();
    final BranchProvider branch = context.watch<BranchProvider>();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        StatCard(
          label: 'Saldo Kas Sistem (buku besar)',
          value: Fmt.rp(fin.systemCash),
          icon: Icons.savings_outlined,
          color: c.primary,
          sub: 'Dihitung otomatis dari seluruh kas masuk - kas keluar',
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _physical,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
              labelText: 'Uang tunai fisik di kasir/drawer (Rp)'),
        ),
        TextField(
          controller: _note,
          decoration: const InputDecoration(
              labelText: 'Catatan (mis. ada bon manual Rp20.000)'),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () async {
            final double phys =
                double.tryParse(_physical.text.replaceAll('.', '')) ?? 0;
            final String res = await fin.reconcile(phys, _note.text,
                auth: auth, branch: branch);
            _physical.clear();
            _note.clear();
            if (mounted) showSnack(context, res);
          },
          icon: const Icon(Icons.balance),
          label: const Text('Cocokkan Kas Sekarang'),
        ),
        const SizedBox(height: 14),
        const SectionHeader(title: 'Riwayat Rekonsiliasi'),
        ...fin.recons.map((r) => ListTile(
              dense: true,
              leading: Icon(
                  r.difference == 0
                      ? Icons.check_circle
                      : Icons.warning_amber,
                  size: 20,
                  color: r.difference == 0 ? c.success : c.danger),
              title: Text('${r.date} - fisik ${Fmt.rp(r.physicalCash)}',
                  style: const TextStyle(fontSize: 12.5,
                      fontWeight: FontWeight.w700)),
              subtitle: Text(
                  'Sistem ${Fmt.rp(r.systemCash)} - ${r.userName}${r.note.isEmpty ? '' : ' - ${r.note}'}',
                  style: const TextStyle(fontSize: 11)),
              trailing: Text(Fmt.rp(r.difference),
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: r.difference == 0 ? c.success : c.danger)),
            )),
        if (fin.recons.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Belum ada rekonsiliasi',
                style: TextStyle(fontSize: 12, color: c.subtext)),
          ),
      ],
    );
  }
}

class _WalletTab extends StatelessWidget {
  const _WalletTab();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final FinanceProvider fin = context.watch<FinanceProvider>();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: c.cardYellow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.border)),
          child: Text(
            'Pemisahan Uang Pribadi dan Toko: kas operasional toko dipisahkan dari dompet pribadi pemilik agar tidak tercampur. Transfer antar dompet tercatat di buku besar.',
            style: TextStyle(fontSize: 11.5, color: c.text, height: 1.4),
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: fin.walletSummary(),
          builder: (BuildContext ctx, AsyncSnapshot<List<Map<String, dynamic>>> snap) {
            final List<Map<String, dynamic>> wallets = snap.data ?? const <Map<String, dynamic>>[];
            return Column(
              children: wallets.map((Map<String, dynamic> w) => ListTile(
                leading: Icon(
                    (w['type'] ?? '') == 'store'
                        ? Icons.storefront
                        : Icons.person_outline,
                    color: (w['type'] ?? '') == 'store'
                        ? c.primary
                        : c.info),
                title: Text((w['name'] ?? '') as String),
                subtitle: Text((w['type'] ?? '') == 'store'
                    ? 'Kas operasional toko'
                    : 'Uang pribadi pemilik'),
                trailing: Text(Fmt.rp((w['balance'] ?? 0) as num),
                    style: TextStyle(fontWeight: FontWeight.w800,
                        fontSize: 14, color: c.text)),
              )).toList(),
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
            'Untuk transfer uang antar dompet, gunakan menu Pengeluaran > Transfer Antar Dompet.',
            style: TextStyle(fontSize: 11.5, color: c.subtext)),
      ],
    );
  }
}

class _TargetTab extends StatelessWidget {
  const _TargetTab();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final FinanceProvider fin = context.watch<FinanceProvider>();

    Future<void> edit(String period, double current) async {
      final TextEditingController ctrl =
          TextEditingController(text: current.round().toString());
      await showDialog<void>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          title: Text('Target Omzet ${period.toUpperCase()}'),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(prefixText: 'Rp '),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Batal')),
            ElevatedButton(
              onPressed: () async {
                final double v =
                    double.tryParse(ctrl.text.replaceAll('.', '')) ?? 0;
                await fin.setTarget(period, v);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        ...<List<String>>[
          <String>['daily', 'Harian'],
          <String>['weekly', 'Mingguan'],
          <String>['monthly', 'Bulanan'],
        ].map((List<String> p) {
          final dynamic t = fin.targetFor(p[0]);
          final double amount = t == null ? 0 : (t as dynamic).amount as double;
          return Card(
            child: ListTile(
              leading:
                  Icon(Icons.flag_outlined, color: c.accentDeep),
              title: Text('Target ${p[1]}',
                  style: TextStyle(fontWeight: FontWeight.w700,
                      fontSize: 13.5, color: c.text)),
              subtitle: Text(amount > 0
                  ? Fmt.rp(amount)
                  : 'Belum diatur'),
              trailing: OutlinedButton(
                onPressed: () => edit(p[0], amount),
                child: const Text('Ubah')),
            ),
          );
        }),
        const SizedBox(height: 8),
        Text(
          'Progress pencapaian target tampil di Command Center dengan indikator persentase (harian, mingguan, bulanan).',
          style: TextStyle(fontSize: 11.5, color: c.subtext, height: 1.4),
        ),
      ],
    );
  }
}
