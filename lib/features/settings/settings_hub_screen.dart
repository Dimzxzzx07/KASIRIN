import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/app_state.dart';
import '../../core/constants.dart';
import '../../data/models.dart';
import '../../data/repo.dart';
import '../../widgets/common.dart';
import '../lock/lock_screen.dart';
import '../pos/promo_screen.dart';

/// Settings hub: theme, tax, targets, alert sound, receipt info and
/// entries to security / printer / backup / AI / QRIS / stores / about.
class SettingsHubScreen extends StatefulWidget {
  const SettingsHubScreen({super.key});
  @override
  State<SettingsHubScreen> createState() => _SettingsHubScreenState();
}

class _SettingsHubScreenState extends State<SettingsHubScreen> {
  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text('Mode: ${appState.isOwner ? 'Pemilik (akses penuh)' : 'Kasir (terbatas)'}'),
              subtitle: const Text('Kelola PIN pemilik/kasir di menu Keamanan'),
              trailing: TextButton(
                onPressed: () => Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LockScreen()), (r) => false),
                child: const Text('Ganti'),
              ),
            ),
          ),
          const SectionTitle('Tampilan & Umum'),
          Card(
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.dark_mode_outlined),
                title: const Text('Tema'),
                trailing: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'system', label: Text('Auto')),
                    ButtonSegment(value: 'light', label: Text('Terang')),
                    ButtonSegment(value: 'dark', label: Text('Gelap')),
                  ],
                  selected: {appState.themeMode},
                  onSelectionChanged: (s) {
                    appState.setThemeMode(s.first);
                    R.i.setSetting(SK.themeMode, s.first);
                  },
                ),
              ),
              FutureBuilder<int>(
                future: R.i.getInt(SK.taxPercent, 0),
                builder: (ctx, snap) => ListTile(
                  leading: const Icon(Icons.percent),
                  title: const Text('PPN (%)'),
                  subtitle: const Text('Pajak yang ditambahkan saat bayar'),
                  trailing: Text('${snap.data ?? 0}%', style: const TextStyle(fontWeight: FontWeight.w800)),
                  onTap: () async {
                    final ctrl = TextEditingController(text: '${snap.data ?? 0}');
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('PPN'),
                        content: TextField(controller: ctrl, keyboardType: TextInputType.number, decoration: const InputDecoration(suffixText: '%')),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
                          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await R.i.setSetting(SK.taxPercent, (int.tryParse(ctrl.text) ?? 0).toString());
                      setState(() {});
                    }
                  },
                ),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.music_note),
                title: const Text('Suara peringatan stok'),
                subtitle: const Text('Ketika stok tinggal sedikit/1: bunyi "tit" 5x cukup keras'),
                value: (appState.setting(SK.alertSound) ?? '1') == '1',
                activeThumbColor: const Color(0xFFF9A825),
                onChanged: (v) async {
                  await R.i.setBool(SK.alertSound, v);
                  final s = await R.i.allSettings();
                  appState.cacheSettings(s);
                },
              ),
            ]),
          ),
          const SectionTitle('Fitur'),
          Card(
            child: Column(children: [
              _nav(context, Icons.local_offer_outlined, 'Promo & Kupon', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PromoScreen()))),
              _nav(context, Icons.security_outlined, 'Keamanan (PIN / Pola / Biometrik custom)', () => Navigator.pushNamed(context, '/settings/security')),
              _nav(context, Icons.print_outlined, 'Print Center (Struk & Label)', () => Navigator.pushNamed(context, '/settings/printer')),
              _nav(context, Icons.backup_outlined, 'Backup Center (Ekspor/Impor SQLite)', () => Navigator.pushNamed(context, '/settings/backup')),
              _nav(context, Icons.psychology_outlined, 'AI - Gemini API Key', () => Navigator.pushNamed(context, '/settings/ai')),
              _nav(context, Icons.qr_code_2, 'Integrasi QRIS', () => Navigator.pushNamed(context, '/settings/qris')),
              _nav(context, Icons.store_outlined, 'Multi Store', () => Navigator.pushNamed(context, '/stores')),
              _nav(context, Icons.info_outline, 'Tentang & Sponsor', () => Navigator.pushNamed(context, '/about')),
            ]),
          ),
          const SectionTitle('Toko'),
          FutureBuilder<StoreModel?>(
            future: R.i.activeStore(),
            builder: (ctx, snap) {
              final st = snap.data;
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.storefront),
                  title: Text(st?.name ?? 'Toko KASIRIN'),
                  subtitle: Text('${st?.address ?? ''} ${st?.phone != null && st!.phone.isNotEmpty ? '- ${st.phone}' : ''}'),
                  onTap: () => Navigator.pushNamed(context, '/stores'),
                ),
              );
            },
          ),
          const SponsorFooter(),
        ],
      ),
    );
  }

  Widget _nav(BuildContext ctx, IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontSize: 13.5)),
      trailing: const Icon(Icons.chevron_right, size: 18),
      onTap: onTap,
    );
  }
}
