import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../utils/constants.dart';

/// Handles GPS location tracking, permissions, and position streams.
class LocationService {
  StreamSubscription<Position>? _positionSubscription;
  Position? _lastPosition;

  /// The most recent known position.
  Position? get lastPosition => _lastPosition;

  // ─── Permissions ───────────────────────────────────────

  /// Check and request location permissions.
  /// Returns true if at least foreground location is granted.
  Future<bool> checkAndRequestPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      debugPrint('❌ Location services are disabled');
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        debugPrint('❌ Location permission denied');
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      debugPrint('❌ Location permission permanently denied');
      return false;
    }

    return true;
  }

  /// Request "always" (background) location permission.
  /// Must be called after foreground permission is granted.
  Future<bool> requestBackgroundPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.whileInUse) {
      // On Android, we need to ask for "always" separately
      permission = await Geolocator.requestPermission();
    }

    return permission == LocationPermission.always;
  }

  // ─── Current Location ──────────────────────────────────

  /// Get the current device position (one‑shot).
  Future<Position?> getCurrentPosition() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      _lastPosition = position;
      return position;
    } catch (e) {
      debugPrint('⚠️ Error getting current position: $e');
      return _lastPosition; // return last known if available
    }
  }

  // ─── Location Stream ───────────────────────────────────

  /// Start listening to location updates.
  ///
  /// [distanceFilter] — minimum movement (meters) before an update fires.
  /// [onUpdate] — called with each new position.
  /// [onError] — called if GPS fails.
  void startTracking({
    int distanceFilter = AppDefaults.distanceFilterMid,
    required void Function(Position position) onUpdate,
    void Function(String error)? onError,
  }) {
    // Cancel any existing subscription
    stopTracking();

    // ── Platform-specific location settings ──────────────────────────────
    // iOS: Use AppleSettings to prevent the OS from pausing GPS in background.
    //      activityType.automotiveNavigation tells iOS this is active navigation
    //      so it keeps accuracy high and doesn't pause the stream.
    // Android: Standard LocationSettings works correctly with the foreground service.
    final LocationSettings settings;

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
        // Critical: allows location updates even when app is backgrounded
        allowBackgroundLocationUpdates: true,
        // Prevents iOS from auto-pausing GPS in tunnels / dead zones
        pauseLocationUpdatesAutomatically: false,
        // Shows the blue location indicator in the status bar (required by Apple)
        showBackgroundLocationIndicator: true,
        // Optimized for vehicles/transit — keeps accuracy high at speed
        activityType: ActivityType.automotiveNavigation,
      );
    } else {
      settings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
      );
    }

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen(
      (Position position) {
        _lastPosition = position;
        onUpdate(position);
      },
      onError: (error) {
        debugPrint('⚠️ Location stream error: $error');
        onError?.call(error.toString());
      },
    );

    debugPrint('📍 Tracking started (distanceFilter: ${distanceFilter}m, iOS-safe: ${!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS})');
  }

  /// Update the distance filter dynamically based on proximity.
  /// Call this when distance changes significantly.
  void updateDistanceFilter({
    required double distanceToDestination,
    required void Function(Position position) onUpdate,
    void Function(String error)? onError,
  }) {
    int newFilter;

    if (distanceToDestination > 5000) {
      newFilter = AppDefaults.distanceFilterFar;
    } else if (distanceToDestination > 2000) {
      newFilter = AppDefaults.distanceFilterMid;
    } else {
      newFilter = AppDefaults.distanceFilterNear;
    }

    // Restart stream with new filter
    startTracking(
      distanceFilter: newFilter,
      onUpdate: onUpdate,
      onError: onError,
    );
  }

  /// Stop listening to location updates.
  void stopTracking() {
    _positionSubscription?.cancel();
    _positionSubscription = null;
    debugPrint('⏹️ Tracking stopped');
  }

  /// Whether we are currently tracking.
  bool get isTracking => _positionSubscription != null;

  /// Clean up resources.
  void dispose() {
    stopTracking();
  }
}
