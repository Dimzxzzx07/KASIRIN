import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../widgets/common.dart';

/// About page with the official sponsor branding (required placement).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tentang KASIRIN')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(child: Image.asset('assets/images/logo.png', width: 110, height: 110)),
          const SizedBox(height: 12),
          const Center(child: Text(App.name, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 3))),
          Center(child: Text(App.tagline, style: TextStyle(color: Theme.of(context).hintColor))),
          const SizedBox(height: 6),
          const Center(child: Text('v${App.version}', style: TextStyle(fontSize: 12))),
          const SizedBox(height: 18),
          // Official sponsor — prominent placement (requirement).
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF332622) : const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFF9A825), width: 1.2),
            ),
            child: Column(children: [
              const Icon(Icons.workspace_premium_outlined, size: 34, color: Color(0xFF5D4037)),
              const SizedBox(height: 6),
              const Text('DIDUKUNG OLEH / SPONSORED BY', style: TextStyle(fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              const Text(App.sponsorName, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF5D4037))),
              const SizedBox(height: 4),
              const Text(App.sponsorBase, textAlign: TextAlign.center, style: TextStyle(fontSize: 13)),
            ]),
          ),
          const SizedBox(height: 16),
          const SectionTitle('Teknologi'),
          const ListTile(dense: true, leading: Icon(Icons.storage), title: Text('SQLite lokal 100% offline di perangkat')),
          const ListTile(dense: true, leading: Icon(Icons.psychology_outlined), title: Text('Gemini AI: function calling + 10 jenis grafik')),
          const ListTile(dense: true, leading: Icon(Icons.lock), title: Text('Kunci opsional: PIN/pola/biometrik custom (default tanpa password)')),
          const ListTile(dense: true, leading: Icon(Icons.verified_user_outlined), title: Text('Audit log: siapa, kapan, melakukan apa')),
          const ListTile(dense: true, leading: Icon(Icons.print_outlined), title: Text('Struk bluetooth thermal 58/80mm + PDF ber-watermark')),
          const SponsorFooter(),
          const SizedBox(height: 8),
          Center(child: Text('MIT License - kode sumber terbuka di GitHub', style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor))),
        ],
      ),
    );
  }
}
