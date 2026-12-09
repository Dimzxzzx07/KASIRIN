import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/constants.dart';
import '../../data/repo.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../home/home_screen.dart';

/// App lock screen — shown ONLY when the owner enabled the lock in
/// Settings -> Keamanan. Supports custom PIN, custom 3x3 pattern and
/// biometric (fingerprint/face) with PIN/pattern fallback, plus the
/// owner/cashier role choice.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _method = LockMethods.pin;
  String _pin = '';
  List<int> _pattern = [];
  String _error = '';
  bool _bioAvailable = false;
  bool _bioEnabled = false;
  bool _hasPin = false;
  bool _hasPattern = false;
  bool _hasCashierPin = false;
  int _cooldown = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _method = await AuthService.method();
    _bioAvailable = await AuthService.biometricAvailable();
    _bioEnabled = await AuthService.biometricEnabled();
    _hasPin = await AuthService.hasPin();
    _hasPattern = await AuthService.hasPattern();
    _hasCashierPin = await AuthService.hasCashierPin();
    if (!mounted) return;
    // SAFETY NET: if there is no usable way to unlock this screen
    // (no PIN, no pattern, biometric off/unavailable), never trap the
    // user — heal the stale lock flag and go straight to the app.
    if (!_hasPin && !_hasPattern && !(_bioEnabled && _bioAvailable)) {
      await AuthService.setEnabled(false);
      await R.i.logAudit('SECURITY_HEAL', 'Kunci dimatikan otomatis: tidak ada kredensial yang bisa dipakai');
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomeShell()), (r) => false);
      return;
    }
    setState(() {});
    if (_method == LockMethods.biometric && _bioEnabled && _bioAvailable) {
      _tryBiometric();
    } else if (_method == LockMethods.pattern && !_hasPattern && _hasPin) {
      setState(() => _method = LockMethods.pin);
    } else if (_method == LockMethods.pin && !_hasPin && _hasPattern) {
      setState(() => _method = LockMethods.pattern);
    }
  }

  Future<void> _tryBiometric() async {
    final ok = await AuthService.authenticateBiometric();
    if (!mounted) return;
    if (ok) {
      _success();
    } else {
      setState(() => _error = 'Biometrik gagal. Gunakan ${_hasPin ? 'PIN' : 'pola'} sebagai fallback.');
      if (_hasPin) {
        setState(() => _method = LockMethods.pin);
      } else if (_hasPattern) {
        setState(() => _method = LockMethods.pattern);
      }
    }
  }

  Future<void> _success() async {
    AuthService.resetAttempts();
    await R.i.logAudit('UNLOCK', 'App lock terbuka');
    if (!mounted) return;
    // Role selection: owner (already unlocked) or cashier (own PIN).
    if (_hasCashierPin) {
      final role = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Masuk sebagai'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'owner'), child: const Text('Pemilik')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'kasir'), child: const Text('Kasir')),
          ],
        ),
      );
      if (role == 'kasir') {
        final okCashier = await _askCashierPin();
        if (okCashier != true) {
          if (mounted) setState(() => _error = 'PIN kasir salah');
          return;
        }
      }
      _goHome(role == 'kasir' ? 'kasir' : 'owner');
      return;
    }
    _goHome('owner');
  }

  Future<bool?> _askCashierPin() async {
    String entered = '';
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        return AlertDialog(
          title: const Text('PIN Kasir'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('*' * entered.length, style: const TextStyle(fontSize: 22, letterSpacing: 6)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: List.generate(10, (i) {
                return OutlinedButton(
                  onPressed: () => setD(() => entered = entered + i.toString()),
                  child: Text('$i'),
                );
              }),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextButton(onPressed: () => setD(() => entered = entered.substring(0, (entered.length - 1).clamp(0, entered.length))), child: const Text('Hapus')),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(
              onPressed: () async {
                final ok = await AuthService.verifyCashierPin(entered);
                if (ctx.mounted) Navigator.pop(ctx, ok);
              },
              child: const Text('OK'),
            ),
          ],
        );
      }),
    );
  }

  void _goHome(String role) {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => HomeShell(initialRole: role)),
      (r) => false,
    );
  }

  Future<void> _checkPin() async {
    final ok = await AuthService.verifyPin(_pin);
    if (ok) {
      _success();
      return;
    }
    await AuthService.registerFailure();
    if (!mounted) return;
    setState(() {
      _pin = '';
      _error = 'PIN salah (${AuthService.wrongAttempts}/5)';
      if (AuthService.wrongAttempts >= 5) _cooldown = 30;
    });
    while (_cooldown > 0) {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      setState(() => _cooldown--);
    }
  }

  Future<void> _checkPattern() async {
    final ok = await AuthService.verifyPattern(_pattern);
    if (ok) {
      _success();
      return;
    }
    await AuthService.registerFailure();
    if (!mounted) return;
    setState(() {
      _pattern = [];
      _error = 'Pola salah (${AuthService.wrongAttempts}/5)';
    });
  }

  void _onKey(String k) {
    if (_cooldown > 0) return;
    if (_error.isNotEmpty) setState(() => _error = '');
    if (k == '<') {
      if (_pin.isNotEmpty) setState(() => _pin = _pin.substring(0, _pin.length - 1));
      return;
    }
    if (_pin.length >= 8) return;
    setState(() => _pin += k);
  }

  Future<void> _submitPin() async {
    if (_pin.length < 4) {
      setState(() => _error = 'PIN minimal 4 digit');
      return;
    }
    await _checkPin();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 28),
              Image.asset('assets/images/logo.png', width: 72, height: 72),
              const SizedBox(height: 10),
              const Text('KASIRIN TERKUNCI', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 2)),
              const SizedBox(height: 4),
              Text('Masuk dengan $_methodLabel', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5)),
              const SizedBox(height: 14),
              if (_error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error, style: const TextStyle(color: Color(0xFFC62828), fontWeight: FontWeight.w600, fontSize: 12.5)),
                ),
              if (_cooldown > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('Tunggu $_cooldown detik...', style: const TextStyle(color: Color(0xFFC62828))),
                ),
              Expanded(
                child: _method == LockMethods.pattern && _hasPattern
                    ? PatternLockView(
                        onCompleted: (p) {
                          _pattern = p;
                          _checkPattern();
                        },
                        dark: dark,
                      )
                    : _pinPad(),
              ),
              // Method switcher (fallback options)
              if (_methodSwitches.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: _methodSwitches),
                ),
              if (_bioEnabled && _bioAvailable && _method != LockMethods.biometric)
                TextButton.icon(
                  onPressed: _tryBiometric,
                  icon: const Icon(Icons.fingerprint, size: 22),
                  label: const Text('Buka dengan biometrik'),
                ),
              const SponsorFooter(compact: true),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  String get _methodLabel => switch (_method) {
        LockMethods.pattern => 'pola',
        LockMethods.biometric => 'biometrik',
        _ => 'PIN',
      };

  List<Widget> get _methodSwitches {
    final out = <Widget>[];
    if (_method != LockMethods.pin && _hasPin) {
      out.add(TextButton(onPressed: () => setState(() => _method = LockMethods.pin), child: const Text('PIN')));
    }
    if (_method != LockMethods.pattern && _hasPattern) {
      out.add(TextButton(onPressed: () => setState(() => _method = LockMethods.pattern), child: const Text('Pola')));
    }
    return out;
  }

  Widget _pinPad() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(_pin.length, (i) => _dot(true, dark))),
        const SizedBox(height: 18),
        SizedBox(
          width: 240,
          child: Column(children: [
            for (final row in [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
              ['', '0', '<'],
            ])
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final k in row)
                  k == ''
                      ? const SizedBox(width: 72, height: 62)
                      : SizedBox(
                          width: 72,
                          height: 62,
                          child: TextButton(
                            onPressed: _cooldown > 0 ? null : () => _onKey(k),
                            style: TextButton.styleFrom(shape: const CircleBorder()),
                            child: Text(k == '<' ? '⌫' : k, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                          ),
                        ),
              ]),
          ]),
        ),
        const SizedBox(height: 6),
        FilledButton(
          onPressed: _cooldown > 0 ? null : _submitPin,
          child: const Text('Masuk'),
        ),
      ],
    );
  }

  Widget _dot(bool filled, bool dark) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 5),
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? const Color(0xFFF9A825) : (dark ? const Color(0xFF4A3830) : const Color(0xFFE0D5C8)),
        ),
      );
}

