import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/common_widgets.dart';
import 'close_store_screen.dart';

/// Tingkat 3 - Pengaturan: tema (Kuning Coklat terang / Dark Mode),
/// info toko & struk, PPN, notifikasi/alarm, tentang (sponsor).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final ThemeProvider theme = context.watch<ThemeProvider>();
    final AuthProvider auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const SectionHeader(title: 'Tampilan'),
          Card(
            child: Column(
              children: [
                RadioListTile<ThemeMode>(
                  title: const Text('Terang (Kuning Coklat)'),
                  secondary: Container(width: 24, height: 24,
                      decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: <Color>[
                            Color(0xFF5D4037),
                            Color(0xFFFBC02D),
                          ]),
                          borderRadius: BorderRadius.circular(6))),
                  value: ThemeMode.light,
                  groupValue: theme.mode,
                  onChanged: (ThemeMode? v) =>
                      theme.setMode(v ?? ThemeMode.light, context.read<SettingsProvider>()),
                ),
                RadioListTile<ThemeMode>(
                  title: const Text('Dark Mode (aksen kuning tetap)'),
                  secondary: Container(width: 24, height: 24,
                      decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: <Color>[
                            Color(0xFF17100D),
                            Color(0xFFF9A825),
                          ]),
                          borderRadius: BorderRadius.circular(6))),
                  value: ThemeMode.dark,
                  groupValue: theme.mode,
                  onChanged: (ThemeMode? v) =>
                      theme.setMode(v ?? ThemeMode.dark, context.read<SettingsProvider>()),
                ),
                RadioListTile<ThemeMode>(
                  title: const Text('Ikuti Sistem'),
                  value: ThemeMode.system,
                  groupValue: theme.mode,
                  onChanged: (ThemeMode? v) =>
                      theme.setMode(v ?? ThemeMode.system, context.read<SettingsProvider>()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'Info Toko & Struk'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(labelText: 'Nama Toko'),
                    controller:
                        TextEditingController(text: settings.storeName),
                    onSubmitted: (String v) =>
                        context.read<SettingsProvider>().set('storeName', v),
                  ),
                  TextField(
                    decoration:
                        const InputDecoration(labelText: 'Alamat Toko'),
                    controller:
                        TextEditingController(text: settings.storeAddress),
                    onSubmitted: (String v) =>
                        context.read<SettingsProvider>().set('storeAddress', v),
                  ),
                  TextField(
                    decoration:
                        const InputDecoration(labelText: 'Telepon'),
                    controller:
                        TextEditingController(text: settings.storePhone),
                    onSubmitted: (String v) =>
                        context.read<SettingsProvider>().set('storePhone', v),
                  ),
                  TextField(
                    decoration: const InputDecoration(
                        labelText: 'Footer struk (mis. Terimakasih...)'),
                    controller:
                        TextEditingController(text: settings.receiptFooter),
                    onSubmitted: (String v) =>
                        context.read<SettingsProvider>().set('receiptFooter', v),
                  ),
                  TextField(
                    decoration: const InputDecoration(
                        labelText: 'PPN (%) - 0 = tidak aktif'),
                    keyboardType: TextInputType.number,
                    controller: TextEditingController(
                        text: settings.ppnPercent.toStringAsFixed(0)),
                    onSubmitted: (String v) => context
                        .read<SettingsProvider>()
                        .set('ppnPercent', v),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'Notifikasi & Alarm'),
          SwitchListTile(
            title: const Text('Alarm suara "tit" 5x saat stok SISA 1'),
            subtitle: const Text(
                'Alarm cukup kencang; bisa dimatikan dari pusat notifikasi'),
            value: settings.soundAlert,
            onChanged: (bool v) => context
                .read<SettingsProvider>()
                .set('soundAlert', v ? '1' : '0'),
          ),
          SwitchListTile(
            title: const Text('Kunci otomatis saat aplikasi minimize'),
            value: settings.autoLock,
            onChanged: (bool v) => context
                .read<SettingsProvider>()
                .set('autoLock', v ? '1' : '0'),
          ),
          const Divider(height: 26),
          ListTile(
            leading: Icon(Icons.storefront, color: c.danger),
            title: Text('Tutup Toko (ringkasan hari ini)',
                style: TextStyle(fontWeight: FontWeight.w700, color: c.text)),
            subtitle: const Text('Tutup hari operasional & lihat rekap lengkap'),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (BuildContext cc) => const CloseStoreScreen())),
          ),
          const Divider(height: 26),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Tentang KASIRIN'),
            subtitle: Text(
                'v${AppConstants.appVersion} - ${AppConstants.appTagline}'),
            onTap: () => _about(context),
          ),
          const SizedBox(height: 8),
          Text('Login sebagai: ${auth.currentUserName} (${auth.isOwner ? 'Pemilik' : 'Kasir'})',
              style: TextStyle(fontSize: 11.5, color: c.subtext)),
        ],
      ),
    );
  }

  void _about(BuildContext context) {
    final KP c = KP.of(context);
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Row(children: [
          Image.asset('assets/images/logo_ambalan.png',
              width: 32, height: 32),
          const SizedBox(width: 8),
          const Text('KASIRIN'),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${AppConstants.appName} v${AppConstants.appVersion}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            const Text('Smart POS & Manajemen Warung berbasis SQLite lokal.'),
            const SizedBox(height: 10),
            const Divider(),
            Text('Sponsor Resmi:',
                style: TextStyle(fontSize: 11.5, color: c.subtext)),
            const Text(
              '${AppConstants.sponsorName}\n${AppConstants.sponsorBase}',
              style: TextStyle(fontWeight: FontWeight.w700, height: 1.5),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tutup')),
        ],
      ),
    );
  }
}
