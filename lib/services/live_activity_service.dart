import 'package:flutter/foundation.dart';
import 'package:live_activities/live_activities.dart';

/// Service to handle iOS Live Activities & Dynamic Island.
/// Methods safely no-op on non-iOS platforms or older iOS versions.
class LiveActivityService {
  static final LiveActivityService instance = LiveActivityService._init();
  LiveActivityService._init();

  final LiveActivities _liveActivities = LiveActivities();
  String? _currentActivityId;

  bool get _isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS; // Only supported on iOS

  /// Initialize the service (can be called once at startup, optional).
  Future<void> init() async {
    if (!_isSupported) return;
    try {
      await _liveActivities.init(appGroupId: 'group.com.napnav.app');
    } catch (e) {
      debugPrint('LiveActivity init error: $e');
    }
  }

  /// Start a Live Activity when tracking begins.
  Future<void> startActivity({
    required String destName,
    required double distanceMeters,
    required int etaSeconds,
    required double progress, // 0.0 to 1.0
  }) async {
    if (!_isSupported) return;

    try {
      // The plugin internally checks if iOS >= 16.1 and if activities are enabled.
      // If not, it safely ignores or throws a minor error we catch.
      _currentActivityId = await _liveActivities.createActivity(
        'NapNavTracking',
        {
          'destName': destName,
          'distance': distanceMeters,
          'eta': etaSeconds,
          'progress': progress,
          'status': 'tracking',
        },
      );
      debugPrint('Started Live Activity: $_currentActivityId');
    } catch (e) {
      debugPrint('Failed to start Live Activity: $e');
    }
  }

  /// Update the active Live Activity with fresh location data.
  Future<void> updateActivity({
    required double distanceMeters,
    required int etaSeconds,
    required double speedKmh,
    required double progress,
  }) async {
    if (!_isSupported || _currentActivityId == null) return;

    try {
      await _liveActivities.updateActivity(
        _currentActivityId!,
        {
          'distance': distanceMeters,
          'eta': etaSeconds,
          'speed': speedKmh,
          'progress': progress,
          'status': 'tracking',
        },
      );
    } catch (e) {
      debugPrint('Failed to update Live Activity: $e');
    }
  }

  /// End the Live Activity (e.g., reached destination or user stopped).
  Future<void> endActivity() async {
    if (!_isSupported || _currentActivityId == null) return;

    try {
      await _liveActivities.endActivity(_currentActivityId!);
      _currentActivityId = null;
      debugPrint('Ended Live Activity');
    } catch (e) {
      debugPrint('Failed to end Live Activity: $e');
    }
  }
}
