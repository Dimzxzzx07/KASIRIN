import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../lock_screen.dart' show PatternPainter;
import '../../core/models/models.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../providers/audit_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common_widgets.dart';

/// Tingkat 3 - Keamanan: PIN/pattern/biometric settings, user management,
/// auto-lock and the full audit log viewer.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);
  bool _bioSupported = false;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuditProvider>().reload();
    });
  }

  Future<void> _checkBiometric() async {
    final bool ok = await AuthService.deviceSupportsBiometric();
    if (!mounted) return;
    setState(() => _bioSupported = ok);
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
        title: const Text('Keamanan & Audit Log'),
        bottom: TabBar(controller: _tab, tabs: const [
          Tab(text: 'Keamanan'),
          Tab(text: 'Audit Log'),
        ]),
      ),
      body: TabBarView(controller: _tab, children: [
        _SecurityTab(bioSupported: _bioSupported),
        const _AuditTab(),
      ]),
    );
  }
}

class _SecurityTab extends StatefulWidget {
  final bool bioSupported;
  const _SecurityTab({required this.bioSupported});

  @override
  State<_SecurityTab> createState() => _SecurityTabState();
}

class _SecurityTabState extends State<_SecurityTab> {
  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final AuthProvider auth = context.watch<AuthProvider>();
    final AppUser? user = auth.selectedUser;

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
            'Akun aktif: ${user?.name ?? '-'} (${auth.isOwner ? 'Pemilik' : 'Kasir'}). Perubahan kredensial tercatat di audit log.',
            style: TextStyle(fontSize: 11.5, color: c.text, height: 1.4),
          ),
        ),
        const SizedBox(height: 14),
        const SectionHeader(title: 'Ganti PIN'),
        OutlinedButton.icon(
          onPressed: () => _changePin(context, auth),
          icon: const Icon(Icons.dialpad),
          label: const Text('Ubah PIN Angka'),
        ),
        const SizedBox(height: 10),
        const SectionHeader(title: 'Ganti Pola'),
        OutlinedButton.icon(
          onPressed: () => _changePattern(context, auth),
          icon: const Icon(Icons.gesture),
          label: const Text('Ubah Pola 3x3'),
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          title: const Text('Biometrik (sidik jari / Face ID)'),
          subtitle: Text(widget.bioSupported
              ? 'Perangkat mendukung biometrik. Fallback otomatis ke PIN/pola.'
              : 'Perangkat tidak mendukung biometrik (atau platform desktop).'),
          value: widget.bioSupported && (user?.biometricEnabled == 1),
          onChanged: widget.bioSupported
              ? (bool v) => auth.setBiometric(v)
              : null,
        ),
        const Divider(height: 26),
        const SectionHeader(title: 'Pengguna Aplikasi'),
        ...auth.users.map((AppUser u) => ListTile(
              leading: Icon(
                  u.role == AppConstants.roleOwner
                      ? Icons.manage_accounts
                      : Icons.point_of_sale,
                  color: c.primary),
              title: Text(u.name),
              subtitle: Text(
                  'Mode ${u.role == AppConstants.roleOwner ? 'Pemilik' : 'Kasir Sederhana'}'),
              trailing: (auth.isOwner &&
                      u.id != auth.selectedUser?.id &&
                      !(u.role == AppConstants.roleOwner &&
                          auth.users
                                  .where((AppUser x) =>
                                      x.role == AppConstants.roleOwner)
                                  .length <=
                              1))
                  ? IconButton(
                      icon: Icon(Icons.delete_outline,
                          color: c.danger, size: 20),
                      onPressed: () async {
                        if (await confirmDialog(
                            context, 'Hapus Pengguna',
                            'Hapus akun ${u.name}?')) {
                          await auth.deleteUser(u.id);
                        }
                      })
                  : null,
            )),
        if (auth.isOwner)
          OutlinedButton.icon(
            onPressed: () => _addUser(context, auth),
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Tambah Pengguna (Kasir/Pemilik)'),
          ),
      ],
    );
  }

  Future<void> _changePin(BuildContext context, AuthProvider auth) async {
    final TextEditingController oldP = TextEditingController();
    final TextEditingController newP = TextEditingController();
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
            Text('Ganti PIN',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                    color: Theme.of(ctx).colorScheme.primary)),
            const SizedBox(height: 10),
            TextField(controller: oldP,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'PIN lama')),
            TextField(controller: newP,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'PIN baru (6 digit)')),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                final bool ok = await auth.unlockWithPin(oldP.text);
                if (!ok) {
                  if (ctx.mounted) {
                    showSnack(ctx, 'PIN lama salah', error: true);
                  }
                  return;
                }
                if (newP.text.length < 6) {
                  if (ctx.mounted) {
                    showSnack(ctx, 'PIN baru minimal 6 digit', error: true);
                  }
                  return;
                }
                auth.lock();
                await auth.unlockWithPin(oldP.text);
                await auth.changePin(newP.text);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  showSnack(ctx, 'PIN diperbarui');
                }
              },
              child: const Text('Simpan PIN'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _changePattern(BuildContext context, AuthProvider auth) async {
    List<int> pattern = <int>[];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bctx, void Function(void Function()) setM) =>
            Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Gambar Pola Baru (min. 4 titik)',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                      color: Theme.of(bctx).colorScheme.primary)),
              const SizedBox(height: 12),
              SizedBox(
                width: 220,
                height: 220,
                child: GestureDetector(
                  onTapUp: (TapUpDetails d) =>
                      setM(() => _addPoint(d.localPosition, pattern)),
                  onPanUpdate: (DragUpdateDetails d) =>
                      setM(() => _addPoint(d.localPosition, pattern)),
                  child: CustomPaint(
                    painter: PatternPainter(pattern: pattern),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                      onPressed: () =>
                          setM(() => pattern = <int>[]),
                      child: const Text('Reset')),
                  FilledButton(
                    onPressed: () async {
                      if (pattern.length < 4) {
                        showSnack(bctx, 'Minimal 4 titik', error: true);
                        return;
                      }
                      await auth.changePattern(pattern);
                      if (bctx.mounted) Navigator.pop(bctx);
                    },
                    child: const Text('Simpan Pola'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _addPoint(Offset pos, List<int> pattern) {
    final int col = (pos.dx ~/ 73).clamp(0, 2);
    final int row = (pos.dy ~/ 73).clamp(0, 2);
    final int idx = row * 3 + col;
    if (!pattern.contains(idx)) pattern.add(idx);
  }

  Future<void> _addUser(BuildContext context, AuthProvider auth) async {
    final TextEditingController name = TextEditingController();
    final TextEditingController pin = TextEditingController();
    String role = AppConstants.roleCashier;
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
              Text('Tambah Pengguna',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15,
                      color: Theme.of(bctx).colorScheme.primary)),
              const SizedBox(height: 10),
              TextField(controller: name,
                  decoration:
                      const InputDecoration(labelText: 'Nama *')),
              TextField(controller: pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'PIN (6 digit) *')),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(
                      value: AppConstants.roleCashier,
                      label: Text('Kasir')),
                  ButtonSegment<String>(
                      value: AppConstants.roleOwner,
                      label: Text('Pemilik')),
                ],
                selected: <String>{role},
                onSelectionChanged: (Set<String> s) =>
                    setM(() => role = s.first),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  if (name.text.trim().isEmpty || pin.text.length < 6) {
                    showSnack(bctx, 'Nama & PIN 6 digit wajib', error: true);
                    return;
                  }
                  await auth.addUser(name.text.trim(), role, pin.text);
                  if (bctx.mounted) Navigator.pop(bctx);
                },
                child: const Text('Simpan Pengguna'),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuditTab extends StatefulWidget {
  const _AuditTab();

  @override
  State<_AuditTab> createState() => _AuditTabState();
}

class _AuditTabState extends State<_AuditTab> {
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuditProvider>().reload();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final AuditProvider prov = context.watch<AuditProvider>();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (String v) {
                    prov.setSearch(v);
                    prov.reload();
                  },
                  decoration: const InputDecoration(
                      hintText: 'Cari aktivitas...',
                      prefixIcon: Icon(Icons.search)),
                ),
              ),
              const SizedBox(width: 8),
              FutureBuilder<List<String>>(
                future: prov.userNames(),
                builder: (BuildContext ctx,
                    AsyncSnapshot<List<String>> snap) {
                  final List<String> users = snap.data ?? const <String>['Semua'];
                  return DropdownButton<String>(
                    value: users.contains(prov.user)
                        ? prov.user
                        : 'Semua',
                    underline: const SizedBox.shrink(),
                    items: users
                        .map((String u) => DropdownMenuItem<String>(
                            value: u, child: Text(u, style: const TextStyle(fontSize: 12))))
                        .toList(),
                    onChanged: (String? v) {
                      prov.setUser(v ?? 'Semua');
                      prov.reload();
                    },
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: prov.logs.isEmpty
              ? const EmptyState(
                  icon: Icons.fact_check_outlined,
                  title: 'Belum ada aktivitas tercatat',
                  subtitle:
                      'Setiap transaksi, perubahan stok/harga/pengaturan tercatat lengkap dengan pengguna, tanggal, dan jam.')
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: prov.logs.length,
                  itemBuilder: (BuildContext ctx, int i) {
                    final AuditLog log = prov.logs[i];
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.border)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(_icon(log.action),
                              size: 16, color: c.accentDeep),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${log.action} - ${log.userName}',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: c.text)),
                                Text(log.detail,
                                    style: TextStyle(
                                        fontSize: 11.5, color: c.subtext)),
                                Text(Fmt.dateTime(Fmt.parseDate(log.createdAt)),
                                    style: TextStyle(
                                        fontSize: 10, color: c.subtext)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  IconData _icon(String action) => switch (action) {
        'SALE' => Icons.point_of_sale,
        'SALE_VOID' => Icons.cancel_outlined,
        'UNLOCK' => Icons.lock_open,
        'UNLOCK_FAILED' => Icons.warning_amber,
        'PRICE_CHANGE' => Icons.sell,
        'STOCK_ADJUST' => Icons.inventory,
        'PRODUCT_ADD' || 'PRODUCT_EDIT' || 'PRODUCT_DELETE' => Icons.inventory_2,
        'EXPENSE_ADD' || 'EXPENSE_DELETE' => Icons.money_off,
        'DEBT_PAY' => Icons.account_balance_wallet,
        'PO_CREATE' || 'PO_ORDER' || 'PO_RECEIVE' || 'PO_PAY' => Icons.local_shipping,
        'REPORT_DAILY' => Icons.assessment,
        _ => Icons.info_outline,
      };
}
