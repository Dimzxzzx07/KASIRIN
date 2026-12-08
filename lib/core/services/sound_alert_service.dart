import 'package:audioplayers/audioplayers.dart';

/// Low-stock alarm: plays the bundled "tit" WAV (5 beeps) at loud volume.
/// The UI exposes a button to silence it immediately.
class SoundAlertService {
  SoundAlertService._();
  static final SoundAlertService instance = SoundAlertService._();

  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  Future<void> playAlarm() async {
    try {
      await _player.stop();
      await _player.setVolume(1.0);
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.play(AssetSource('sounds/tit.wav'));
      _playing = true;
    } catch (_) {
      _playing = false;
    }
  }

  Future<void> stopAlarm() async {
    try {
      await _player.stop();
    } catch (_) {}
    _playing = false;
  }

  bool get isPlaying => _playing;
}
