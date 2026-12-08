import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../services/global_search.dart';
import '../../services/sound_service.dart';
import '../../widgets/common.dart';
import '../lock/lock_screen.dart';
import '../menu/level_menu.dart';
import '../pos/pos_screen.dart';
import '../reports/closing_screen.dart';
import '../settings/settings_hub_screen.dart';
import '../transactions/transactions_screen.dart';

/// Bottom navigation shell. Role (owner / kasir) is applied here.
class HomeShell extends StatefulWidget {
  final String initialRole;
  const HomeShell({super.key, this.initialRole = 'owner'});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      context.read<AppState>().setRole(widget.initialRole);
      await _refreshNotifs();
    });
  }

  Future<void> _refreshNotifs() async {
    final n = await R.i.unreadCount();
    if (!mounted) return;
    context.read<AppState>().setUnread(n);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const CommandCenter(),
      const LevelMenuScreen(),
      const SizedBox.shrink(), // center FAB slot
      const TransactionsScreen(embedded: true),
      const SettingsHubScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      floatingActionButton: FloatingActionButton.extended(
              heroTag: 'pos',
              onPressed: () => Navigator.pushNamed(context, '/pos'),
              icon: const Icon(Icons.point_of_sale),
              label: const Text('Kasir'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) async {
          if (i == 2) {
            Navigator.pushNamed(context, '/pos');
            return;
          }
          setState(() => _tab = i);
          if (i == 0) await _refreshNotifs();
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'Menu'),
          NavigationDestination(icon: Icon(Icons.point_of_sale_outlined), selectedIcon: Icon(Icons.point_of_sale), label: 'Kasir'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Transaksi'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Setelan'),
        ],
      ),
    );
  }
}

/// Command Center: real-time monitoring, global search, notification center,
/// dark mode toggle and quick actions.
class CommandCenter extends StatefulWidget {
  const CommandCenter({super.key});
  @override
  State<CommandCenter> createState() => _CommandCenterState();
}

