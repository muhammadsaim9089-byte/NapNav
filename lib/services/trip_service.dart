import 'package:flutter/foundation.dart';
import '../models/waypoint_model.dart';
import 'distance_service.dart';

/// Manages the active multi-stop trip lifecycle.
/// Works alongside TripProvider (Riverpod) which holds the state.
/// This service handles the business logic: distance calculations,
/// waypoint advancement, and trip completion.
class TripService {
  TripRoute? _activeTrip;

  // ─── Trip Management ──────────────────────────────────────────────────────

  void startTrip(TripRoute trip) {
    _activeTrip = trip;
    debugPrint('🗺️ Trip started: ${trip.name} (${trip.totalStops} stops)');
  }

  void endTrip() {
    debugPrint('🗺️ Trip ended.');
    _activeTrip = null;
  }

  // ─── Current Waypoint Info ────────────────────────────────────────────────

  Waypoint? get currentWaypoint => _activeTrip?.currentWaypoint;
  bool get isLastWaypoint => _activeTrip?.isLastWaypoint ?? true;
  bool get hasActiveTrip => _activeTrip != null;
  String get progressLabel => _activeTrip?.progressLabel ?? '';
  int get totalStops => _activeTrip?.totalStops ?? 0;
  int get currentStopIndex => _activeTrip?.currentWaypointIndex ?? 0;

  /// All waypoints, both completed and remaining.
  List<Waypoint> get allWaypoints => _activeTrip?.waypoints ?? [];

  /// Remaining waypoints (not yet completed).
  List<Waypoint> get remainingWaypoints =>
      _activeTrip?.remainingWaypoints ?? [];

  // ─── Distance Calculations ────────────────────────────────────────────────

  /// Distance in meters from [currentLat]/[currentLng] to current waypoint.
  double distanceToCurrentWaypoint(double currentLat, double currentLng) {
    final wp = currentWaypoint;
    if (wp == null) return double.maxFinite;
    return DistanceService.calculateDistance(
      startLat: currentLat,
      startLng: currentLng,
      endLat: wp.lat,
      endLng: wp.lng,
    );
  }

  /// Whether the user has reached the trigger threshold for the current waypoint.
  bool shouldTriggerAlarm({
    required double currentDistance,
    required double velocityMps,
    required double minimumTriggerDistance,
    double targetWakeUpMinutes = 2.0,
  }) {
    final wp = currentWaypoint;
    if (wp == null) return false;

    // Use waypoint-specific alertDistance if set, else use minimumTriggerDistance
    final effectiveMin = wp.alertDistance > 0
        ? wp.alertDistance
        : minimumTriggerDistance;

    final dynamicDist = DistanceService.calculateDynamicTriggerDistance(
      velocityMps: velocityMps,
      targetWakeUpMinutes: targetWakeUpMinutes,
    );
    final actual = dynamicDist > effectiveMin ? dynamicDist : effectiveMin;
    return currentDistance <= actual;
  }

  /// Whether user is in the soft-wake zone (pre-alarm haptic) for current waypoint.
  bool isInSoftWakeZone({
    required double currentDistance,
    required double velocityMps,
    required double minimumTriggerDistance,
    double softWakeBuffer = 500.0,
    double targetWakeUpMinutes = 2.0,
  }) {
    final wp = currentWaypoint;
    if (wp == null) return false;

    final effectiveMin = wp.alertDistance > 0
        ? wp.alertDistance
        : minimumTriggerDistance;

    final dynamicDist = DistanceService.calculateDynamicTriggerDistance(
      velocityMps: velocityMps,
      targetWakeUpMinutes: targetWakeUpMinutes,
    );
    final actual = dynamicDist > effectiveMin ? dynamicDist : effectiveMin;
    return currentDistance <= (actual + softWakeBuffer);
  }

  // ─── Advance ──────────────────────────────────────────────────────────────

  /// Mark current waypoint complete, move to next.
  /// Returns true if there's a next stop.
  bool advanceToNextWaypoint() {
    final result = _activeTrip?.advanceToNext() ?? false;
    if (result) {
      debugPrint('🗺️ Advanced to waypoint ${_activeTrip?.currentWaypointIndex}');
    }
    return result;
  }
}
