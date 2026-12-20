import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class AudioService {
  static final AudioService instance = AudioService._();
  AudioService._();

  final AudioPlayer _whistlePlayer = AudioPlayer();
  final AudioPlayer _warningPlayer = AudioPlayer();
  final AudioPlayer _preparePlayer = AudioPlayer();
  final AudioPlayer _pulseNormalPlayer = AudioPlayer();
  final AudioPlayer _workPlayer = AudioPlayer();
  final AudioPlayer _restPlayer = AudioPlayer();
  final AudioPlayer _metronomePlayer = AudioPlayer();
  final AudioPlayer _tenSecondsPlayer = AudioPlayer();
  final AudioPlayer _stopPlayer = AudioPlayer();

  bool _warmedUp = false;

  Future<void> warmUp() async {
    if (_warmedUp) return;
    try {
      // Прогреваем каждый плеер СВОИМ файлом, чтобы он загрузился в кэш
      final pairs = <AudioPlayer, String>{
        _whistlePlayer: 'sounds/whistle.mp3',
        _warningPlayer: 'sounds/warning.mp3',
        _preparePlayer: 'sounds/prepare.mp3',
        _pulseNormalPlayer: 'sounds/pulse_normal.mp3',
        _workPlayer: 'sounds/work.mp3',
        _restPlayer: 'sounds/rest.mp3',
        _metronomePlayer: 'sounds/metronome.mp3',
        _tenSecondsPlayer: 'sounds/ten_seconds.mp3',
        _stopPlayer: 'sounds/stop.mp3',
      };

      for (final entry in pairs.entries) {
        final player = entry.key;
        final asset = entry.value;
        try {
          await player.setVolume(0.0);
          await player.play(AssetSource(asset));
          await Future.delayed(
            const Duration(milliseconds: 50),
          ); // даём загрузиться
          await player.stop();
          await player.setVolume(1.0);
        } catch (e) {
          debugPrint('=== [AUDIO] Ошибка прогрева $asset: $e ===');
        }
      }

      _warmedUp = true;
      debugPrint('=== [AUDIO] Прогрев завершён ===');
    } catch (e) {
      debugPrint('=== [AUDIO] Ошибка прогрева: $e ===');
    }
  }

  Future<void> stopAll() async {
    await _whistlePlayer.stop();
    await _warningPlayer.stop();
    await _preparePlayer.stop();
    await _pulseNormalPlayer.stop();
    await _workPlayer.stop();
    await _restPlayer.stop();
    await _metronomePlayer.stop();
  }

  Future<void> _play(AudioPlayer player, String asset) async {
    try {
      await player.stop();
      await player.play(AssetSource(asset));
    } catch (e) {
      debugPrint('Ошибка воспроизведения $asset: $e');
    }
  }

  Future<void> playWhistle() => _play(_whistlePlayer, 'sounds/whistle.mp3');
  Future<void> playWarning() => _play(_warningPlayer, 'sounds/warning.mp3');
  Future<void> playPrepare() => _play(_preparePlayer, 'sounds/prepare.mp3');
  Future<void> playPulseNormal() =>
      _play(_pulseNormalPlayer, 'sounds/pulse_normal.mp3');
  Future<void> playWork() => _play(_workPlayer, 'sounds/work.mp3');
  Future<void> playRest() => _play(_restPlayer, 'sounds/rest.mp3');
  Future<void> playMetronome() =>
      _play(_metronomePlayer, 'sounds/metronome.mp3');
  Future<void> playTenSeconds() =>
      _play(_tenSecondsPlayer, 'sounds/ten_seconds.mp3');
  Future<void> playStop() => _play(_stopPlayer, 'sounds/stop.mp3');

  void dispose() {
    _whistlePlayer.dispose();
    _warningPlayer.dispose();
    _preparePlayer.dispose();
    _pulseNormalPlayer.dispose();
    _workPlayer.dispose();
    _restPlayer.dispose();
    _metronomePlayer.dispose();
    _tenSecondsPlayer.dispose();
    _stopPlayer.dispose();
  }
}
