import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants/app_constants.dart';
import '../core/models/models.dart';
import '../core/services/auth_service.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/common_widgets.dart';

/// KASIRIN Lock Screen: the app opens straight here (no email/password login).
/// Unlocks with numeric PIN, 3x3 pattern, or biometrics (fingerprint / face)
/// with automatic fallback between methods. Shows the official sponsor.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pin = '';
  String _method = 'pin'; // pin | pattern
  bool _biometricPrompted = false;
  List<int> _pattern = <int>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthProvider>().load();
      _maybeBiometric();
    });
  }

  Future<void> _maybeBiometric({bool force = false}) async {
    final AuthProvider auth = context.read<AuthProvider>();
    if (_biometricPrompted && !force) return;
    final AppUser? user = auth.selectedUser;
    if (user == null) return;
    final bool supported = await AuthService.deviceSupportsBiometric();
    if (!supported || user.biometricEnabled != 1) return;
    _biometricPrompted = true;
    await auth.unlockWithBiometric();
  }

  Future<void> _submitPin() async {
    final AuthProvider auth = context.read<AuthProvider>();
    final bool ok = await auth.unlockWithPin(_pin);
    if (!ok) {
      setState(() => _pin = '');
      showSnack(context,
          'PIN salah (${auth.failedAttempts}x). Coba lagi.', error: true);
    }
  }

  Future<void> _submitPattern() async {
    final AuthProvider auth = context.read<AuthProvider>();
    if (_pattern.length < 4) {
      showSnack(context, 'Pola minimal 4 titik', error: true);
      return;
    }
    final bool ok = await auth.unlockWithPattern(_pattern);
    if (!ok) {
      setState(() => _pattern = <int>[]);
      showSnack(context, 'Pola salah. Coba lagi.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    final AuthProvider auth = context.watch<AuthProvider>();
    final Duration lockout = auth.lockoutRemaining;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: c.primaryDeep,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset('assets/images/logo_ambalan.png',
                        width: 72, height: 72),
                    const SizedBox(height: 10),
                    const Text('KASIRIN',
                        style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFFBC02D),
                            letterSpacing: 3)),
                    Text(AppConstants.sponsorName,
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withOpacity(0.75))),
                    Text(AppConstants.sponsorBase,
                        style: TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            color: Colors.white.withOpacity(0.6))),
                    const SizedBox(height: 18),

                    // Role / profile switcher
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children:
                            auth.users.map((AppUser u) {
                          final bool sel = auth.selectedUser?.id == u.id;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => auth.selectUser(u)),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: sel
                                      ? const Color(0xFFFBC02D)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      u.role == AppConstants.roleOwner
                                          ? Icons.manage_accounts
                                          : Icons.point_of_sale,
                                      size: 16,
                                      color: sel
                                          ? const Color(0xFF3E2723)
                                          : Colors.white70,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      u.role == AppConstants.roleOwner
                                          ? 'Mode Pemilik'
                                          : 'Mode Kasir',
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: sel
                                              ? const Color(0xFF3E2723)
                                              : Colors.white70),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (lockout > Duration.zero)
                      Container(
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          'Terkunci sementara. Coba lagi dalam ${lockout.inSeconds} detik.',
                          style: const TextStyle(color: Color(0xFFEF9A9A),
                              fontSize: 12),
                        ),
                      )
                    else ...[
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment<String>(
                              value: 'pin', label: Text('PIN'),
                              icon: Icon(Icons.dialpad, size: 16)),
                          ButtonSegment<String>(
                              value: 'pattern', label: Text('Pola'),
                              icon: Icon(Icons.gesture, size: 16)),
                        ],
                        selected: <String>{_method},
                        onSelectionChanged: (Set<String> s) =>
                            setState(() {
                          _method = s.first;
                          _pin = '';
                          _pattern = <int>[];
                        }),
                      ),
                      const SizedBox(height: 18),
                      _method == 'pin'
                          ? _pinSection(c, auth)
                          : _patternSection(c, auth),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: () => _maybeBiometric(force: true),
                        icon: const Icon(Icons.fingerprint),
                        label: const Text('Buka dengan Biometrik'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFFBC02D),
                          side: BorderSide(
                              color: Colors.white.withOpacity(0.3)),
                        ),
                      ),
                    ],

                    const SizedBox(height: 22),
                    Text(
                      'Aplikasi terkunci otomatis saat keluar/minimize (bisa diatur di Keamanan).',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white.withOpacity(0.55)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'PIN default: Pemilik 123456 | Kasir 111111 - segera ganti di menu Keamanan',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white.withOpacity(0.45)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pinSection(KP c, AuthProvider auth) {
    return Column(
      children: [
        Text('Masukkan PIN ${auth.selectedUser?.name ?? ''}',
            style: TextStyle(color: Colors.white.withOpacity(0.8),
                fontSize: 13)),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List<Widget>.generate(6, (int i) {
            return Container(
              width: 14,
              height: 14,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < _pin.length
                    ? const Color(0xFFFBC02D)
                    : Colors.white.withOpacity(0.15),
                border: Border.all(color: Colors.white24),
              ),
            );
          }),
        ),
        const SizedBox(height: 18),
        _keypad(c),
      ],
    );
  }

  Widget _keypad(KP c) {
    final List<String> keys = <String>[
      '1', '2', '3', '4', '5', '6', '7', '8', '9', 'C', '0', '<',
    ];
    return SizedBox(
      width: 260,
      child: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.7,
        children: keys.map((String k) {
          return Material(
            color: Colors.white.withOpacity(0.09),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                setState(() {
                  if (k == 'C') {
                    _pin = '';
                  } else if (k == '<') {
                    if (_pin.isNotEmpty) {
                      _pin = _pin.substring(0, _pin.length - 1);
                    }
                  } else if (_pin.length < 6) {
                    _pin += k;
                  }
                });
                if (_pin.length == 6) _submitPin();
              },
              child: Center(
                child: k == '<'
                    ? const Icon(Icons.backspace_outlined,
                        color: Colors.white70, size: 20)
                    : k == 'C'
                        ? const Text('C',
                            style: TextStyle(color: Colors.white70,
                                fontSize: 17, fontWeight: FontWeight.w700))
                        : Text(k,
                            style: const TextStyle(color: Colors.white,
                                fontSize: 20, fontWeight: FontWeight.w700)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _patternSection(KP c, AuthProvider auth) {
    return Column(
      children: [
        Text('Gambar pola ${auth.selectedUser?.name ?? ''}',
            style: TextStyle(color: Colors.white.withOpacity(0.8),
                fontSize: 13)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.circular(18),
          ),
          child: SizedBox(
            width: 240,
            height: 240,
            child: GestureDetector(
              onPanEnd: (_) => _submitPattern(),
              onTapUp: (TapUpDetails d) => _patternPoint(d.localPosition),
              onPanStart: (DragStartDetails d) {
                _pattern = <int>[];
                _patternPoint(d.localPosition);
                setState(() {});
              },
              onPanUpdate: (DragUpdateDetails d) {
                _patternPoint(d.localPosition);
                setState(() {});
              },
              child: CustomPaint(
                painter: PatternPainter(pattern: _pattern),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => setState(() => _pattern = <int>[]),
              child: const Text('Reset',
                  style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              onPressed: _submitPattern,
              child: const Text('Buka Kunci'),
            ),
          ],
        ),
      ],
    );
  }

  void _patternPoint(Offset pos) {
    const double cell = 80.0;
    const double pad = 10.0;
    final int col = ((pos.dx) ~/ cell).clamp(0, 2);
    final int row = ((pos.dy - pad) ~/ cell).clamp(0, 2);
    final int idx = row * 3 + col;
    if (!_pattern.contains(idx)) {
      _pattern.add(idx);
      if (_pattern.length >= 6) _submitPattern();
    }
  }
}

class PatternPainter extends CustomPainter {
  final List<int> pattern;
  PatternPainter({required this.pattern});

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    Offset centerOf(int idx) => Offset(
        (idx % 3) * (w - 60) / 2 + 30, (idx ~/ 3) * (h - 60) / 2 + 30);

    final Paint dotPaint = Paint()
      ..color = Colors.white.withOpacity(0.35)
      ..style = PaintingStyle.fill;
    final Paint activePaint = Paint()
      ..color = const Color(0xFFFBC02D)
      ..style = PaintingStyle.fill;
    final Paint linePaint = Paint()
      ..color = const Color(0xFFFBC02D)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (pattern.length > 1) {
      for (int i = 0; i < pattern.length - 1; i++) {
        canvas.drawLine(centerOf(pattern[i]), centerOf(pattern[i + 1]),
            linePaint);
      }
    }
    for (int i = 0; i < 9; i++) {
      canvas.drawCircle(centerOf(i), pattern.contains(i) ? 14 : 10, dotPaint);
      if (pattern.contains(i)) {
        canvas.drawCircle(centerOf(i), 9, activePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant PatternPainter old) =>
      old.pattern.toString() != pattern.toString();
}
