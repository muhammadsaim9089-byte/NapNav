import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Generates WAV alarm tones programmatically — no external audio files needed.
///
/// Each tone is a unique combination of frequency, pattern, and rhythm
/// generated as a standard 16-bit PCM WAV file.
class ToneGenerator {
  static const int _sampleRate = 44100;
  static const int _bitsPerSample = 16;
  static const int _numChannels = 1;

  /// All available alarm presets.
  static List<AlarmTone> get presets => [
        AlarmTone(
          id: 'classic_alarm',
          name: 'Classic Alarm',
          icon: '⏰',
          description: 'Traditional beeping alarm',
        ),
        AlarmTone(
          id: 'rising_siren',
          name: 'Rising Siren',
          icon: '🚨',
          description: 'Escalating siren sweep',
        ),
        AlarmTone(
          id: 'gentle_wake',
          name: 'Gentle Wake',
          icon: '🌅',
          description: 'Soft pulsing tone',
        ),
        AlarmTone(
          id: 'emergency',
          name: 'Emergency',
          icon: '🚑',
          description: 'Urgent rapid beeping',
        ),
        AlarmTone(
          id: 'digital_beep',
          name: 'Digital Beep',
          icon: '📱',
          description: 'Sharp electronic pulses',
        ),
        AlarmTone(
          id: 'deep_buzz',
          name: 'Deep Buzz',
          icon: '🔊',
          description: 'Low rumbling vibration tone',
        ),
        AlarmTone(
          id: 'tri_tone',
          name: 'Tri-Tone',
          icon: '🎵',
          description: 'Three-note melodic pattern',
        ),
        AlarmTone(
          id: 'heartbeat',
          name: 'Heartbeat',
          icon: '💓',
          description: 'Rhythmic thumping pulse',
        ),
        AlarmTone(
          id: 'school_bell',
          name: 'School Bell',
          icon: '🔔',
          description: 'Classic ringing bell',
        ),
        AlarmTone(
          id: 'radar_ping',
          name: 'Radar Ping',
          icon: '📡',
          description: 'High-pitched sonar ping',
        ),
        AlarmTone(
          id: 'double_beep',
          name: 'Double Beep',
          icon: '🔂',
          description: 'Paired beep pattern',
        ),
        AlarmTone(
          id: 'escalating',
          name: 'Escalating',
          icon: '📈',
          description: 'Progressively louder and faster',
        ),
      ];

  /// Default tone ID
  static String get defaultToneId => 'classic_alarm';

  /// Generate a WAV file for the given tone and save to app directory.
  /// Returns the file path.
  static Future<String> generateTone(String toneId) async {
    if (kIsWeb) return '';

    try {
      final directory = await getApplicationDocumentsDirectory();
      final folder = Directory('${directory.path}/tones');
      if (!await folder.exists()) {
        await folder.create(recursive: true);
      }

      final filePath = '${folder.path}/$toneId.wav';
      final file = File(filePath);

      // Cache: only generate if it doesn't exist
      if (await file.exists()) {
        return filePath;
      }

      final wavData = _generateWavData(toneId);
      await file.writeAsBytes(wavData);
      debugPrint('🎵 Generated tone: $toneId -> $filePath');

      return filePath;
    } catch (e) {
      debugPrint('⚠️ Error generating $toneId: $e');
      return '';
    }
  }

  /// Generate all tones (call once at startup or in settings).
  static Future<void> generateAllTones() async {
    for (final preset in presets) {
      await generateTone(preset.id);
    }
    debugPrint('🎵 All ${presets.length} tones generated');
  }

  /// Generate the raw WAV byte data for a specific tone.
  static Uint8List _generateWavData(String toneId) {
    // Generate 3 seconds of audio (will loop in player)
    const double duration = 3.0;
    final int numSamples = (_sampleRate * duration).toInt();
    final samples = Float64List(numSamples);

    switch (toneId) {
      case 'classic_alarm':
        _generateClassicAlarm(samples, numSamples);
        break;
      case 'rising_siren':
        _generateRisingSiren(samples, numSamples);
        break;
      case 'gentle_wake':
        _generateGentleWake(samples, numSamples);
        break;
      case 'emergency':
        _generateEmergency(samples, numSamples);
        break;
      case 'digital_beep':
        _generateDigitalBeep(samples, numSamples);
        break;
      case 'deep_buzz':
        _generateDeepBuzz(samples, numSamples);
        break;
      case 'tri_tone':
        _generateTriTone(samples, numSamples);
        break;
      case 'heartbeat':
        _generateHeartbeat(samples, numSamples);
        break;
      case 'school_bell':
        _generateSchoolBell(samples, numSamples);
        break;
      case 'radar_ping':
        _generateRadarPing(samples, numSamples);
        break;
      case 'double_beep':
        _generateDoubleBeep(samples, numSamples);
        break;
      case 'escalating':
        _generateEscalating(samples, numSamples);
        break;
      default:
        _generateClassicAlarm(samples, numSamples);
    }

    return _samplesToWav(samples);
  }

