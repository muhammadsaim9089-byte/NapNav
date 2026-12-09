import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/waypoint_model.dart';

/// State of the current multi-stop trip.
class TripState {
  final TripRoute? activeTrip;
  final bool isActive;

  const TripState({
    this.activeTrip,
    this.isActive = false,
  });

  /// Convenience: current waypoint being tracked to.
  Waypoint? get currentWaypoint => activeTrip?.currentWaypoint;

  /// Whether there are more stops after the current one.
  bool get hasMoreStops => activeTrip != null && !activeTrip!.isLastWaypoint;

  /// "Stop 1/3" or empty.
  String get progressLabel => activeTrip?.progressLabel ?? '';

  /// Total number of stops.
  int get totalStops => activeTrip?.totalStops ?? 0;

  TripState copyWith({TripRoute? activeTrip, bool? isActive}) {
    return TripState(
      activeTrip: activeTrip ?? this.activeTrip,
      isActive: isActive ?? this.isActive,
    );
  }
}

class TripNotifier extends StateNotifier<TripState> {
  TripNotifier() : super(const TripState());

  /// Start a new trip with the given waypoints (ordered A → Z).
  void startTrip(TripRoute trip) {
    state = TripState(activeTrip: trip, isActive: true);
  }

  /// Mark the current waypoint complete and advance to the next.
  /// Returns true if there's a next stop, false if trip is complete.
  bool advanceToNextWaypoint() {
    final trip = state.activeTrip;
    if (trip == null) return false;
    final hasMore = trip.advanceToNext();
    // Trigger state rebuild
    state = state.copyWith(activeTrip: trip);
    return hasMore;
  }

  /// Completely end the trip.
  void endTrip() {
    state = const TripState();
  }

  /// Create a single-destination trip from a single lat/lng  
  /// (compatibility shim for existing HomeScreen flow).
  void startSingleDestination({
    required double lat,
    required double lng,
    required String name,
    double alertDistance = 1000.0,
  }) {
    final waypoint = Waypoint(
      id: Waypoint.generateId(),
      lat: lat,
      lng: lng,
      name: name,
      alertDistance: alertDistance,
      order: 0,
    );
    startTrip(TripRoute(waypoints: [waypoint], name: name));
  }
}

/// Global provider for multi-stop trip management.
final tripProvider =
    StateNotifierProvider<TripNotifier, TripState>((ref) {
  return TripNotifier();
});
