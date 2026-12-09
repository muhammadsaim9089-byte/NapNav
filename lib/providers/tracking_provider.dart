import 'package:flutter_riverpod/flutter_riverpod.dart';


/// State for tracking — shared between TrackingScreen and AlarmScreen.
class TrackingState {
  final double currentDistance;
  final double currentLat;
  final double currentLng;
  final double velocityMps;
  final double etaSeconds;
  final String gpsStatus;
  final int updateCount;
  final bool isTracking;
  final bool softWakeTriggered;

  const TrackingState({
    this.currentDistance = 0,
    this.currentLat = 0,
    this.currentLng = 0,
    this.velocityMps = 0,
    this.etaSeconds = -1,
    this.gpsStatus = 'Initializing...',
    this.updateCount = 0,
    this.isTracking = false,
    this.softWakeTriggered = false,
  });

  TrackingState copyWith({
    double? currentDistance,
    double? currentLat,
    double? currentLng,
    double? velocityMps,
    double? etaSeconds,
    String? gpsStatus,
    int? updateCount,
    bool? isTracking,
    bool? softWakeTriggered,
  }) {
    return TrackingState(
      currentDistance: currentDistance ?? this.currentDistance,
      currentLat: currentLat ?? this.currentLat,
      currentLng: currentLng ?? this.currentLng,
      velocityMps: velocityMps ?? this.velocityMps,
      etaSeconds: etaSeconds ?? this.etaSeconds,
      gpsStatus: gpsStatus ?? this.gpsStatus,
      updateCount: updateCount ?? this.updateCount,
      isTracking: isTracking ?? this.isTracking,
      softWakeTriggered: softWakeTriggered ?? this.softWakeTriggered,
    );
  }
}

class TrackingNotifier extends StateNotifier<TrackingState> {
  TrackingNotifier() : super(const TrackingState());

  void updateLocation({
    required double lat,
    required double lng,
    required double distance,
    required double velocity,
    required double eta,
  }) {
    state = state.copyWith(
      currentLat: lat,
      currentLng: lng,
      currentDistance: distance,
      velocityMps: velocity,
      etaSeconds: eta,
      gpsStatus: 'Excellent',
      updateCount: state.updateCount + 1,
    );
  }

  void setGpsStatus(String status) {
    state = state.copyWith(gpsStatus: status);
  }

  void setTracking(bool isTracking) {
    state = state.copyWith(isTracking: isTracking);
  }

  void setSoftWakeTriggered(bool triggered) {
    state = state.copyWith(softWakeTriggered: triggered);
  }

  void setDistance(double distance) {
    state = state.copyWith(currentDistance: distance);
  }

  void reset() {
    state = const TrackingState();
  }
}

final trackingProvider =
    StateNotifierProvider<TrackingNotifier, TrackingState>((ref) {
  return TrackingNotifier();
});
