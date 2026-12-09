import 'dart:math';

/// Calculates geographic distances using the Haversine formula.
class DistanceService {
  /// Earth radius in meters
  static const double _earthRadiusMeters = 6371000;

  /// Calculate the distance in **meters** between two lat/lng points
  /// using the Haversine formula.
  ///
  /// This is more reliable than time-based estimates because it only
  /// depends on GPS coordinates, not speed.
  static double calculateDistance({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) {
    final double dLat = _toRadians(endLat - startLat);
    final double dLng = _toRadians(endLng - startLng);

    final double a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(startLat)) *
            cos(_toRadians(endLat)) *
            sin(dLng / 2) *
            sin(dLng / 2);

    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return _earthRadiusMeters * c; // distance in meters
  }

  /// Convert degrees to radians.
  static double _toRadians(double degrees) {
    return degrees * (pi / 180);
  }

  /// Check if a position is within the trigger threshold.
  ///
  /// Returns true if the distance is less than or equal to
  /// [thresholdMeters] (which should include the safety buffer).
  static bool isWithinThreshold({
    required double currentLat,
    required double currentLng,
    required double destLat,
    required double destLng,
    required double thresholdMeters,
  }) {
    final double distance = calculateDistance(
      startLat: currentLat,
      startLng: currentLng,
      endLat: destLat,
      endLng: destLng,
    );
    return distance <= thresholdMeters;
  }

  /// Format a distance in meters to a human‑readable string.
  /// e.g., 1500 → "1.5 km",  800 → "800 m"
  static String formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
    return '${meters.toInt()} m';
  }

  // ─── Phase 3: Advanced Core Logic (Velocity & ETA) ───

  /// Calculates the dynamic trigger distance based on current speed.
  /// Formula: d = v * t
  /// [velocityMps] = Speed in meters per second.
  /// [targetWakeUpMinutes] = Desired buffer time to wake up before arrival.
  static double calculateDynamicTriggerDistance({
    required double velocityMps,
    double targetWakeUpMinutes = 2.0,
  }) {
    // If stationary or moving extremely slowly, default to a minimum safety distance
    if (velocityMps < 1.0) {
      return 500.0; // 500 meters minimum
    }
    
    // d = v (m/s) * t (seconds)
    double targetSeconds = targetWakeUpMinutes * 60;
    return velocityMps * targetSeconds;
  }

  /// Calculates the estimated time of arrival (ETA) in seconds.
  /// Returns -1 if speed is too slow to calculate a meaningful ETA.
  static double calculateETASeconds({
    required double distanceMeters,
    required double velocityMps,
  }) {
    if (velocityMps < 0.5) return -1; // Not moving fast enough
    return distanceMeters / velocityMps;
  }
}
