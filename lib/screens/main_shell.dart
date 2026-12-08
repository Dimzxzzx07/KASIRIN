import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/branch_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/product_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import 'ai/ai_assistant_screen.dart';
import 'backup/backup_screen.dart';
import 'branch/branch_screen.dart';
import 'command_center_screen.dart';
import 'customers/customers_screen.dart';
import 'expenses/expenses_screen.dart';
import 'finance/finance_screen.dart';
import 'global_search_screen.dart';
import 'integrations/integrations_screen.dart';
import 'lock_screen.dart';
import 'notifications_screen.dart';
import 'pos/pos_screen.dart';
import 'print_center/print_center_screen.dart';
import 'products/products_screen.dart';
import 'promo/promo_screen.dart';
import 'reports/reports_screen.dart';
import 'security/security_screen.dart';
import 'settings/close_store_screen.dart';
import 'settings/settings_screen.dart';
import 'stock/stock_screen.dart';
import 'suppliers/suppliers_screen.dart';
import 'transactions/transactions_screen.dart';

/// Tiered navigation shell.
/// Tingkat 1 (Utama): Kasir, Produk, Stok, Transaksi.
/// Tingkat 2 (Tambahan): Pelanggan, Pengeluaran, Laporan, Supplier.
/// Tingkat 3 (Lanjutan): AI, Multi Cabang, Integrasi API, Keamanan, dll.
/// Mode Kasir Sederhana only exposes POS-related actions.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;
  Timer? _notifyTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final AuthProvider auth = context.read<AuthProvider>();
    if (auth.isOwner) {
      _index = 0;
    } else {
      _index = 0; // cashier lands on POS
    }
    _notifyTimer = Timer.periodic(const Duration(seconds: 90), (_) {
      if (!mounted) return;
      final bool sound = context.read<SettingsProvider>().soundAlert;
      context.read<NotificationProvider>().checkAll(sound: sound);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CartProvider>().loadHolds(
          context.read<AuthProvider>().currentUserName);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notifyTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final SettingsProvider settings = context.read<SettingsProvider>();
    if (state == AppLifecycleState.paused && settings.autoLock) {
      context.read<AuthProvider>().lock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.watch<AuthProvider>();
    final BranchProvider branch = context.watch<BranchProvider>();
    final NotificationProvider notif = context.watch<NotificationProvider>();
    final KP c = KP.of(context);
    final bool owner = auth.isOwner;

    final List<_ShellPage> pages = <_ShellPage>[
      _ShellPage(owner
          ? const CommandCenterScreen()
          : const PosScreen(), owner ? 'Command Center' : 'Kasir'),
      const _ShellPage(PosScreen(), 'Kasir'),
      const _ShellPage(ProductsScreen(), 'Produk'),
      if (owner) const _ShellPage(StockScreen(), 'Stok'),
      const _ShellPage(TransactionsScreen(), 'Transaksi'),
    ];

    void go(int i) => setState(() => _index = i);

    final Widget body = IndexedStack(index: _index, children: pages.map((_ShellPage p) => p.screen).toList());

    final List<String> labels = pages.map((_ShellPage p) => p.label).toList();

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => _openSearch(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.primaryDeep.withOpacity(0.25),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.search, size: 18),
                const SizedBox(width: 8),
                Text('Cari produk, pelanggan, invoice...',
                    style: TextStyle(fontSize: 13,
                        color: Theme.of(context).brightness == Brightness.light
                            ? Colors.white70 : c.subtext)),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Pusat Notifikasi',
            onPressed: () => _openNotifications(context),
            icon: Badge(
              isLabelVisible: notif.unread > 0,
              label: Text('${notif.unread > 99 ? '99+' : notif.unread}'),
              child: const Icon(Icons.notifications_none),
            ),
          ),
          IconButton(
            tooltip: 'Ganti Tema',
            onPressed: () async {
              final SettingsProvider s = context.read<SettingsProvider>();
              await context.read<ThemeProvider>()
                  .toggleDark(s);
            },
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
          ),
        ],
      ),
      drawer: _Drawer(onGo: go, currentIndex: _index, pageLabels: labels),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints cons) {
          final bool wide = cons.maxWidth >= 900;
          if (!wide) {
            return body;
          }
          return Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: go,
                extended: cons.maxWidth >= 1200,
                minExtendedWidth: 190,
                destinations: [
                  for (int i = 0; i < pages.length; i++)
                    NavigationRailDestination(
                      icon: Icon(_iconFor(labels[i])),
                      label: Text(labels[i]),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ],
          );
        },
      ),
      bottomNavigationBar: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints cons) {
          if (cons.maxWidth >= 900) {
            return const SizedBox.shrink();
          }
          return NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: go,
            destinations: [
              for (int i = 0; i < pages.length; i++)
                NavigationDestination(
                    icon: Icon(_iconFor(labels[i])), label: labels[i]),
            ],
          );
        },
      ),
      floatingActionButton: _index == 0 && owner
          ? FloatingActionButton.extended(
              onPressed: () => _open(context, const CloseStoreScreen()),
              icon: const Icon(Icons.storefront),
              label: const Text('Tutup Toko'),
            )
          : null,
    );
  }

  IconData _iconFor(String label) => switch (label) {
        'Command Center' => Icons.dashboard,
        'Kasir' => Icons.point_of_sale,
        'Produk' => Icons.inventory_2_outlined,
        'Stok' => Icons.warehouse_outlined,
        'Transaksi' => Icons.receipt_long,
        _ => Icons.circle,
      };

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (BuildContext c) => screen));
  }

  void _openSearch(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (BuildContext c) => const GlobalSearchScreen()));
  }

  void _openNotifications(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (BuildContext c) => const NotificationsScreen()));
  }
}

