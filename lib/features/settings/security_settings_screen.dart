// RadioListTile groupValue/onChanged are intentionally used (per-item disable logic is
// required by the security UX); the RadioGroup replacement cannot disable single options.
// ignore_for_file: deprecated_member_use
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';

/// Security settings — THE place to set a custom password.
///
/// Default behavior (fresh install): NO password — the app opens freely.
/// Here the owner can:
///  - enable/disable the app lock entirely
///  - choose PIN / pattern / biometric as the method
///  - set a CUSTOM PIN (4-8 digits of their choice)
///  - draw a CUSTOM 3x3 pattern (minimum 4 dots)
///  - enable biometric (fingerprint/face) as method or extra shortcut
///  - set a separate cashier PIN (cashier role with limited rights)
class SecuritySettingsScreen extends StatefulWidget {
  const SecuritySettingsScreen({super.key});
  @override
  State<SecuritySettingsScreen> createState() => _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState extends State<SecuritySettingsScreen> {
  bool _enabled = false;
  String _method = LockMethods.pin;
  bool _bioEnabled = false;
  bool _bioAvailable = false;
  bool _hasPin = false;
  bool _hasPattern = false;
  bool _hasCashierPin = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _enabled = await AuthService.isEnabled();
    _method = await AuthService.method();
    _bioEnabled = await AuthService.biometricEnabled();
    _bioAvailable = await AuthService.biometricAvailable();
    _hasPin = await AuthService.hasPin();
    _hasPattern = await AuthService.hasPattern();
    _hasCashierPin = await AuthService.hasCashierPin();
    if (!mounted) return;
    setState(() => _loading = false);
  }

  // ---------- Setup wizards ----------
  Future<void> _setupPin() async {
    String first = '';
    String phase = 'new';
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        String pin = phase == 'new' ? '' : '';
        return AlertDialog(
          title: Text(phase == 'new' ? 'Buat PIN Baru (4-8 digit)' : 'Ulangi PIN yang sama'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('*' * pin.length, style: const TextStyle(fontSize: 24, letterSpacing: 6)),
            if (phase == 'confirm') Text('PIN pertama: ${'*' * first.length}', style: const TextStyle(fontSize: 11)),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
                  OutlinedButton(
                    onPressed: () {
                      if (pin.length >= 8) return;
                      setD(() => pin += k);
                    },
                    child: Text(k),
                  ),
                OutlinedButton(onPressed: () => setD(() => pin = pin.substring(0, (pin.length - 1).clamp(0, pin.length))), child: const Icon(Icons.backspace_outlined, size: 18)),
                OutlinedButton(onPressed: () => setD(() => pin += '0'), child: const Text('0')),
                FilledButton(
                  onPressed: () {
                    if (pin.length < 4) return;
                    if (phase == 'new') {
                      first = pin;
                      setD(() {
                        phase = 'confirm';
                        pin = '';
                      });
                    } else if (pin == first) {
                      Navigator.pop(ctx, true);
                    } else {
                      setD(() {
                        phase = 'new';
                        pin = '';
                      });
                    }
                  },
                  child: const Text('OK'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('PIN bebas 4-8 digit pilihan Anda sendiri.', style: TextStyle(fontSize: 11, color: Theme.of(ctx).hintColor)),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal'))],
        );
      }),
    );
    if (ok == true && first.isNotEmpty) {
      await AuthService.savePin(first);
      if (!_enabled) {
        await AuthService.setMethod(LockMethods.pin);
        await AuthService.setEnabled(true);
      }
      _load();
      if (mounted) toast(context, 'PIN tersimpan & kunci aktif');
    }
  }