class _CommandCenterState extends State<CommandCenter> {
  Map<String, double> _today = {};
  Map<String, double>? _month;
  double _kasbonOpen = 0;
  StoreModel? _store;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final today = dateKey(DateTime.now());
    final n0 = DateTime.now();
    final monthStart = dateKey(DateTime(n0.year, n0.month, 1));
    final t = await R.i.statsRange(today, today);
    final m = await R.i.statsRange(monthStart, today);
    final ks = await R.i.kasbonList(status: 'open');
    final st = await R.i.activeStore();
    if (!mounted) return;
    setState(() {
      _today = t;
      _month = m;
      _kasbonOpen = ks.fold<double>(0, (s, k) => s + k.remaining);
      _store = st;
    });
  }

  DateTime get now => DateTime.now();

  Future<void> _openSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) return;
    final res = await GlobalSearch.search(q);
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            Text('Hasil untuk "$q"', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            if ((res['products'] as List).isEmpty &&
                (res['customers'] as List).isEmpty &&
                (res['invoices'] as List).isEmpty &&
                (res['suppliers'] as List).isEmpty)
              const EmptyState(icon: Icons.search_off, title: 'Tidak ada hasil'),
            _group('Produk', res['products'] as List, (p) {
              final pr = p as Product;
              return ListTile(leading: const Icon(Icons.inventory_2_outlined), title: Text(pr.name), subtitle: Text('${rp(pr.sellPrice)} - stok ${pr.stock} ${pr.unit}'), onTap: () => Navigator.pop(ctx));
            }),
            _group('Pelanggan', res['customers'] as List, (c) {
              final cu = c as Customer;
              return ListTile(leading: const Icon(Icons.person_outline), title: Text(cu.name), subtitle: Text('${rp(cu.totalSpent)} - ${cu.points} poin'), onTap: () => Navigator.pop(ctx));
            }),
            _group('Invoice / Transaksi', res['invoices'] as List, (t) {
              final tx = t as Txn;
              return ListTile(leading: const Icon(Icons.receipt_long), title: Text(tx.invoiceNo), subtitle: Text('${rp(tx.total)} - ${tx.paymentType} - ${fmtDate(DateTime.parse(tx.createdAt))}'), onTap: () => Navigator.pop(ctx));
            }),
            _group('Supplier', res['suppliers'] as List, (s) {
              final m = s as Map<String, dynamic>;
              return ListTile(leading: const Icon(Icons.local_shipping_outlined), title: Text('${m['name']}'), subtitle: Text('Term ${m['term_days']} hari'), onTap: () => Navigator.pop(ctx));
            }),
          ],
        ),
      ),
    );
  }

  Widget _group(String title, List items, Widget Function(dynamic) builder) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
      ),
      ...items.take(6).map(builder),
    ]);
  }

  Future<void> _openNotifs() async {
    final list = await R.i.notifList();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .65,
        builder: (ctx, scroll) => Column(children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              const Text('Notifikasi', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const Spacer(),
              TextButton(onPressed: () async {
                await R.i.markAllRead();
                Navigator.pop(ctx);
                if (context.mounted) context.read<AppState>().setUnread(0);
              }, child: const Text('Tandai semua dibaca')),
            ]),
          ),
          Expanded(
            child: list.isEmpty
                ? const EmptyState(icon: Icons.notifications_none, title: 'Belum ada notifikasi')
                : ListView.builder(
                    controller: scroll,
                    itemCount: list.length,
                    itemBuilder: (ctx, i) {
                      final n = list[i];
                      return ListTile(
                        leading: Icon(switch (n.type) {
                          'low_stock' => Icons.inventory_2_outlined,
                          'kasbon' => Icons.credit_score,
                          'expiry' => Icons.event_busy,
                          'supplier_debt' => Icons.local_shipping,
                          'security' => Icons.security,
                          _ => Icons.notifications_none,
                        }),
                        title: Text(n.title, style: TextStyle(fontWeight: n.isRead == 0 ? FontWeight.w700 : FontWeight.w400)),
                        subtitle: Text('${n.body}\n${fmtDateTime(DateTime.parse(n.createdAt))}', style: const TextStyle(fontSize: 11.5)),
                        isThreeLine: true,
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
    final n = await R.i.unreadCount();
    if (mounted) context.read<AppState>().setUnread(n);
  }

  void _cycleTheme() {
    final state = context.read<AppState>();
    final next = switch (state.themeMode) {
      'system' => 'light',
      'light' => 'dark',
      _ => 'system',
    };
    state.setThemeMode(next);
    R.i.setSetting(SK.themeMode, next);
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isOwner = appState.isOwner;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_store?.name ?? 'KASIRIN', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          Text('${appState.isOwner ? 'Pemilik' : 'Kasir'} - ${dayName(now)}, ${fmtDate(now)}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400)),
        ]),
        actions: [
          IconButton(onPressed: _cycleTheme, icon: Icon(appState.themeMode == 'dark' ? Icons.dark_mode : appState.themeMode == 'light' ? Icons.light_mode : Icons.brightness_auto)),
          Stack(children: [
            IconButton(onPressed: _openNotifs, icon: const Icon(Icons.notifications_outlined)),
            if (appState.unreadNotifs > 0)
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(color: Color(0xFFC62828), shape: BoxShape.circle),
                  child: Text('${appState.unreadNotifs}', style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
          ]),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            TextField(
              controller: _searchCtrl,
              onSubmitted: (_) => _openSearch(),
              decoration: InputDecoration(
                hintText: 'Cari produk, pelanggan, invoice, supplier...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(onPressed: _openSearch, icon: const Icon(Icons.arrow_forward)),
              ),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                StatCard(icon: Icons.payments_outlined, label: 'Penjualan Hari Ini', value: rp(_today['revenue'] ?? 0), onTap: () => Navigator.pushNamed(context, '/reports')),
                StatCard(icon: Icons.receipt_long_outlined, label: 'Transaksi Hari Ini', value: '${(_today['count'] ?? 0).toInt()} trx', onTap: () => Navigator.pushNamed(context, '/transactions')),
                if (isOwner)
                  StatCard(icon: Icons.trending_up, label: 'Laba Hari Ini', value: rp(_today['profit'] ?? 0), color: const Color(0xFF2E7D32), onTap: () => Navigator.pushNamed(context, '/reports'))
                else
                  StatCard(icon: Icons.credit_score, label: 'Kasbon Belum Lunas', value: rp(_kasbonOpen), color: const Color(0xFFC62828)),
                if (isOwner)
                  StatCard(icon: Icons.account_balance_wallet_outlined, label: 'Omzet Bulan Ini', value: rp(_month?['revenue'] ?? 0), onTap: () => Navigator.pushNamed(context, '/reports'))
                else
                  StatCard(icon: Icons.point_of_sale_outlined, label: 'Buka Kasir', value: 'Mulai', onTap: () => Navigator.pushNamed(context, '/pos')),
              ],
            ),
            SectionTitle('Aksi Cepat'),
            Row(
              children: [
                _quick(context, Icons.point_of_sale, 'Kasir', '/pos'),
                _quick(context, Icons.inventory_2_outlined, 'Produk', '/products'),
                _quick(context, Icons.assignment_outlined, 'Stok', '/inventory'),
                _quick(context, Icons.psychology_outlined, 'AI', '/ai'),
              ],
            ),
            Row(
              children: [
                _quick(context, Icons.bar_chart, 'Laporan', '/reports'),
                _quick(context, Icons.people_outline, 'Pelanggan', '/customers'),
                _quick(context, Icons.local_shipping_outlined, 'Supplier', '/suppliers'),
                _quick(context, Icons.lock_outline, 'Tutup Buku', '', custom: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClosingScreen()))),
              ],
            ),
            const SizedBox(height: 8),
            if (isOwner)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.lock_clock),
                  title: const Text('Kunci Aplikasi Sekarang'),
                  subtitle: const Text('Masuk kembali butuh PIN/pola/biometrik (jika aktif)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LockScreen()), (r) => false),
                ),
              ),
            const SizedBox(height: 8),
            const SponsorFooter(),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget _quick(BuildContext ctx, IconData icon, String label, String route, {VoidCallback? custom}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: InkWell(
          onTap: custom ?? () => Navigator.pushNamed(ctx, route),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: Theme.of(ctx).brightness == Brightness.dark ? const Color(0xFF332622) : const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(children: [
              Icon(icon, size: 26, color: Theme.of(ctx).colorScheme.primary),
              const SizedBox(height: 6),
              Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }
}