  // ─── Tone Generators ─────────────────────────────────

  /// Classic alarm: 880Hz beeping (on 250ms, off 250ms)
  static void _generateClassicAlarm(Float64List samples, int numSamples) {
    const double freq = 880;
    const int onSamples = _sampleRate ~/ 4; // 250ms on
    const int cycleSamples = _sampleRate ~/ 2; // 500ms cycle

    for (int i = 0; i < numSamples; i++) {
      final int posInCycle = i % cycleSamples;
      if (posInCycle < onSamples) {
        final double t = i / _sampleRate;
        samples[i] = 0.8 * sin(2 * pi * freq * t);
        // Apply envelope to avoid clicks
        final double env = _envelope(posInCycle, onSamples);
        samples[i] *= env;
      }
    }
  }

  /// Rising siren: sweeps from 440Hz to 880Hz over 1.5s, repeats
  static void _generateRisingSiren(Float64List samples, int numSamples) {
    final int sweepSamples = (1.5 * _sampleRate).toInt();

    double phase = 0;
    for (int i = 0; i < numSamples; i++) {
      final int posInSweep = i % sweepSamples;
      final double progress = posInSweep / sweepSamples;
      final double freq = 440 + 440 * progress; // 440→880
      phase += 2 * pi * freq / _sampleRate;
      samples[i] = 0.7 * sin(phase);
    }
  }

  /// Gentle wake: 523Hz (C5) soft pulsing
  static void _generateGentleWake(Float64List samples, int numSamples) {
    const double freq = 523.25; // C5
    for (int i = 0; i < numSamples; i++) {
      final double t = i / _sampleRate;
      // Slow amplitude modulation (pulsing)
      final double amp = 0.3 + 0.3 * sin(2 * pi * 2 * t); // 2Hz pulse
      samples[i] = amp * sin(2 * pi * freq * t);
    }
  }

  /// Emergency: 1000Hz rapid beeping (100ms on, 100ms off)
  static void _generateEmergency(Float64List samples, int numSamples) {
    const double freq = 1000;
    const int onSamples = _sampleRate ~/ 10; // 100ms
    const int cycleSamples = _sampleRate ~/ 5; // 200ms

    for (int i = 0; i < numSamples; i++) {
      final int posInCycle = i % cycleSamples;
      if (posInCycle < onSamples) {
        final double t = i / _sampleRate;
        samples[i] = 0.9 * sin(2 * pi * freq * t);
        samples[i] *= _envelope(posInCycle, onSamples);
      }
    }
  }

  /// Digital beep: 1200Hz short bursts (80ms on, 400ms off)
  static void _generateDigitalBeep(Float64List samples, int numSamples) {
    const double freq = 1200;
    final int onSamples = (_sampleRate * 0.08).toInt();
    final int cycleSamples = (_sampleRate * 0.48).toInt();

    for (int i = 0; i < numSamples; i++) {
      final int posInCycle = i % cycleSamples;
      if (posInCycle < onSamples) {
        final double t = i / _sampleRate;
        // Square-ish wave for digital sound
        final double sine = sin(2 * pi * freq * t);
        samples[i] = 0.7 * (sine > 0 ? 0.8 : -0.8);
        samples[i] *= _envelope(posInCycle, onSamples);
      }
    }
  }

  /// Deep buzz: 220Hz low droning tone with vibrato
  static void _generateDeepBuzz(Float64List samples, int numSamples) {
    for (int i = 0; i < numSamples; i++) {
      final double t = i / _sampleRate;
      final double vibrato = 10 * sin(2 * pi * 5 * t); // 5Hz vibrato
      final double freq = 220 + vibrato;
      samples[i] = 0.6 * sin(2 * pi * freq * t);
      // Add harmonics for richness
      samples[i] += 0.2 * sin(2 * pi * freq * 2 * t);
    }
  }