class _ShellPage {
  final Widget screen;
  final String label;
  const _ShellPage(this.screen, this.label);
}

class _Drawer extends StatelessWidget {
  final void Function(int) onGo;
  final int currentIndex;
  final List<String> pageLabels;
  const _Drawer(
      {required this.onGo, required this.currentIndex, required this.pageLabels});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final AuthProvider auth = context.watch<AuthProvider>();
    final BranchProvider branch = context.watch<BranchProvider>();
    final ExpenseProvider expenses = context.watch<ExpenseProvider>();
    final bool owner = auth.isOwner;

    void push(Widget screen) {
      Navigator.of(context).pop();
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (BuildContext cc) => screen));
    }

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 42, 16, 14),
            color: c.primaryDeep,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Image.asset('assets/images/logo_ambalan.png',
                      width: 40, height: 40),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('KASIRIN',
                          style: TextStyle(
                              color: Color(0xFFFBC02D),
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                              letterSpacing: 2)),
                      Text('v${AppConstants.appVersion}',
                          style: TextStyle(
                              color: Colors.white54, fontSize: 10)),
                    ],
                  ),
                ]),
                const SizedBox(height: 12),
                Text('${auth.currentUserName} (${owner ? 'Pemilik' : 'Kasir'})',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                    '${branch.activeName} - ${expenses.wallets.where((w) => w.isStore).fold<double>(0, (a, w) => a + w.balance) >= 0 ? '' : ''}Toko: ${owner ? 'akses penuh' : 'mode sederhana'}',
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // ---- TINGKAT 1: UTAMA ----
          _section(c, 'Tingkat 1 - Utama'),
          for (int i = 0; i < pageLabels.length; i++)
            ListTile(
              leading: const Icon(Icons.circle, size: 8),
              title: Text(pageLabels[i],
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: i == currentIndex
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: i == currentIndex ? c.primaryDeep : c.text)),
              onTap: () {
                Navigator.of(context).pop();
                onGo(i);
              },
            ),

          // ---- TINGKAT 2: TAMBAHAN ----
          if (owner) ...[
            _section(c, 'Tingkat 2 - Tambahan'),
            ListTile(
                leading: const Icon(Icons.people_outline),
                title: const Text('Pelanggan & Loyalitas'),
                onTap: () => push(const CustomersScreen())),
            ListTile(
                leading: const Icon(Icons.money_off),
                title: const Text('Kasbon Pelanggan'),
                onTap: () => push(const CustomersScreen(initialTab: 1))),
            ListTile(
                leading: const Icon(Icons.savings_outlined),
                title: const Text('Pengeluaran'),
                onTap: () => push(const ExpensesScreen())),
            ListTile(
                leading: const Icon(Icons.assessment_outlined),
                title: const Text('Laporan'),
                onTap: () => push(const ReportsScreen())),
            ListTile(
                leading: const Icon(Icons.local_shipping_outlined),
                title: const Text('Supplier & PO'),
                onTap: () => push(const SuppliersScreen())),
          ],

          // ---- TINGKAT 3: LANJUTAN ----
          _section(c, 'Tingkat 3 - Lanjutan'),
          ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: const Text('Asisten AI (Gemini)'),
              trailing: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(12)),
                child: const Text('PRO',
                    style: TextStyle(fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF3E2723))),
              ),
              onTap: () => push(const AiAssistantScreen())),
          if (owner) ...[
            ListTile(
                leading: const Icon(Icons.storefront),
                title: const Text('Multi Cabang'),
                onTap: () => push(const BranchScreen())),
            ListTile(
                leading: const Icon(Icons.api),
                title: const Text('Integrasi API & Sync'),
                onTap: () => push(const IntegrationsScreen())),
            ListTile(
                leading: const Icon(Icons.security),
                title: const Text('Keamanan & Audit Log'),
                onTap: () => push(const SecurityScreen())),
            ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Keuangan & Buku Besar'),
                onTap: () => push(const FinanceScreen())),
            ListTile(
                leading: const Icon(Icons.local_offer_outlined),
                title: const Text('Promo, Voucher & Kupon'),
                onTap: () => push(const PromoScreen())),
            ListTile(
                leading: const Icon(Icons.print_outlined),
                title: const Text('Print Center'),
                onTap: () => push(const PrintCenterScreen())),
            ListTile(
                leading: const Icon(Icons.backup_outlined),
                title: const Text('Pusat Backup'),
                onTap: () => push(const BackupScreen())),
            ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Pengaturan'),
                onTap: () => push(const SettingsScreen())),
            const Divider(),
            ListTile(
                leading: Icon(Icons.storefront, color: c.danger),
                title: Text('Tutup Toko (Laporan Harian)',
                    style: TextStyle(color: c.danger,
                        fontWeight: FontWeight.w700)),
                onTap: () => push(const CloseStoreScreen())),
          ],
          const Divider(),
          ListTile(
              leading: const Icon(Icons.lock),
              title: const Text('Kunci Aplikasi'),
              onTap: () {
                context.read<AuthProvider>().lock();
                Navigator.of(context).pop();
                Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute<void>(
                        builder: (BuildContext cc) => const LockScreen()),
                    (Route<dynamic> r) => false);
              }),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              '${AppConstants.sponsorName}\n${AppConstants.sponsorBase}',
              style: const TextStyle(fontSize: 10.5, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(KP c, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
        child: Text(title.toUpperCase(),
            style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: c.accentDeep,
                letterSpacing: 1.1)),
      );
}
