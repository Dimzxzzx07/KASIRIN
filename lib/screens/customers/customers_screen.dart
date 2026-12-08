import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/auth_provider.dart';
import '../../providers/branch_provider.dart';
import '../../providers/customer_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 2 - Pelanggan: CRM, loyalty points, purchase history and
/// kasbon (debt) management with installments + overdue reminders.
class CustomersScreen extends StatefulWidget {
  final int initialTab;
  const CustomersScreen({super.key, this.initialTab = 0});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab =
      TabController(length: 2, vsync: this, initialIndex: widget.initialTab);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CustomerProvider>().reload();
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
        title: const Text('Pelanggan & Loyalitas'),
        bottom: TabBar(controller: _tab, tabs: const [
          Tab(text: 'Pelanggan'),
          Tab(text: 'Kasbon / Piutang'),
        ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _tab.index == 0
            ? _addCustomer(context)
            : _addDebt(context),
        icon: const Icon(Icons.add),
        label: Text(_tab.index == 0 ? 'Pelanggan' : 'Kasbon Manual'),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [_CustomersTab(), _DebtsTab()],
      ),
    );
  }

  Future<void> _addCustomer(BuildContext context) async {
    final CustomerProvider prov = context.read<CustomerProvider>();
    final TextEditingController name = TextEditingController();
    final TextEditingController phone = TextEditingController();
    final TextEditingController addr = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => Padding(
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            left: 16, right: 16, top: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pelanggan Baru',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                    color: Theme.of(ctx).colorScheme.primary)),
            const SizedBox(height: 10),
            TextField(controller: name,
                decoration: const InputDecoration(labelText: 'Nama *')),
            TextField(controller: phone,
                decoration: const InputDecoration(labelText: 'Telepon')),
            TextField(controller: addr,
                decoration: const InputDecoration(labelText: 'Alamat')),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                await prov.addCustomer(name.text, phone.text, addr.text);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Simpan'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _addDebt(BuildContext context) async {
    final CustomerProvider prov = context.read<CustomerProvider>();
    final AuthProvider auth = context.read<AuthProvider>();
    final TextEditingController name = TextEditingController();
    final TextEditingController amount = TextEditingController();
    DateTime due = DateTime.now().add(const Duration(days: 14));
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
              Text('Kasbon Manual',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                      color: Theme.of(bctx).colorScheme.primary)),
              const SizedBox(height: 10),
              TextField(controller: name,
                  decoration: const InputDecoration(labelText: 'Nama Penghutang *')),
              TextField(controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Total (Rp) *')),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  final DateTime? d = await showDatePicker(
                    context: bctx,
                    initialDate: due,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (d != null) setM(() => due = d);
                },
                child: Text('Jatuh tempo: ${Fmt.date(due)}'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final double a =
                      double.tryParse(amount.text.replaceAll('.', '')) ?? 0;
                  if (name.text.trim().isEmpty || a <= 0) return;
                  await prov.addDebt(name.text, a, due,
                      userName: auth.currentUserName,
                      branchId: '');
                  if (bctx.mounted) Navigator.pop(bctx);
                },
                child: const Text('Simpan Kasbon'),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomersTab extends StatelessWidget {
  const _CustomersTab();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final CustomerProvider prov = context.watch<CustomerProvider>();

    if (prov.customers.isEmpty) {
      return const EmptyState(
          icon: Icons.people_outline,
          title: 'Belum ada pelanggan',
          subtitle:
              'Pelanggan otomatis dibuat saat kasbon, atau tambahkan manual. Riwayat belanja, frekuensi, akumulasi & poin loyalitas tercatat di sini.');
    }
    return RefreshIndicator(
      onRefresh: () async => prov.reload(),
      child: ListView.builder(
        padding: const EdgeInsets.only(bottom: 80),
        itemCount: prov.customers.length,
        itemBuilder: (BuildContext ctx, int i) {
          final Customer cu = prov.customers[i];
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: c.cardYellow,
                child: Text(cu.name.isNotEmpty ? cu.name[0].toUpperCase() : '?',
                    style: TextStyle(color: c.primaryDeep,
                        fontWeight: FontWeight.w800)),
              ),
              title: Text(cu.name,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                  '${cu.phone.isEmpty ? '-' : cu.phone} - ${cu.purchaseCount}x belanja - ${Fmt.rp(cu.totalSpent)}'),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: c.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('${cu.points} poin',
                        style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF3E2723))),
                  ),
                ],
              ),
              onTap: () => _openDetail(context, cu),
            ),
          );
        },
      ),
    );
  }

  void _openDetail(BuildContext context, Customer cu) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (BuildContext cc) => CustomerDetailScreen(customer: cu)));
  }
}

class _DebtsTab extends StatelessWidget {
  const _DebtsTab();

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final CustomerProvider prov = context.watch<CustomerProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();

