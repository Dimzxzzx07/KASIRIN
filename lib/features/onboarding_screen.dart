import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/utils.dart';
import '../data/repo.dart';
import '../services/auth_service.dart';
import '../widgets/common.dart';
import 'home/home_screen.dart';
import 'settings/security_settings_screen.dart';

/// First-run setup: store identity ONLY — no password is required.
/// The lock (PIN/pattern/biometric) can be enabled later in
/// Settings -> Keamanan with a fully custom password.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      toast(context, 'Nama toko wajib diisi');
      return;
    }
    setState(() => _saving = true);
    final stores = await R.i.stores();
    if (stores.isNotEmpty) {
      await R.i.updateStore(StoreModel(
        id: stores.first.id,
        name: _name.text.trim(),
        address: _address.text.trim(),
        phone: _phone.text.trim(),
      ));
    } else {
      await R.i.addStore(StoreModel(name: _name.text.trim(), address: _address.text.trim(), phone: _phone.text.trim(), isActive: 1));
    }
    await R.i.setBool(SK.onboarded, true);
    await R.i.logAudit('ONBOARD', 'Toko: ${_name.text.trim()}');
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomeShell()), (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 20),
            Image.asset('assets/images/logo.png', width: 84, height: 84),
            const SizedBox(height: 12),
            const Text('Selamat datang di KASIRIN', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('Isi identitas toko dulu, langsung bisa jualan.',
                style: TextStyle(color: Theme.of(context).hintColor)),
            const SizedBox(height: 22),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nama Toko *', prefixIcon: Icon(Icons.storefront)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'Alamat', prefixIcon: Icon(Icons.location_on_outlined)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'No. WhatsApp', prefixIcon: Icon(Icons.phone_outlined)),
            ),
            const SizedBox(height: 20),
            // Clear explanation: no password on install.
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF332622) : const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(children: [
                const Icon(Icons.lock_open, size: 20, color: Color(0xFFF9A825)),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Tidak ada password saat pertama install. Kunci PIN / pola / biometrik bisa diatur kapan saja di Pengaturan Keamanan.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ]),
            ),
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SecuritySettingsScreen())),
              child: const Text('Atur kunci sekarang (opsional)'),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Mulai Jualan'),
            ),
            const SponsorFooter(),
          ],
        ),
      ),
    );
  }
}