  /// Tri-tone: 440/550/660Hz alternating pattern
  static void _generateTriTone(Float64List samples, int numSamples) {
    const List<double> freqs = [440, 550, 660];
    final int noteSamples = (_sampleRate * 0.3).toInt(); // 300ms per note
    final int gapSamples = (_sampleRate * 0.1).toInt(); // 100ms gap
    final int cycleSamples = (noteSamples + gapSamples) * 3;

    for (int i = 0; i < numSamples; i++) {
      final int posInCycle = i % cycleSamples;
      final int noteIndex = posInCycle ~/ (noteSamples + gapSamples);
      final int posInNote = posInCycle % (noteSamples + gapSamples);

      if (posInNote < noteSamples && noteIndex < 3) {
        final double t = i / _sampleRate;
        samples[i] = 0.7 * sin(2 * pi * freqs[noteIndex] * t);
        samples[i] *= _envelope(posInNote, noteSamples);
      }
    }
  }

  /// Heartbeat: double thump pattern
  static void _generateHeartbeat(Float64List samples, int numSamples) {
    const double freq = 60; // Very low frequency thump
    final int thumpSamples = (_sampleRate * 0.1).toInt();
    final int gap1 = (_sampleRate * 0.15).toInt();
    final int gap2 = (_sampleRate * 0.6).toInt();
    final int cycleSamples = thumpSamples * 2 + gap1 + gap2;

    for (int i = 0; i < numSamples; i++) {
      final int pos = i % cycleSamples;
      bool inThump = false;
      int thumpPos = 0;

      if (pos < thumpSamples) {
        inThump = true;
        thumpPos = pos;
      } else if (pos >= thumpSamples + gap1 &&
          pos < thumpSamples * 2 + gap1) {
        inThump = true;
        thumpPos = pos - thumpSamples - gap1;
      }

      if (inThump) {
        final double t = i / _sampleRate;
        final double env = exp(-thumpPos / (_sampleRate * 0.03));
        samples[i] = 0.9 * env * sin(2 * pi * freq * t);
        // Add mid-freq click
        samples[i] += 0.5 * env * sin(2 * pi * 440 * t);
      }
    }
  }

  /// School bell: 800Hz with slight detuned overtone for "ringing"
  static void _generateSchoolBell(Float64List samples, int numSamples) {
    final int ringSamples = (_sampleRate * 0.6).toInt();
    const int cycleSamples = _sampleRate; // 1 second cycle

    for (int i = 0; i < numSamples; i++) {
      final int posInCycle = i % cycleSamples;
      if (posInCycle < ringSamples) {
        final double t = i / _sampleRate;
        final double decay = exp(-posInCycle / (_sampleRate * 0.3));
        samples[i] = 0.6 * decay * sin(2 * pi * 800 * t);
        samples[i] += 0.3 * decay * sin(2 * pi * 1205 * t); // Slight detune
        samples[i] += 0.15 * decay * sin(2 * pi * 2400 * t);
      }
    }
  }

  /// Radar ping: 1500Hz quick ping with decay
  static void _generateRadarPing(Float64List samples, int numSamples) {
    final int pingSamples = (_sampleRate * 0.15).toInt();
    final int cycleSamples = (_sampleRate * 1.2).toInt();

    for (int i = 0; i < numSamples; i++) {
      final int posInCycle = i % cycleSamples;
      if (posInCycle < pingSamples) {
        final double t = i / _sampleRate;
        final double decay = exp(-posInCycle / (_sampleRate * 0.05));
        samples[i] = 0.8 * decay * sin(2 * pi * 1500 * t);
      }
    }
  }