  Future<void> _setupPattern() async {
    List<int> first = [];
    List<int>? second;
    List<int> current = [];
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        return AlertDialog(
          title: Text(second == null ? 'Gambar Pola Baru (min. 4 titik)' : 'Ulangi Pola'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 230,
              height: 230,
              child: GestureDetector(
                onPanUpdate: (d) {
                  // simple hit detection within dialog-sized lock
                  const cell = 230.0 / 3;
                  for (int i = 0; i < 9; i++) {
                    final c = Offset(cell * ((i % 3) + 0.5), cell * ((i ~/ 3) + 0.5));
                    if ((d.localPosition - c).distance < 22 && !current.contains(i)) {
                      setD(() => current.add(i));
                    }
                  }
                },
                onPanEnd: (_) {
                  if (second == null && current.length >= 4) {
                    first = List<int>.from(current);
                    setD(() {
                      second = [];
                      current = [];
                    });
                  } else if (second != null && second!.isEmpty && current.length >= 4) {
                    final match = ListEquality().equals(first, current);
                    if (match) {
                      Navigator.pop(ctx, true);
                    } else {
                      setD(() {
                        second = [];
                        current = [];
                      });
                    }
                  } else {
                    setD(() => current = []);
                  }
                },
                child: CustomPaint(painter: _SetupPatternPainter(current)),
              ),
            ),
            const Text('Geser jari untuk menggambar pola', style: TextStyle(fontSize: 11)),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal'))],
        );
      }),
    );
    if (ok == true && first.isNotEmpty) {
      await AuthService.savePattern(first);
      if (!_enabled) {
        await AuthService.setMethod(LockMethods.pattern);
        await AuthService.setEnabled(true);
      }
      _load();
      if (mounted) toast(context, 'Pola tersimpan & kunci aktif');
    }
  }

  Future<void> _toggleBiometric(bool v) async {
    if (v) {
      final ok = await AuthService.authenticateBiometric(reason: 'Verifikasi untuk mengaktifkan biometrik');
      if (!ok) {
        if (mounted) toast(context, 'Verifikasi biometrik gagal');
        return;
      }
    }
    await AuthService.setBiometric(v);
    if (v) {
      // Offer biometric as main method.
      await AuthService.setMethod(LockMethods.biometric);
      await AuthService.setEnabled(true);
    }
    _load();
  }

  Future<void> _toggleEnabled(bool v) async {
    if (v) {
      // Need at least one credential before enabling.
      if (!_hasPin && !_hasPattern) {
        if (mounted) {
          toast(context, 'Buat PIN atau pola dulu sebelum mengaktifkan kunci');
        }
        return;
      }
      await AuthService.setEnabled(true);
    } else {
      await AuthService.setEnabled(false);
    }
    _load();
    if (mounted) {
      toast(context, v ? 'Kunci AKTIF - aplikasi terkunci saat dibuka' : 'Kunci dimatikan - masuk TANPA password');
    }
  }

  Future<void> _setupCashierPin() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_hasCashierPin ? 'Ubah PIN Kasir' : 'Buat PIN Kasir'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: ctrl, obscureText: true, keyboardType: TextInputType.number, maxLength: 8, decoration: const InputDecoration(labelText: 'PIN kasir (4-8 digit)')),
          const Text('Kasir tidak bisa lihat harga modal/laba, tidak bisa void, edit, atau hapus transaksi.', style: TextStyle(fontSize: 11.5)),
        ]),
        actions: [
          if (_hasCashierPin)
            TextButton(onPressed: () async {
              await AuthService.saveCashierPin('');
              if (ctx.mounted) Navigator.pop(ctx, false);
            }, child: const Text('Hapus PIN kasir')),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true && ctrl.text.length >= 4) {
      await AuthService.saveCashierPin(ctrl.text);
      _load();
      if (mounted) toast(context, 'PIN kasir tersimpan');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(appBar: AppBar(title: const Text('Keamanan')), body: const Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Keamanan & Kunci')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Master switch
          Card(
            color: _enabled
                ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2E3B2A) : const Color(0xFFE8F5E9))
                : (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF332622) : const Color(0xFFFFF8E1)),
            child: SwitchListTile(
              title: Text(_enabled ? 'Kunci aplikasi AKTIF' : 'Kunci aplikasi MATI', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(_enabled
                  ? 'Aplikasi minta PIN/pola/biometrik saat dibuka'
                  : 'Masuk LANGSUNG tanpa password (default setelah install)'),
              value: _enabled,
              activeThumbColor: const Color(0xFFF9A825),
              onChanged: _toggleEnabled,
            ),
          ),
          const SizedBox(height: 6),
          const Text('Buat password custom di bawah, lalu aktifkan kuncinya di atas. Semua opsional — tanpa kunci pun aplikasi tetap normal.',
              style: TextStyle(fontSize: 11.5)),
          const SizedBox(height: 12),

          // Method selection
          const Text('Metode Kunci', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 6),
          Card(
            child: Column(children: [
              RadioListTile<String>(
                title: const Text('PIN'),
                subtitle: Text(_hasPin ? 'PIN sudah dibuat (custom)' : 'Belum dibuat'),
                value: LockMethods.pin,
                groupValue: _method,
                onChanged: _hasPin ? (v) async { await AuthService.setMethod(v!); _load(); } : null,
              ),
              ListTile(
                leading: const SizedBox(width: 48),
                title: const Text('Buat / Ubah PIN custom', style: TextStyle(fontSize: 13)),
                trailing: const Icon(Icons.keyboard),
                onTap: _setupPin,
              ),
              const Divider(height: 1),
              RadioListTile<String>(
                title: const Text('Pola (3x3)'),
                subtitle: Text(_hasPattern ? 'Pola sudah dibuat (custom)' : 'Belum dibuat'),
                value: LockMethods.pattern,
                groupValue: _method,
                onChanged: _hasPattern ? (v) async { await AuthService.setMethod(v!); _load(); } : null,
              ),
              ListTile(
                leading: const SizedBox(width: 48),
                title: const Text('Buat / Ubah pola custom', style: TextStyle(fontSize: 13)),
                trailing: const Icon(Icons.gesture),
                onTap: _setupPattern,
              ),
              const Divider(height: 1),
              RadioListTile<String>(
                title: const Text('Biometrik (sidik jari / wajah)'),
                subtitle: Text(_bioAvailable ? (_bioEnabled ? 'Aktif - akan diminta saat buka aplikasi' : 'Perangkat mendukung') : 'Perangkat tidak mendukung biometrik'),
                value: LockMethods.biometric,
                groupValue: _method,
                onChanged: !_bioAvailable ? null : (v) async { await AuthService.setMethod(v!); _load(); },
              ),
              SwitchListTile(
                title: const Text('Aktifkan biometrik'),
                subtitle: const Text('Fallback ke PIN/pola jika gagal'),
                value: _bioEnabled,
                activeThumbColor: const Color(0xFFF9A825),
                onChanged: _bioAvailable ? _toggleBiometric : null,
              ),
            ]),
          ),
          const SizedBox(height: 12),

          // Cashier role
          const Text('Mode Kasir', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 6),
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(_hasCashierPin ? 'PIN kasir sudah dibuat' : 'Buat PIN kasir terpisah'),
              subtitle: const Text('Saat buka aplikasi, pilih masuk sebagai Pemilik (akses penuh) atau Kasir (terbatas, tanpa harga modal & laba)'),
              trailing: TextButton(onPressed: _setupCashierPin, child: Text(_hasCashierPin ? 'Ubah' : 'Buat')),
            ),
          ),
          const SizedBox(height: 12),

          // Danger zone
          const Text('Zona Berbahaya', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 6),
          Card(
            child: ListTile(
              leading: const Icon(Icons.warning_amber_rounded, color: Color(0xFFC62828)),
              title: const Text('Hapus semua kunci', style: TextStyle(color: Color(0xFFC62828))),
              subtitle: const Text('Kembali ke kondisi tanpa password (masuk langsung)'),
              onTap: () => confirmDialog(
                context,
                title: 'Hapus semua kunci?',
                message: 'PIN, pola, biometrik dan PIN kasir akan dihapus. Aplikasi masuk tanpa password.',
                onYes: () async {
                  await AuthService.disableAll();
                  _load();
                },
                yesText: 'Hapus',
              ),
            ),
          ),
          const SponsorFooter(),
        ],
      ),
    );
  }
}

class ListEquality {
  bool equals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _SetupPatternPainter extends CustomPainter {
  final List<int> selected;
  _SetupPatternPainter(this.selected);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 3;
    final paint = Paint()
      ..color = const Color(0xFFF9A825)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path();
    bool started = false;
    for (final idx in selected) {
      final c = Offset(cell * ((idx % 3) + 0.5), cell * ((idx ~/ 3) + 0.5));
      if (!started) {
        path.moveTo(c.dx, c.dy);
        started = true;
      } else {
        path.lineTo(c.dx, c.dy);
      }
    }
    if (started) canvas.drawPath(path, paint);
    for (int i = 0; i < 9; i++) {
      final c = Offset(cell * ((i % 3) + 0.5), cell * ((i ~/ 3) + 0.5));
      final on = selected.contains(i);
      canvas.drawCircle(c, 11, Paint()..color = on ? const Color(0xFFF9A825) : const Color(0xFFE0D5C8));
    }
  }

  @override
  bool shouldRepaint(covariant _SetupPatternPainter oldDelegate) => true;
}
