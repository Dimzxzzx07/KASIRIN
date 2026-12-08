import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/database/database_helper.dart';
import '../core/services/analytics_service.dart';
import '../core/services/sync_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../providers/auth_provider.dart';
import '../providers/branch_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/product_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/common_widgets.dart';
import 'ai/ai_assistant_screen.dart';
import 'customers/customers_screen.dart';
import 'expenses/expenses_screen.dart';
import 'products/products_screen.dart';
import 'pos/pos_screen.dart';
import 'reports/reports_screen.dart';
import 'settings/close_store_screen.dart';
import 'suppliers/suppliers_screen.dart';
import 'transactions/transactions_screen.dart';

/// Tingkat 1 - Command Center: live store monitoring, notifications preview,
/// critical stock, omzet targets, latest transactions and quick actions.
class CommandCenterScreen extends StatefulWidget {
  const CommandCenterScreen({super.key});

  @override
  State<CommandCenterScreen> createState() => _CommandCenterScreenState();
}

class _CommandCenterScreenState extends State<CommandCenterScreen> {
  Map<String, dynamic>? _today;
  Map<String, OmzetTargetInfo> _targets = <String, OmzetTargetInfo>{};
  List<Map<String, dynamic>> _series30 = <Map<String, dynamic>>[];
  bool _online = true;
  int _pendingSync = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final BranchProvider branch = context.read<BranchProvider>();
    final FinanceProvider finance = context.read<FinanceProvider>();
    final Map<String, dynamic> today = await AnalyticsService.todayStats();
    final List<Map<String, dynamic>> series =
        await AnalyticsService.dailySeries(30);
    final List<Map<String, dynamic>> targetRows =
        await DatabaseHelper.instance.query('targets');
    await finance.reload();
    if (!mounted) return;
    setState(() {
      _today = today;
      _series30 = series;
      _targets = <String, OmzetTargetInfo>{
        for (final Map<String, dynamic> r in targetRows)
          (r['period'] ?? 'daily') as String: OmzetTargetInfo(
            period: (r['period'] ?? 'daily') as String,
            amount: ((r['amount'] ?? 0) as num).toDouble(),
          ),
      };
    });
    final bool online = await SyncService.isOnline();
    final int pending = await SyncService.pendingCount();
    if (!mounted) return;
    setState(() {
      _online = online;
      _pendingSync = pending;
    });
    await context.read<NotificationProvider>().refresh();
    await context.read<TransactionProvider>().reload(branchId: branch.activeId);
    await context.read<ExpenseProvider>().reload();
  }

  double _sumLast(int days) {
    final List<Map<String, dynamic>> slice =
        _series30.skip(_series30.length - days).toList();
    return slice.fold<double>(
        0, (double s, Map<String, dynamic> r) => s + (r['omzet'] ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final AuthProvider auth = context.watch<AuthProvider>();
    final ProductProvider products = context.watch<ProductProvider>();
    final NotificationProvider notif = context.watch<NotificationProvider>();
    final TransactionProvider tx = context.watch<TransactionProvider>();
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final bool owner = auth.isOwner;
    final Map<String, dynamic> t = _today ?? <String, dynamic>{};

    final double omzet = ((t['omzet'] ?? 0) as num).toDouble();
    final double profit = ((t['profit'] ?? 0) as num).toDouble();

    return RefreshIndicator(
      onRefresh: _refresh,
      color: c.accentDeep,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 90),
        children: [
          // Header
          Container(
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[c.primary, c.primaryDeep],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Selamat datang, ${auth.currentUserName}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16)),
                          Text(
                              'Mode ${owner ? 'Pemilik' : 'Kasir Sederhana'} - ${Fmt.dateFull(DateTime.now())}',
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 11.5)),
                        ],
                      ),
                    ),
                    Icon(_online ? Icons.wifi : Icons.wifi_off,
                        color: _online
                            ? Colors.greenAccent
                            : Colors.orangeAccent),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Omzet Hari Ini',
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.75),
                                  fontSize: 11)),
                          Text(Fmt.rp(omzet),
                              style: const TextStyle(
                                  color: Color(0xFFFBC02D),
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900)),
                          if (owner)
                            Text('Laba: ${Fmt.rp(profit)}',
                                style: TextStyle(
                                    color: Colors.white.withOpacity(0.75),
                                    fontSize: 11)),
                        ],
                      ),
                    ),
                    Column(
                      children: [
                        Text('${t['count'] ?? 0} transaksi',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 12)),
                        if (owner && ((t['voidCount'] ?? 0) as int) > 0)
                          Text('${t['voidCount']} dibatalkan',
                              style: TextStyle(
                                  color: Colors.white.withOpacity(0.7),
                                  fontSize: 10)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Target progress
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: _targetCard(c, omzet),
          ),

          // Offline / sync banner
          if (!_online || _pendingSync > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: c.cardYellow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border)),
                child: Row(children: [
                  Icon(_online ? Icons.cloud_sync : Icons.cloud_off,
                      size: 18, color: c.accentDeep),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _online
                          ? 'Offline-first: $_pendingSync data menunggu sinkronisasi (Integrasi API > Sinkronkan)'
                          : 'Mode OFFLINE aktif: kasir tetap bisa bertransaksi. Semua data tersimpan lokal SQLite di perangkat.',
                      style: TextStyle(fontSize: 11.5, color: c.text),
                    ),
                  ),
                ]),
              ),
            ),

          // Quick actions
          const SectionHeader(title: 'Aksi Cepat'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: GridView.count(
              crossAxisCount: MediaQuery.of(context).size.width > 800 ? 6 : 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.1,
              mainAxisSpacing: 8,
              children: <Widget>[
                _quick(c, Icons.point_of_sale, 'Kasir', () => _push(const CashierEntry())),
                _quick(c, Icons.qr_code_scanner, 'Scan Produk',
                    () => _push(const CashierEntry(autoScan: true))),
                _quick(c, Icons.inventory_2_outlined, 'Produk',
                    () => _push(const ProductsScreen())),
                if (owner)
                  _quick(c, Icons.person_add_alt_1, 'Pelanggan',
                      () => _push(const CustomersScreen())),
                if (owner)
                  _quick(c, Icons.money_off, 'Pengeluaran',
                      () => _push(const ExpensesScreen())),
                if (owner)
                  _quick(c, Icons.assessment, 'Laporan',
                      () => _push(const ReportsScreen())),
                if (owner)
                  _quick(c, Icons.local_shipping, 'Supplier',
                      () => _push(const SuppliersScreen())),
                if (owner)
                  _quick(c, Icons.auto_awesome, 'AI',
                      () => _push(const AiAssistantScreen())),
              ],
            ),
          ),

          // Notifications preview
          SectionHeader(
              title: 'Notifikasi Penting',
              action: TextButton(
                  onPressed: () =>
                      context.read<NotificationProvider>().markAllRead(),
                  child: const Text('Tandai dibaca'))),
          if (notif.items.where((n) => n.isRead == 0).isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Tidak ada pemberitahuan baru',
                  style: TextStyle(color: c.subtext, fontSize: 12.5)),
            )
          else
            ...notif.items.where((n) => n.isRead == 0).take(3).map(
                  (n) => ListTile(
                    leading: Icon(_notifIcon(n.type), color: c.accentDeep),
                    title: Text(n.title,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700)),
                    subtitle: Text(n.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12)),
                    trailing: Text(Fmt.time(n.dt),
                        style:
                            TextStyle(fontSize: 10.5, color: c.subtext)),
                  ),
                ),

          // Critical stock
          SectionHeader(
              title: 'Stok Kritis',
              action: Text('${products.lowStockCount} item',
                  style: TextStyle(color: c.subtext, fontSize: 12))),
          ...products.lowStockProducts.take(5).map(
                (p) => ListTile(
                  dense: true,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: p.isOut
                            ? c.danger.withOpacity(0.12)
                            : c.accent.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.inventory_2_outlined,
                        size: 18,
                        color: p.isOut ? c.danger : c.accentDeep),
                  ),
                  title: Text(p.name, style: const TextStyle(fontSize: 13.5)),
                  trailing: Text(
                    p.isOut
                        ? 'HABIS'
                        : (p.isCritical
                            ? 'SISA 1!'
                            : 'Sisa ${Fmt.num2(p.stock)}'),
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: p.isOut ? c.danger : c.accentDeep,
                        fontSize: 12),
                  ),
                ),
              ),

          // Latest transactions
          const SectionHeader(title: 'Transaksi Terbaru'),
          ...tx.sales.take(5).map(
                (s) => ListTile(
                  leading: Icon(Icons.receipt_long, color: c.primary),
                  title: Text(s.invoiceNo,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      '${s.cashierName} - ${Fmt.time(s.dt)} - ${s.paymentMethod}',
                      style: const TextStyle(fontSize: 11.5)),
                  trailing: Text(Fmt.rp(s.total),
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: c.text,
                          fontSize: 13)),
                ),
              ),
          const SizedBox(height: 8),
          const Center(child: WatermarkBanner()),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _targetCard(KP c, double todayOmzet) {
    final double daily = _targets['daily']?.amount ?? 0;
    final double weekly = _targets['weekly']?.amount ?? 0;
    final double monthly = _targets['monthly']?.amount ?? 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.cardYellow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Target Omzet',
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 12.5, color: c.text)),
          const SizedBox(height: 8),
          _bar(c, 'Harian', daily, todayOmzet),
          const SizedBox(height: 6),
          _bar(c, 'Mingguan', weekly, _sumLast(7)),
          const SizedBox(height: 6),
          _bar(c, 'Bulanan', monthly, _sumLast(30)),
        ],
      ),
    );
  }

  Widget _bar(KP c, String label, double target, double actual) {
    final double frac = target > 0 ? (actual / target).clamp(0, 1) : 0;
    return Row(
      children: [
        SizedBox(
            width: 62,
            child: Text(label,
                style: TextStyle(fontSize: 10.5, color: c.subtext))),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 8,
              backgroundColor: c.border,
              valueColor: AlwaysStoppedAnimation<Color>(
                  frac >= 1 ? c.success : c.accentDeep),
            ),
          ),
        ),
        SizedBox(
          width: 92,
          child: Text(
            '${(frac * 100).toStringAsFixed(0)}% dari ${Fmt.rpShort(target)}',
            textAlign: TextAlign.right,
            style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: c.text),
          ),
        ),
      ],
    );
  }

  Widget _quick(KP c, IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: c.accentDeep, size: 24),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 10.5,
                    color: c.text,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  IconData _notifIcon(String type) => switch (type) {
        'stock' => Icons.inventory_2_outlined,
        'expiry' => Icons.event_busy,
        'debt' => Icons.account_balance_wallet_outlined,
        'supplier' => Icons.local_shipping_outlined,
        'sync' => Icons.cloud_sync,
        'security' => Icons.security,
        _ => Icons.info_outline,
      };

  void _push(Widget screen) {
    Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (BuildContext cc) => screen));
  }
}

/// Lightweight target info holder.
class OmzetTargetInfo {
  final String period;
  final double amount;
  const OmzetTargetInfo({required this.period, required this.amount});
}
