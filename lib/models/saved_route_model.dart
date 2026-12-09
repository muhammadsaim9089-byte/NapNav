import 'dart:convert';
import 'waypoint_model.dart';

/// Represents a route saved in the local database.
class SavedRoute {
  final int? id;
  final String name;
  final DateTime createdAt;
  final DateTime lastUsedAt;
  final int useCount;
  final List<Waypoint> waypoints;

  SavedRoute({
    this.id,
    required this.name,
    required this.createdAt,
    required this.lastUsedAt,
    this.useCount = 0,
    required this.waypoints,
  });

  /// The number of waypoints in this route.
  int get waypointCount => waypoints.length;

  /// Convert to a TripRoute (for active tracking).
  TripRoute toTripRoute() {
    // We need to clone the waypoints so we don't accidentally mutate the saved ones
    final clonedWaypoints = waypoints.map((w) => w.copyWith(isCompleted: false)).toList();
    return TripRoute(
      waypoints: clonedWaypoints,
      name: name,
    );
  }

  /// Create a SavedRoute from an active TripRoute.
  factory SavedRoute.fromTripRoute(TripRoute trip, String saveName) {
    // Clone and reset completion status
    final clonedWaypoints = trip.waypoints.map((w) {
      return w.copyWith(isCompleted: false);
    }).toList();

    return SavedRoute(
      name: saveName,
      createdAt: DateTime.now(),
      lastUsedAt: DateTime.now(),
      useCount: 0,
      waypoints: clonedWaypoints,
    );
  }

  SavedRoute copyWith({
    int? id,
    String? name,
    DateTime? createdAt,
    DateTime? lastUsedAt,
    int? useCount,
    List<Waypoint>? waypoints,
  }) {
    return SavedRoute(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      useCount: useCount ?? this.useCount,
      waypoints: waypoints ?? this.waypoints,
    );
  }

  /// Convert to map for SQLite insertion.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'created_at': createdAt.millisecondsSinceEpoch,
      'last_used_at': lastUsedAt.millisecondsSinceEpoch,
      'use_count': useCount,
      'waypoint_count': waypoints.length,
    };
  }

  /// Create from SQLite map. (Waypoints will be populated separately).
  factory SavedRoute.fromMap(Map<String, dynamic> map, {List<Waypoint> waypoints = const []}) {
    return SavedRoute(
      id: map['id'] as int?,
      name: map['name'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      lastUsedAt: DateTime.fromMillisecondsSinceEpoch(map['last_used_at'] as int),
      useCount: map['use_count'] as int? ?? 0,
      waypoints: waypoints,
    );
  }
}