  /// Double beep: 660Hz paired beep pattern
  static void _generateDoubleBeep(Float64List samples, int numSamples) {
    const double freq = 660;
    final int beepSamples = (_sampleRate * 0.12).toInt();
    final int gap1 = (_sampleRate * 0.1).toInt();
    final int gap2 = (_sampleRate * 0.5).toInt();
    final int cycleSamples = beepSamples * 2 + gap1 + gap2;

    for (int i = 0; i < numSamples; i++) {
      final int pos = i % cycleSamples;
      bool inBeep = false;
      int beepPos = 0;

      if (pos < beepSamples) {
        inBeep = true;
        beepPos = pos;
      } else if (pos >= beepSamples + gap1 &&
          pos < beepSamples * 2 + gap1) {
        inBeep = true;
        beepPos = pos - beepSamples - gap1;
      }

      if (inBeep) {
        final double t = i / _sampleRate;
        samples[i] = 0.8 * sin(2 * pi * freq * t);
        samples[i] *= _envelope(beepPos, beepSamples);
      }
    }
  }

  /// Escalating: 300→1200Hz with increasing tempo
  static void _generateEscalating(Float64List samples, int numSamples) {
    double phase = 0;
    for (int i = 0; i < numSamples; i++) {
      final double progress = i / numSamples;
      final double freq = 300 + 900 * progress; // 300→1200
      // Beep rate increases: 2Hz → 8Hz
      final double beepRate = 2 + 6 * progress;
      final double t = i / _sampleRate;
      final double beepEnv = (sin(2 * pi * beepRate * t) > 0) ? 1.0 : 0.0;
      phase += 2 * pi * freq / _sampleRate;
      samples[i] = 0.7 * beepEnv * sin(phase);
    }
  }

  // ─── Helpers ──────────────────────────────────────────

  /// Smooth envelope to avoid audio clicks at start/end of notes.
  static double _envelope(int position, int totalSamples) {
    const int fadeLen = 200; // ~4.5ms fade
    if (position < fadeLen) {
      return position / fadeLen;
    } else if (position > totalSamples - fadeLen) {
      return (totalSamples - position) / fadeLen;
    }
    return 1.0;
  }

  /// Convert float samples [-1.0, 1.0] to a valid WAV byte array.
  static Uint8List _samplesToWav(Float64List samples) {
    final int dataSize = samples.length * (_bitsPerSample ~/ 8);
    final int fileSize = 36 + dataSize;

    final ByteData header = ByteData(44);

    // RIFF header
    header.setUint8(0, 0x52); // R
    header.setUint8(1, 0x49); // I
    header.setUint8(2, 0x46); // F
    header.setUint8(3, 0x46); // F
    header.setUint32(4, fileSize, Endian.little);
    header.setUint8(8, 0x57); // W
    header.setUint8(9, 0x41); // A
    header.setUint8(10, 0x56); // V
    header.setUint8(11, 0x45); // E

    // fmt subchunk
    header.setUint8(12, 0x66); // f
    header.setUint8(13, 0x6D); // m
    header.setUint8(14, 0x74); // t
    header.setUint8(15, 0x20); // (space)
    header.setUint32(16, 16, Endian.little); // Subchunk1Size
    header.setUint16(20, 1, Endian.little); // AudioFormat (PCM)
    header.setUint16(22, _numChannels, Endian.little);
    header.setUint32(24, _sampleRate, Endian.little);
    header.setUint32(
        28,
        _sampleRate * _numChannels * (_bitsPerSample ~/ 8),
        Endian.little); // ByteRate
    header.setUint16(
        32, _numChannels * (_bitsPerSample ~/ 8), Endian.little); // BlockAlign
    header.setUint16(34, _bitsPerSample, Endian.little);

    // data subchunk
    header.setUint8(36, 0x64); // d
    header.setUint8(37, 0x61); // a
    header.setUint8(38, 0x74); // t
    header.setUint8(39, 0x61); // a
    header.setUint32(40, dataSize, Endian.little);

    // Convert samples to 16-bit PCM
    final pcmData = ByteData(dataSize);
    for (int i = 0; i < samples.length; i++) {
      final int sample =
          (samples[i].clamp(-1.0, 1.0) * 32767).toInt().clamp(-32768, 32767);
      pcmData.setInt16(i * 2, sample, Endian.little);
    }

    // Combine header + data
    final result = Uint8List(44 + dataSize);
    result.setRange(0, 44, header.buffer.asUint8List());
    result.setRange(44, 44 + dataSize, pcmData.buffer.asUint8List());

    return result;
  }
}

/// Represents one alarm tone preset.
class AlarmTone {
  final String id;
  final String name;
  final String icon;
  final String description;

  const AlarmTone({
    required this.id,
    required this.name,
    required this.icon,
    required this.description,
  });
}