    if (prov.debts.isEmpty) {
      return const EmptyState(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Tidak ada kasbon',
          subtitle:
              'Kasbon dibuat saat pembayaran di kasir (wajib nama penghutang) atau manual. Cicilan & pengingat jatuh tempo otomatis tersedia.');
    }
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Total Piutang Aktif',
                value: Fmt.rp(prov.totalOutstanding),
                icon: Icons.account_balance_wallet_outlined,
                color: c.info,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: 'Lewat Tempo',
                value: '${prov.overdueCount}',
                icon: Icons.alarm,
                color: c.danger,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...prov.debts.map((Debt d) {
          final Color col = d.status == 'settled'
              ? c.success
              : (d.isOverdue ? c.danger : c.accentDeep);
          return Card(
            child: ListTile(
              leading: Icon(
                  d.status == 'settled'
                      ? Icons.check_circle
                      : Icons.account_balance_wallet_outlined,
                  color: col),
              title: Text(d.customerName,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'Total ${Fmt.rp(d.totalAmount)} - dibayar ${Fmt.rp(d.paidAmount)} - sisa ${Fmt.rp(d.remaining)}'),
                  if (d.dueDate.isNotEmpty)
                    Text('Tempo: ${Fmt.date(Fmt.parseDate(d.dueDate))} (${Fmt.daysLeft(Fmt.parseDate(d.dueDate))})',
                        style: TextStyle(
                            fontSize: 11,
                            color: d.isOverdue ? c.danger : c.subtext,
                            fontWeight:
                                d.isOverdue ? FontWeight.w700 : FontWeight.w400)),
                ],
              ),
              trailing: StatusChip(
                label: d.status == 'settled'
                    ? 'LUNAS'
                    : (d.isOverdue ? 'OVERDUE' : 'TEMPO'),
                color: col,
              ),
              onTap: () => _payDialog(context, d, prov, auth),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _payDialog(BuildContext context, Debt d,
      CustomerProvider prov, AuthProvider auth) async {
    final TextEditingController amount =
        TextEditingController(text: d.remaining.round().toString());
    String method = 'Tunai';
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
              Text('Cicilan Kasbon - ${d.customerName}',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                      color: Theme.of(bctx).colorScheme.primary)),
              Text('Sisa tagihan: ${Fmt.rp(d.remaining)}',
                  style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Nominal cicilan (Rp)'),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(value: 'Tunai', label: Text('Tunai')),
                  ButtonSegment<String>(value: 'QRIS', label: Text('QRIS')),
                ],
                selected: <String>{method},
                onSelectionChanged: (Set<String> s) =>
                    setM(() => method = s.first),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final double a =
                      double.tryParse(amount.text.replaceAll('.', '')) ?? 0;
                  final String res = await prov.payDebt(d, a, method,
                      auth: auth,
                      branch: context.read<BranchProvider>());
                  if (bctx.mounted) {
                    Navigator.pop(bctx);
                    if (context.mounted) {
                      showSnack(context,
                          res == 'ok' ? 'Cicilan tersimpan' : res,
                          error: res != 'ok');
                    }
                  }
                },
                child: const Text('Bayar Cicilan'),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class CustomerDetailScreen extends StatelessWidget {
  final Customer customer;
  const CustomerDetailScreen({super.key, required this.customer});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final CustomerProvider prov = context.watch<CustomerProvider>();
    final Customer cu = prov.byId(customer.id) ?? customer;

    return Scaffold(
      appBar: AppBar(title: Text(cu.name)),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Poin Loyalitas',
                  value: '${cu.points}',
                  icon: Icons.stars,
                  color: c.accentDeep,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  label: 'Total Belanja',
                  value: Fmt.rp(cu.totalSpent),
                  icon: Icons.shopping_bag_outlined,
                  color: c.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Frekuensi Belanja',
                  value: '${cu.purchaseCount}x',
                  icon: Icons.event_repeat,
                  color: c.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatCard(
                  label: 'Terakhir Belanja',
                  value: cu.lastPurchaseAt.isEmpty
                      ? '-'
                      : Fmt.date(Fmt.parseDate(cu.lastPurchaseAt)),
                  icon: Icons.history,
                  color: c.info,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FutureBuilder<String>(
            future: prov.preferencesOf(cu),
            builder: (BuildContext ctx, AsyncSnapshot<String> snap) {
              final String prefs = snap.data ?? '';
              if (prefs.isEmpty) return const SizedBox.shrink();
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: c.cardYellow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border)),
                child: Text('Preferensi produk: $prefs',
                    style: TextStyle(fontSize: 12, color: c.text)),
              );
            },
          ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'Riwayat Pembelian'),
          FutureBuilder<List<Sale>>(
            future: prov.purchaseHistory(cu),
            builder: (BuildContext ctx, AsyncSnapshot<List<Sale>> snap) {
              final List<Sale> sales = snap.data ?? const <Sale>[];
              if (sales.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Belum ada riwayat pembelian',
                      style: TextStyle(color: c.subtext, fontSize: 12.5)),
                );
              }
              return Column(
                children: sales
                    .map((Sale s) => ListTile(
                          dense: true,
                          leading: Icon(Icons.receipt_long,
                              size: 20, color: c.primary),
                          title: Text(s.invoiceNo,
                              style: const TextStyle(fontSize: 13)),
                          subtitle: Text(
                              '${Fmt.dateTime(s.dt)} - ${s.paymentMethod}',
                              style: const TextStyle(fontSize: 11)),
                          trailing: Text(Fmt.rp(s.total),
                              style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5, color: c.text)),
                        ))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
