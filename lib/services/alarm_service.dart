import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart' hide AVAudioSessionCategory;
import 'package:vibration/vibration.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'tone_generator.dart';

/// Manages the alarm: loud audio on loop + continuous vibration.
class AlarmService {
  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterTts _flutterTts = FlutterTts();
  bool _isPlaying = false;
  Timer? _rampTimer;

  /// Whether the alarm is currently active.
  bool get isPlaying => _isPlaying;

  Future<void> _configureAudioSession() async {
    if (kIsWeb) return;
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration(
      avAudioSessionCategory: AVAudioSessionCategory.playback,
      avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.duckOthers,
      avAudioSessionMode: AVAudioSessionMode.spokenAudio,
      avAudioSessionRouteSharingPolicy: AVAudioSessionRouteSharingPolicy.defaultPolicy,
      avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
      androidAudioAttributes: AndroidAudioAttributes(
        contentType: AndroidAudioContentType.speech,
        flags: AndroidAudioFlags.none,
        usage: AndroidAudioUsage.alarm,
      ),
      androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransientMayDuck,
      androidWillPauseWhenDucked: false,
    ));
    await session.setActive(true);
  }

  /// Start the alarm using the user's selected tone, preceded by a calm TTS announcement.
  Future<void> startAlarm(String destName) async {
    if (_isPlaying) return;

    try {
      // Get user's selected tone (or default)
      final prefs = await SharedPreferences.getInstance();
      final selectedToneId =
          prefs.getString('selected_tone') ?? ToneGenerator.defaultToneId;

      // Generate the tone WAV file if needed
      final tonePath = await ToneGenerator.generateTone(selectedToneId);

      _isPlaying = true;

      // 1. Configure audio ducking (lower Spotify/Music by ~70%)
      await _configureAudioSession();

      // 2. Clear any lingering audio states
      if (!kIsWeb) {
        await _audioPlayer.stop();
      }

      // 3. Play TTS Announcement
      final safeDest = destName.isNotEmpty ? destName : "your destination";
      
      // Wait for TTS to finish before ramping alarm
      await _flutterTts.setSpeechRate(0.5);
      await _flutterTts.setPitch(1.0);
      await _flutterTts.speak("Approaching $safeDest. Your stop is 2 minutes away.");
      await _flutterTts.awaitSpeakCompletion(true);
      
      if (!_isPlaying) return; // In case user instantly stopped it

      if (!kIsWeb && tonePath.isNotEmpty) {
        await _audioPlayer.setVolume(0.0);
        await _audioPlayer.setReleaseMode(ReleaseMode.loop);
        await _audioPlayer.play(DeviceFileSource(tonePath));
      }
      
      // 5. Ramp volume from 0.0 to 1.0 over 10 seconds
      int step = 0;
      _rampTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
        if (!_isPlaying) {
          timer.cancel();
          return;
        }
        step++;
        double currentVol = step * 0.05; // 20 steps (10 seconds) = 1.0 max
        if (currentVol >= 1.0) {
          currentVol = 1.0;
          timer.cancel();
        }
        _audioPlayer.setVolume(currentVol);
      });

      debugPrint('🔔 Alarm started (tone: $selectedToneId)');

      // Start vibration
      _startVibration();
    } catch (e) {
      debugPrint('⚠️ Error starting alarm: $e');
      _startVibration();
      _isPlaying = true;
    }
  }

  /// Preview a specific tone (for settings screen).
  Future<void> previewTone(String toneId) async {
    try {
      if (kIsWeb) return;
      await _audioPlayer.stop();
      final tonePath = await ToneGenerator.generateTone(toneId);
      await _audioPlayer.setVolume(0.8);
      await _audioPlayer.setReleaseMode(ReleaseMode.release); // play once
      await _audioPlayer.play(DeviceFileSource(tonePath));
    } catch (e) {
      debugPrint('⚠️ Error previewing tone: $e');
    }
  }

  /// Stop tone preview.
  Future<void> stopPreview() async {
    try {
      await _audioPlayer.stop();
    } catch (e) {
      debugPrint('⚠️ Error stopping preview: $e');
    }
  }

  /// Stop the alarm: stop audio + stop vibration.
  Future<void> stopAlarm() async {
    try {
      _rampTimer?.cancel();
      await _flutterTts.stop();
      await _audioPlayer.stop();
      
      // Release ducking so Spotify goes back up
      final session = await AudioSession.instance;
      await session.setActive(false);
      
      Vibration.cancel();
      _isPlaying = false;
      debugPrint('⏹️ Alarm stopped');
    } catch (e) {
      debugPrint('⚠️ Error stopping alarm: $e');
    }
  }

  /// Start a repeating vibration pattern.
  void _startVibration() async {
    try {
      bool? hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        Vibration.vibrate(
          pattern: [0, 1000, 500, 1000, 500, 1000, 500, 1000],
          repeat: 0,
        );
        debugPrint('📳 Vibration started');
      }
    } catch (e) {
      debugPrint('⚠️ Vibration error: $e');
    }
  }

  /// Triggers a gentle single haptic pulse for the Soft Wake phase.
  Future<void> triggerVibrationOnly() async {
    try {
      bool? hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        Vibration.vibrate(pattern: [0, 500, 200, 500]); // Two quick pulses
        debugPrint('💓 Soft Wake vibration triggered');
      }
    } catch (e) {
      debugPrint('⚠️ Soft Wake error: $e');
    }
  }

  /// Clean up resources.
  void dispose() {
    stopAlarm();
    _audioPlayer.dispose();
  }
}
