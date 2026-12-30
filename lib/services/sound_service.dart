import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Supported arcade sound effects synthesized procedurally in memory as PCM WAV.
enum SoundEffect {
  tradeOpen,
  profit,
  loss,
  liquidation,
  newsAlert,
  victory,
}

/// Pure Dart procedural synthesizer that builds valid 16-bit mono PCM WAV byte arrays
/// in memory with zero external audio asset dependencies.
class ProceduralWavGenerator {
  const ProceduralWavGenerator._();

  static const int sampleRate = 22050;
  static const int bitsPerSample = 16;
  static const int numChannels = 1;
  static const int wavHeaderSize = 44;

  /// Short, crisp rising technical blip (~80 ms) for opening a LONG/SHORT trade.
  static Uint8List buildTradeOpenWav() {
    const durationSec = 0.085;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Int16List(sampleCount);
    var phase = 0.0;

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      final progress = i / sampleCount;
      // Clean upward chirp from 560 Hz -> 1120 Hz
      final freq = 560.0 + 560.0 * progress;
      phase += 2.0 * pi * freq / sampleRate;

      final env = _adEnvelope(t, durationSec, attackSec: 0.006, releaseSec: 0.035);
      final signal = 0.72 * sin(phase) + 0.28 * sin(phase * 2.0);
      samples[i] = _toInt16(signal * env * 0.42);
    }
    return encodePcm16Wav(samples);
  }

  /// Bright ascending 3-note chord/arpeggio for closing a profitable trade.
  /// Pitch rises slightly higher for active win streaks (`winStreak >= 2`).
  static Uint8List buildProfitWav({int winStreak = 1}) {
    final streakBoostSteps = max(0, min(winStreak - 1, 6));
    final pitchMult = pow(1.059463094359, streakBoostSteps).toDouble();

    // C5 -> E5 -> G5 bright arcade triad
    final notes = <double>[
      523.25 * pitchMult,
      659.25 * pitchMult,
      783.99 * pitchMult,
    ];
    const noteStepSec = 0.062;
    const noteDurSec = 0.135;
    final totalDurationSec = noteStepSec * (notes.length - 1) + noteDurSec;
    final sampleCount = (sampleRate * totalDurationSec).round();
    final mix = Float64List(sampleCount);

    for (var n = 0; n < notes.length; n++) {
      final startSample = (n * noteStepSec * sampleRate).round();
      final noteSamples = (noteDurSec * sampleRate).round();
      final freq = notes[n];

      for (var j = 0; j < noteSamples; j++) {
        final idx = startSample + j;
        if (idx >= sampleCount) break;
        final t = j / sampleRate;
        final env = _adEnvelope(t, noteDurSec, attackSec: 0.008, releaseSec: 0.075);
        final wave = 0.78 * sin(2.0 * pi * freq * t) +
            0.22 * _triangleWave(freq * 2.0 * t);
        mix[idx] += wave * env * 0.34;
      }
    }

    return encodePcm16Wav(_floatToInt16(mix));
  }

  /// Short, lower descending tone (~175 ms) for closing a losing trade.
  static Uint8List buildLossWav() {
    const durationSec = 0.175;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Int16List(sampleCount);
    var phase = 0.0;

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      final progress = i / sampleCount;
      // Gentle downward drop from 330 Hz -> 195 Hz
      final freq = 330.0 - 135.0 * progress;
      phase += 2.0 * pi * freq / sampleRate;

      final env = _adEnvelope(t, durationSec, attackSec: 0.010, releaseSec: 0.085);
      final signal = 0.65 * sin(phase) + 0.35 * _triangleWave(phase / (2.0 * pi));
      samples[i] = _toInt16(signal * env * 0.44);
    }
    return encodePcm16Wav(samples);
  }

  /// Dramatic descending buzz/crash (~360 ms) for isolated or full liquidation.
  static Uint8List buildLiquidationWav() {
    const durationSec = 0.36;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Int16List(sampleCount);
    final rng = Random(42);
    var phase = 0.0;
    var subPhase = 0.0;

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      final progress = i / sampleCount;
      // Steep descending synth buzz from 230 Hz down to 48 Hz
      final freq = 230.0 * pow(0.21, progress).toDouble();
      phase += 2.0 * pi * freq / sampleRate;
      subPhase += 2.0 * pi * (freq * 0.5) / sampleRate;

      final env = _adEnvelope(t, durationSec, attackSec: 0.008, releaseSec: 0.16);
      final saw = _sawWave(phase / (2.0 * pi));
      final sub = sin(subPhase);
      final crashNoise = (rng.nextDouble() * 2.0 - 1.0) * (1.0 - progress * 0.65);

      final signal = 0.50 * saw + 0.30 * sub + 0.20 * crashNoise;
      samples[i] = _toInt16(signal * env * 0.50);
    }
    return encodePcm16Wav(samples);
  }

  /// Crisp two-beep radar/terminal alert (~175 ms) for incoming market news.
  static Uint8List buildNewsAlertWav() {
    const durationSec = 0.175;
    final sampleCount = (sampleRate * durationSec).round();
    final samples = Int16List(sampleCount);

    // Beep 1: 0.000..0.055s at 1046.5 Hz (C6), gap 0.055..0.095s, Beep 2: 0.095..0.170s at 1318.5 Hz (E6)
    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      double val = 0.0;
      if (t < 0.055) {
        final env = _adEnvelope(t, 0.055, attackSec: 0.005, releaseSec: 0.018);
        val = sin(2.0 * pi * 1046.50 * t) * env * 0.38;
      } else if (t >= 0.095 && t < 0.170) {
        final localT = t - 0.095;
        final env = _adEnvelope(localT, 0.075, attackSec: 0.005, releaseSec: 0.025);
        val = sin(2.0 * pi * 1318.51 * localT) * env * 0.42;
      }
      samples[i] = _toInt16(val);
    }
    return encodePcm16Wav(samples);
  }

  /// Festive ascending arcade fanfare (~620 ms) for reaching 1,000,000 EUR.
  static Uint8List buildVictoryWav() {
    // C5 -> E5 -> G5 -> C6 with warm fifth harmony on final note
    const notes = <({double start, double dur, double freq, double gain})>[
      (start: 0.00, dur: 0.13, freq: 523.25, gain: 0.32),
      (start: 0.10, dur: 0.13, freq: 659.25, gain: 0.34),
      (start: 0.20, dur: 0.15, freq: 783.99, gain: 0.36),
      (start: 0.31, dur: 0.31, freq: 1046.50, gain: 0.40),
      (start: 0.31, dur: 0.31, freq: 783.99, gain: 0.20),
      (start: 0.31, dur: 0.31, freq: 523.25, gain: 0.16),
    ];

    const totalDurationSec = 0.62;
    final sampleCount = (sampleRate * totalDurationSec).round();
    final mix = Float64List(sampleCount);

    for (final note in notes) {
      final startSample = (note.start * sampleRate).round();
      final noteSamples = (note.dur * sampleRate).round();

      for (var j = 0; j < noteSamples; j++) {
        final idx = startSample + j;
        if (idx >= sampleCount) break;
        final t = j / sampleRate;
        final env = _adEnvelope(
          t,
          note.dur,
          attackSec: 0.010,
          releaseSec: note.dur * 0.55,
        );
        final wave = 0.72 * sin(2.0 * pi * note.freq * t) +
            0.28 * _triangleWave(note.freq * t);
        mix[idx] += wave * env * note.gain;
      }
    }

    return encodePcm16Wav(_floatToInt16(mix));
  }

  /// Encodes 16-bit mono signed PCM samples into a complete RIFF/WAVE binary buffer.
  static Uint8List encodePcm16Wav(Int16List samples) {
    final dataSize = samples.length * 2;
    final totalSize = wavHeaderSize + dataSize;
    final byteData = ByteData(totalSize);

    // "RIFF" chunk descriptor
    _writeAscii(byteData, 0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    _writeAscii(byteData, 8, 'WAVE');

    // "fmt " subchunk
    _writeAscii(byteData, 12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little); // PCM subchunk size
    byteData.setUint16(20, 1, Endian.little); // AudioFormat = 1 (PCM)
    byteData.setUint16(22, numChannels, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(
      28,
      sampleRate * numChannels * (bitsPerSample ~/ 8),
      Endian.little,
    );
    byteData.setUint16(
      32,
      numChannels * (bitsPerSample ~/ 8),
      Endian.little,
    );
    byteData.setUint16(34, bitsPerSample, Endian.little);

    // "data" subchunk
    _writeAscii(byteData, 36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      byteData.setInt16(wavHeaderSize + i * 2, samples[i], Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  static void _writeAscii(ByteData target, int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      target.setUint8(offset + i, text.codeUnitAt(i));
    }
  }

  static double _adEnvelope(
    double t,
    double duration, {
    required double attackSec,
    required double releaseSec,
  }) {
    if (t < 0 || t >= duration) return 0.0;
    var amp = 1.0;
    if (attackSec > 0 && t < attackSec) {
      amp = t / attackSec;
    }
    final remaining = duration - t;
    if (releaseSec > 0 && remaining < releaseSec) {
      amp = min(amp, remaining / releaseSec);
    }
    return amp.clamp(0.0, 1.0);
  }

  static double _triangleWave(double cycles) {
    final frac = cycles - cycles.floorToDouble();
    return 4.0 * (frac - 0.5).abs() - 1.0;
  }

  static double _sawWave(double cycles) {
    final frac = cycles - cycles.floorToDouble();
    return 2.0 * frac - 1.0;
  }

  static Int16List _floatToInt16(Float64List buffer) {
    final result = Int16List(buffer.length);
    for (var i = 0; i < buffer.length; i++) {
      result[i] = _toInt16(buffer[i]);
    }
    return result;
  }

  static int _toInt16(double sample) {
    return (sample.clamp(-1.0, 1.0) * 32767.0).round();
  }
}

/// Manages procedural arcade audio playback, haptic feedback, and persisted mute state.
class SoundService extends ChangeNotifier {
  SoundService({
    this.enablePlatformAudio = true,
    this.enableHaptics = true,
    this.onPlayBytesOverride,
  })  : _tradeOpenWav = ProceduralWavGenerator.buildTradeOpenWav(),
        _lossWav = ProceduralWavGenerator.buildLossWav(),
        _liquidationWav = ProceduralWavGenerator.buildLiquidationWav(),
        _newsAlertWav = ProceduralWavGenerator.buildNewsAlertWav(),
        _victoryWav = ProceduralWavGenerator.buildVictoryWav();

  static const String mutePrefsKey = 'crypto_wave_sound_muted';
  static const int _playerPoolSize = 3;

  final bool enablePlatformAudio;
  final bool enableHaptics;
  final Future<void> Function(SoundEffect effect, Uint8List wavBytes)?
      onPlayBytesOverride;

  final Uint8List _tradeOpenWav;
  final Uint8List _lossWav;
  final Uint8List _liquidationWav;
  final Uint8List _newsAlertWav;
  final Uint8List _victoryWav;
  final Map<int, Uint8List> _profitWavCache = <int, Uint8List>{};

  final List<AudioPlayer> _playerPool = <AudioPlayer>[];
  int _nextPlayerIndex = 0;
  bool _isMuted = false;
  bool _disposed = false;
  Future<void> _persistQueue = Future<void>.value();

  /// Whether both arcade sound effects and haptics are currently muted.
  bool get isMuted => _isMuted;

  /// Waits for any queued mute preference writes to finish.
  Future<void> flushPreferences() => _persistQueue;

  /// Loads saved mute preference from SharedPreferences (defaults to unmuted).
  Future<void> loadMuteState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getBool(mutePrefsKey) ?? false;
      if (!_disposed && stored != _isMuted) {
        _isMuted = stored;
        notifyListeners();
      }
    } catch (_) {
      // Ignore storage errors silently so gameplay is never interrupted.
    }
  }

  /// Toggles muted state and persists it via SharedPreferences.
  Future<void> toggleMute() => setMuted(!_isMuted);

  /// Sets muted state explicitly and persists it via SharedPreferences.
  Future<void> setMuted(bool muted) async {
    if (_disposed || _isMuted == muted) return;
    _isMuted = muted;
    notifyListeners();
    _persistQueue = _persistQueue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(mutePrefsKey, muted);
      } catch (_) {
        // Ignore persistence errors silently.
      }
    });
    await _persistQueue;
  }

  Future<void> playTradeOpen() async {
    if (_isMuted || _disposed) return;
    await _triggerHaptic(HapticFeedback.lightImpact);
    await _playWav(SoundEffect.tradeOpen, _tradeOpenWav);
  }

  Future<void> playProfit({int winStreak = 1}) async {
    if (_isMuted || _disposed) return;
    final tier = max(1, min(winStreak, 7));
    final wav = _profitWavCache.putIfAbsent(
      tier,
      () => ProceduralWavGenerator.buildProfitWav(winStreak: tier),
    );
    await _triggerHaptic(HapticFeedback.mediumImpact);
    await _playWav(SoundEffect.profit, wav);
  }

  Future<void> playLoss() async {
    if (_isMuted || _disposed) return;
    await _triggerHaptic(HapticFeedback.lightImpact);
    await _playWav(SoundEffect.loss, _lossWav);
  }

  Future<void> playLiquidation() async {
    if (_isMuted || _disposed) return;
    await _triggerHaptic(HapticFeedback.heavyImpact);
    await _playWav(SoundEffect.liquidation, _liquidationWav);
  }

  Future<void> playNewsAlert() async {
    if (_isMuted || _disposed) return;
    await _triggerHaptic(HapticFeedback.selectionClick);
    await _playWav(SoundEffect.newsAlert, _newsAlertWav);
  }

  Future<void> playVictory() async {
    if (_isMuted || _disposed) return;
    await _triggerHaptic(HapticFeedback.heavyImpact);
    await _playWav(SoundEffect.victory, _victoryWav);
  }

  Future<void> _triggerHaptic(Future<void> Function() hapticFn) async {
    if (!enableHaptics || _isMuted) return;
    try {
      await hapticFn();
    } catch (_) {
      // Haptics may be unsupported on desktop or headless test bindings.
    }
  }

  Future<void> _playWav(SoundEffect effect, Uint8List wavBytes) async {
    if (_isMuted || _disposed) return;
    if (onPlayBytesOverride != null) {
      try {
        await onPlayBytesOverride!(effect, wavBytes);
      } catch (_) {}
      return;
    }
    if (!enablePlatformAudio) return;

    try {
      final player = _acquirePlayer();
      await player.stop();
      await player.play(BytesSource(wavBytes, mimeType: 'audio/wav'));
    } catch (_) {
      // Never crash on headless test runners or machines without audio hardware.
    }
  }

  AudioPlayer _acquirePlayer() {
    if (_playerPool.length < _playerPoolSize) {
      final player = AudioPlayer();
      unawaited(player.setReleaseMode(ReleaseMode.stop).catchError((_) {}));
      _playerPool.add(player);
      return player;
    }
    final player = _playerPool[_nextPlayerIndex % _playerPool.length];
    _nextPlayerIndex = (_nextPlayerIndex + 1) % _playerPool.length;
    return player;
  }

  @override
  void dispose() {
    _disposed = true;
    for (final player in _playerPool) {
      unawaited(player.dispose().catchError((_) {}));
    }
    _playerPool.clear();
    super.dispose();
  }
}
