import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

enum GameSound {
  engineIdle('engine_idle.ogg',
      'https://actions.google.com/sounds/v1/transportation/car_engine_idle.ogg'),
  carHorn('car_horn.ogg',
      'https://actions.google.com/sounds/v1/transportation/car_horn.ogg'),
  crashImpact('crash_impact.ogg',
      'https://actions.google.com/sounds/v1/impacts/crash.ogg'),
  brakeScreech('brake_screech.ogg',
      'https://actions.google.com/sounds/v1/transportation/tires_squealing.ogg'),
  gearShift('gear_shift.wav', ''),
  engineStall('engine_stall.wav', ''),
  uiClick('ui_click.wav', '');

  final String fileName;
  final String remoteUrl;
  const GameSound(this.fileName, this.remoteUrl);
}

class AudioCacheService {
  static final AudioCacheService _instance = AudioCacheService._internal();
  factory AudioCacheService() => _instance;
  AudioCacheService._internal();

  final Map<GameSound, String> _localPaths = {};
  final Map<GameSound, Uint8List> _webMemoryBytes = {};

  final AudioPlayer _enginePlayer = AudioPlayer();
  final AudioPlayer _sfxPlayer = AudioPlayer();
  final AudioPlayer _crashPlayer = AudioPlayer();

  final ValueNotifier<double> downloadProgress = ValueNotifier(0.0);
  final ValueNotifier<String> statusMessage =
      ValueNotifier('Checking local sound cache...');

  bool _initialized = false;
  bool _enginePlaying = false;
  bool _muted = false;
  DateTime _lastRateUpdate = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastBrakeTime = DateTime.fromMillisecondsSinceEpoch(0);

  bool get isInitialized => _initialized;
  bool get isMuted => _muted;

  double _lastAppliedRate = -1.0;
  double _lastAppliedVol = -1.0;