/// 3x3 pattern lock widget with custom painting.
class PatternLockView extends StatefulWidget {
  final void Function(List<int>) onCompleted;
  final bool dark;
  const PatternLockView({super.key, required this.onCompleted, required this.dark});
  @override
  State<PatternLockView> createState() => _PatternLockViewState();
}

class _PatternLockViewState extends State<PatternLockView> {
  final List<int> _selected = [];
  Offset? _current;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: GestureDetector(
        onPanStart: (d) => _hitTest(d.localPosition, start: true),
        onPanUpdate: (d) {
          setState(() => _current = d.localPosition);
          _hitTest(d.localPosition);
        },
        onPanEnd: (_) {
          if (_selected.length >= 4) {
            widget.onCompleted(List<int>.from(_selected));
          } else {
            setState(() {
              _selected.clear();
              _current = null;
            });
          }
        },
        child: Container(
          width: 250,
          height: 250,
          color: Colors.transparent,
          child: CustomPaint(painter: _PatternPainter(_selected, _current, widget.dark)),
        ),
      ),
    );
  }

  Offset _centerOf(int idx) {
    const cell = 250 / 3;
    final r = idx ~/ 3, c = idx % 3;
    return Offset(cell * (c + 0.5), cell * (r + 0.5));
  }

  void _hitTest(Offset pos, {bool start = false}) {
    for (int i = 0; i < 9; i++) {
      final d = (pos - _centerOf(i)).distance;
      if (d < 26 && !_selected.contains(i)) {
        setState(() => _selected.add(i));
      }
    }
  }
}

class _PatternPainter extends CustomPainter {
  final List<int> selected;
  final Offset? current;
  final bool dark;
  _PatternPainter(this.selected, this.current, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 3;
    final dotColor = dark ? const Color(0xFF4A3830) : const Color(0xFFE0D5C8);
    const active = Color(0xFFF9A825);
    final paint = Paint()
      ..color = active
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Lines between selected dots
    final path = Path();
    for (int i = 0; i < selected.length; i++) {
      final idx = selected[i];
      final c = Offset(cell * ((idx % 3) + 0.5), cell * ((idx ~/ 3) + 0.5));
      if (i == 0) {
        path.moveTo(c.dx, c.dy);
      } else {
        path.lineTo(c.dx, c.dy);
      }
    }
    if (current != null && selected.isNotEmpty) {
      path.lineTo(current!.dx, current!.dy);
    }
    if (selected.isNotEmpty) canvas.drawPath(path, paint);

    // Dots
    for (int i = 0; i < 9; i++) {
      final c = Offset(cell * ((i % 3) + 0.5), cell * ((i ~/ 3) + 0.5));
      final on = selected.contains(i);
      canvas.drawCircle(c, 12, Paint()..color = on ? active : dotColor);
      if (on) {
        canvas.drawCircle(c, 18, Paint()..color = active.withValues(alpha: .25));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter oldDelegate) => true;
}
