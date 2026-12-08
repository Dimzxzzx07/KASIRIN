import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Low-stock alert sound: when stock hits its minimum (especially 1),
/// plays a bright "tit" beep N times. Can be muted in settings.
class SoundService {
  static final AudioPlayer _player = AudioPlayer();
  static bool _busy = false;

  static Future<void> playTit({int times = 5}) async {
    if (_busy) return;
    _busy = true;
    try {
      for (int i = 0; i < times; i++) {
        await _player.stop();
        await _player.play(AssetSource('sounds/tit.wav'), volume: 1.0);
        await Future.delayed(const Duration(milliseconds: 320));
      }
    } catch (e) {
      debugPrint('SoundService: $e');
    } finally {
      _busy = false;
    }
  }
}
