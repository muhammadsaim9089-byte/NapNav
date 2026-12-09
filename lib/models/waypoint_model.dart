import 'dart:convert';

/// Represents a single stop/waypoint in a multi-stop trip.
class Waypoint {
  final String id;
  final double lat;
  final double lng;
  final String name;
  final double alertDistance; // Custom trigger distance for this waypoint
  bool isCompleted;
  final int order;

  Waypoint({
    required this.id,
    required this.lat,
    required this.lng,
    required this.name,
    this.alertDistance = 1000.0,
    this.isCompleted = false,
    required this.order,
  });

  /// Create a unique ID from timestamp + order.
  static String generateId() =>
      '${DateTime.now().millisecondsSinceEpoch}_${DateTime.now().microsecond}';

  Waypoint copyWith({
    String? id,
    double? lat,
    double? lng,
    String? name,
    double? alertDistance,
    bool? isCompleted,
    int? order,
  }) {
    return Waypoint(
      id: id ?? this.id,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      name: name ?? this.name,
      alertDistance: alertDistance ?? this.alertDistance,
      isCompleted: isCompleted ?? this.isCompleted,
      order: order ?? this.order,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'lat': lat,
        'lng': lng,
        'name': name,
        'alertDistance': alertDistance,
        'isCompleted': isCompleted,
        'order': order,
      };

  factory Waypoint.fromJson(Map<String, dynamic> json) => Waypoint(
        id: json['id'] as String,
        lat: (json['lat'] as num).toDouble(),
        lng: (json['lng'] as num).toDouble(),
        name: json['name'] as String,
        alertDistance: (json['alertDistance'] as num?)?.toDouble() ?? 1000.0,
        isCompleted: json['isCompleted'] as bool? ?? false,
        order: json['order'] as int,
      );
}

/// Represents a complete multi-stop trip (A → B → C → ... → Z).
class TripRoute {
  final List<Waypoint> waypoints;
  int currentWaypointIndex;
  final String name;
  final DateTime createdAt;

  TripRoute({
    required this.waypoints,
    this.currentWaypointIndex = 0,
    this.name = 'My Trip',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  /// The waypoint the user is currently traveling toward.
  Waypoint? get currentWaypoint =>
      currentWaypointIndex < waypoints.length
          ? waypoints[currentWaypointIndex]
          : null;

  /// Whether we're at the final destination.
  bool get isLastWaypoint => currentWaypointIndex >= waypoints.length - 1;

  /// Total number of waypoints.
  int get totalStops => waypoints.length;

  /// How many stops remain (including current).
  int get remainingStops => waypoints.length - currentWaypointIndex;

  /// Human-readable progress: "Stop 2/5"
  String get progressLabel =>
      'Stop ${currentWaypointIndex + 1}/$totalStops';

  /// Advance to the next waypoint. Returns true if there are more stops.
  bool advanceToNext() {
    if (!isLastWaypoint) {
      waypoints[currentWaypointIndex].isCompleted = true;
      currentWaypointIndex++;
      return true;
    }
    return false;
  }

  /// Get all remaining (incomplete) waypoints.
  List<Waypoint> get remainingWaypoints =>
      waypoints.where((w) => !w.isCompleted).toList();

  /// Get all completed waypoints.
  List<Waypoint> get completedWaypoints =>
      waypoints.where((w) => w.isCompleted).toList();

  Map<String, dynamic> toJson() => {
        'waypoints': waypoints.map((w) => w.toJson()).toList(),
        'currentWaypointIndex': currentWaypointIndex,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory TripRoute.fromJson(Map<String, dynamic> json) => TripRoute(
        waypoints: (json['waypoints'] as List)
            .map((w) => Waypoint.fromJson(w as Map<String, dynamic>))
            .toList(),
        currentWaypointIndex: json['currentWaypointIndex'] as int? ?? 0,
        name: json['name'] as String? ?? 'My Trip',
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'] as String)
            : null,
      );

  /// Serialize to JSON string.
  String toJsonString() => jsonEncode(toJson());

  /// Deserialize from JSON string.
  factory TripRoute.fromJsonString(String jsonStr) =>
      TripRoute.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);
}