  Future<void> initializeAndCacheSounds() async {
    if (_initialized) return;

    final total = GameSound.values.length;

    // Chrome / Flutter Web path: no dart:io or path_provider
    if (kIsWeb) {
      for (int i = 0; i < total; i++) {
        final sound = GameSound.values[i];
        statusMessage.value = 'Preparing web audio: ${sound.name}...';
        _webMemoryBytes[sound] = _synthesizeFallbackWav(sound);
        downloadProgress.value = (i + 1) / total;
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }

      try {
        await _enginePlayer.setReleaseMode(ReleaseMode.loop);
        await _sfxPlayer.setReleaseMode(ReleaseMode.stop);
        await _crashPlayer.setReleaseMode(ReleaseMode.stop);
      } catch (_) {}

      statusMessage.value = 'Audio ready';
      _initialized = true;
      return;
    }

    // Android / iOS / Desktop path: download once and cache on local disk
    try {
      final audioContext = AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.game,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.ambient,
          options: {AVAudioSessionOptions.mixWithOthers},
        ),
      );
      await AudioPlayer.global.setAudioContext(audioContext);
    } catch (_) {}

    final docsDir = await getApplicationDocumentsDirectory();
    final soundsDir = Directory('${docsDir.path}/gearzero_sounds');
    if (!soundsDir.existsSync()) {
      soundsDir.createSync(recursive: true);
    }

    for (int i = 0; i < total; i++) {
      final sound = GameSound.values[i];
      final targetFile = File('${soundsDir.path}/${sound.fileName}');
      final fallbackWav = File(
        '${soundsDir.path}/${sound.name}_fallback.wav',
      );

      if (targetFile.existsSync() && targetFile.lengthSync() > 1000) {
        _localPaths[sound] = targetFile.path;
        statusMessage.value = 'Loaded cached ${sound.name}';
      } else if (fallbackWav.existsSync() && fallbackWav.lengthSync() > 1000) {
        _localPaths[sound] = fallbackWav.path;
        statusMessage.value = 'Loaded cached ${sound.name}';
      } else {
        bool downloaded = false;
        if (sound.remoteUrl.isNotEmpty) {
          statusMessage.value = 'Downloading ${sound.name}...';
          try {
            final res = await http
                .get(Uri.parse(sound.remoteUrl))
                .timeout(const Duration(seconds: 5));
            if (res.statusCode == 200 && res.bodyBytes.length > 1000) {
              await targetFile.writeAsBytes(res.bodyBytes, flush: true);
              _localPaths[sound] = targetFile.path;
              downloaded = true;
            }
          } catch (_) {
            downloaded = false;
          }
        }

        if (!downloaded) {
          statusMessage.value = 'Generating local ${sound.name}...';
          final wavBytes = _synthesizeFallbackWav(sound);
          final outFile = sound.remoteUrl.isEmpty ? targetFile : fallbackWav;
          await outFile.writeAsBytes(wavBytes, flush: true);
          _localPaths[sound] = outFile.path;
        }
      }

      downloadProgress.value = (i + 1) / total;
    }

    try {
      await _enginePlayer.setReleaseMode(ReleaseMode.loop);
      await _sfxPlayer.setReleaseMode(ReleaseMode.stop);
      await _crashPlayer.setReleaseMode(ReleaseMode.stop);
    } catch (_) {}

    statusMessage.value = 'Audio ready';
    _initialized = true;
  }

  Source? _sourceFor(GameSound sound) {
    if (kIsWeb) {
      final bytes = _webMemoryBytes[sound];
      if (bytes == null) return null;
      return BytesSource(bytes, mimeType: 'audio/wav');
    }
    final path = _localPaths[sound];
    if (path == null) return null;
    return DeviceFileSource(path);
  }

  void toggleMute() {
    _muted = !_muted;
    try {
      if (_muted) {
        _enginePlayer.setVolume(0);
      } else if (_enginePlaying) {
        _enginePlayer.setVolume(0.45);
      }
    } catch (_) {}
  }

  Future<void> startEngineLoop() async {
    if (!_initialized || _enginePlaying) return;
    final src = _sourceFor(GameSound.engineIdle);
    if (src == null) return;
    try {
      await _enginePlayer.setVolume(_muted ? 0 : 0.35);
      await _enginePlayer.play(src);
      _enginePlaying = true;
    } catch (_) {}
  }

  Future<void> stopEngineLoop() async {
    if (!_enginePlaying) return;
    try {
      await _enginePlayer.stop();
    } catch (_) {}
    _enginePlaying = false;
  }

  /// Dynamically modulates engine pitch & volume based on live RPM
  
  /// Dynamically modulates engine pitch & volume based on live RPM
  void updateEngineRpm(double rpm, bool isStalled) {
    if (!_enginePlaying || _muted) return;
    final now = DateTime.now();
    if (now.difference(_lastRateUpdate).inMilliseconds < 220) return;
    _lastRateUpdate = now;

    try {
      if (isStalled) {
        if (_lastAppliedVol != 0.0) {
          _lastAppliedVol = 0.0;
          _enginePlayer.setVolume(0.0);
        }
        return;
      }

      final normalizedRpm = ((rpm - 750) / 5750).clamp(0.0, 1.0);
      final rate = (0.78 + normalizedRpm * 1.15).clamp(0.75, 2.0);
      final volume = (0.28 + normalizedRpm * 0.42).clamp(0.25, 0.72);

      if ((rate - _lastAppliedRate).abs() >= 0.05) {
        _lastAppliedRate = rate;
        _enginePlayer.setPlaybackRate(rate);
      }
      if ((volume - _lastAppliedVol).abs() >= 0.04) {
        _lastAppliedVol = volume;
        _enginePlayer.setVolume(volume);
      }
    } catch (_) {}
  }

  Future<void> playSfx(GameSound sound, {double volume = 0.8}) async {
    if (!_initialized || _muted) return;
    final src = _sourceFor(sound);
    if (src == null) return;

    if (sound == GameSound.brakeScreech) {
      final now = DateTime.now();
      if (now.difference(_lastBrakeTime).inMilliseconds < 650) return;
      _lastBrakeTime = now;
    }

    try {
      final player =
          sound == GameSound.crashImpact ? _crashPlayer : _sfxPlayer;
      await player.stop();
      await player.setVolume(volume.clamp(0.0, 1.0));
      await player.play(src);
    } catch (_) {}
  }

  /// Generates realistic procedural PCM 16-bit WAV audio
  Uint8List _synthesizeFallbackWav(GameSound sound) {
    const int sampleRate = 22050;
    final double durationSec = switch (sound) {
      GameSound.engineIdle => 1.5,
      GameSound.carHorn => 0.45,
      GameSound.crashImpact => 0.55,
      GameSound.brakeScreech => 0.40,
      GameSound.gearShift => 0.14,
      GameSound.engineStall => 0.42,
      GameSound.uiClick => 0.06,
    };

    final int numSamples = (sampleRate * durationSec).round();
    final samples = Int16List(numSamples);
    final rng = Random(sound.index + 42);

    for (int i = 0; i < numSamples; i++) {
      final t = i / sampleRate;
      final env = (1.0 - (i / numSamples)).clamp(0.0, 1.0);
      double v = 0;

      switch (sound) {
        case GameSound.engineIdle:
          v = 0.42 * sin(2 * pi * 54 * t) +
              0.28 * sin(2 * pi * 108 * t) +
              0.15 * sin(2 * pi * 162 * t) +
              0.08 * (rng.nextDouble() * 2 - 1);
          break;
        case GameSound.carHorn:
          final hornEnv = t < 0.03 ? t / 0.03 : (env < 0.1 ? env / 0.1 : 1.0);
          v = hornEnv *
              (0.45 * sin(2 * pi * 349.2 * t) +
                  0.45 * sin(2 * pi * 440.0 * t));
          break;
        case GameSound.crashImpact:
          final decay = exp(-t * 6.5);
          v = decay *
              (0.6 * sin(2 * pi * (95 - 45 * t) * t) +
                  0.55 * (rng.nextDouble() * 2 - 1));
          break;
        case GameSound.brakeScreech:
          final mod = 0.7 + 0.3 * sin(2 * pi * 18 * t);
          v = env *
              mod *
              (0.35 * sin(2 * pi * 1420 * t) +
                  0.25 * sin(2 * pi * 1890 * t) +
                  0.15 * (rng.nextDouble() * 2 - 1));
          break;
        case GameSound.gearShift:
          final click1 = exp(-t * 55) * sin(2 * pi * 520 * t);
          final click2 =
              t > 0.055 ? exp(-(t - 0.055) * 65) * sin(2 * pi * 780 * t) : 0.0;
          v = 0.75 * (click1 + click2);
          break;
        case GameSound.engineStall:
          final freq = 75 * (1 - 0.65 * (t / durationSec));
          final sputter = 0.5 + 0.5 * sin(2 * pi * 14 * t);
          v = env * sputter * 0.65 * sin(2 * pi * freq * t);
          break;
        case GameSound.uiClick:
          v = exp(-t * 80) * 0.5 * sin(2 * pi * 960 * t);
          break;
      }

      samples[i] = (v.clamp(-1.0, 1.0) * 28000).round();
    }

    return _encodePcm16Wav(samples, sampleRate);
  }

  Uint8List _encodePcm16Wav(Int16List samples, int sampleRate) {
    final byteData = ByteData(44 + samples.length * 2);
    void writeStr(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        byteData.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeStr(0, 'RIFF');
    byteData.setUint32(4, 36 + samples.length * 2, Endian.little);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little);
    byteData.setUint16(22, 1, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);
    writeStr(36, 'data');
    byteData.setUint32(40, samples.length * 2, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      byteData.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return byteData.buffer.asUint8List();
  }
}