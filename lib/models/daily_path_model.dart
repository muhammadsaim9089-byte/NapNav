/// Represents a frequently traveled route detected by the Route Learning Engine.
///
/// Stores time clusters (typical departure/arrival) and trip frequency
/// to power the Predictive Route Intelligence feature.
///
/// Example: "Home → University" — departs Mon-Fri at ~7:15 AM, arrives ~7:45 AM
class DailyPath {
  final int? id;
  final String routeName;
  final double originLat;
  final double originLng;
  final double destLat;
  final double destLng;

  /// ISO day of week: 1=Monday, 7=Sunday
  final int dayOfWeek;

  /// Clustered typical departure time
  final int typicalDepartHour;   // 0–23
  final int typicalDepartMinute; // 0–59

  /// Clustered typical arrival time
  final int typicalArriveHour;
  final int typicalArriveMinute;

  /// How many times this exact path has been traveled
  final int tripCount;

  /// Last time this path was used (epoch ms)
  final DateTime lastTraveled;

  /// Rolling average trip duration in minutes
  final double? avgDurationMin;

  /// Whether the user has enabled detection for this path
  final bool isActive;

  const DailyPath({
    this.id,
    required this.routeName,
    required this.originLat,
    required this.originLng,
    required this.destLat,
    required this.destLng,
    required this.dayOfWeek,
    required this.typicalDepartHour,
    required this.typicalDepartMinute,
    required this.typicalArriveHour,
    required this.typicalArriveMinute,
    this.tripCount = 1,
    required this.lastTraveled,
    this.avgDurationMin,
    this.isActive = true,
  });

  /// Human-readable departure time: "7:15 AM"
  String get departureTimeLabel {
    final hour = typicalDepartHour % 12 == 0 ? 12 : typicalDepartHour % 12;
    final period = typicalDepartHour < 12 ? 'AM' : 'PM';
    final min = typicalDepartMinute.toString().padLeft(2, '0');
    return '$hour:$min $period';
  }

  /// Human-readable day: "Monday", "Tuesday", etc.
  String get dayLabel {
    const days = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[dayOfWeek.clamp(1, 7)];
  }

  DailyPath copyWith({
    int? id,
    String? routeName,
    double? originLat,
    double? originLng,
    double? destLat,
    double? destLng,
    int? dayOfWeek,
    int? typicalDepartHour,
    int? typicalDepartMinute,
    int? typicalArriveHour,
    int? typicalArriveMinute,
    int? tripCount,
    DateTime? lastTraveled,
    double? avgDurationMin,
    bool? isActive,
  }) {
    return DailyPath(
      id: id ?? this.id,
      routeName: routeName ?? this.routeName,
      originLat: originLat ?? this.originLat,
      originLng: originLng ?? this.originLng,
      destLat: destLat ?? this.destLat,
      destLng: destLng ?? this.destLng,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      typicalDepartHour: typicalDepartHour ?? this.typicalDepartHour,
      typicalDepartMinute: typicalDepartMinute ?? this.typicalDepartMinute,
      typicalArriveHour: typicalArriveHour ?? this.typicalArriveHour,
      typicalArriveMinute: typicalArriveMinute ?? this.typicalArriveMinute,
      tripCount: tripCount ?? this.tripCount,
      lastTraveled: lastTraveled ?? this.lastTraveled,
      avgDurationMin: avgDurationMin ?? this.avgDurationMin,
      isActive: isActive ?? this.isActive,
    );
  }

  /// Convert to SQLite-compatible map.
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'route_name': routeName,
        'origin_lat': originLat,
        'origin_lng': originLng,
        'dest_lat': destLat,
        'dest_lng': destLng,
        'day_of_week': dayOfWeek,
        'typical_depart_hour': typicalDepartHour,
        'typical_depart_minute': typicalDepartMinute,
        'typical_arrive_hour': typicalArriveHour,
        'typical_arrive_minute': typicalArriveMinute,
        'trip_count': tripCount,
        'last_traveled': lastTraveled.millisecondsSinceEpoch,
        'avg_duration_min': avgDurationMin,
        'is_active': isActive ? 1 : 0,
      };

  /// Create from SQLite row.
  factory DailyPath.fromMap(Map<String, dynamic> map) => DailyPath(
        id: map['id'] as int?,
        routeName: map['route_name'] as String,
        originLat: (map['origin_lat'] as num).toDouble(),
        originLng: (map['origin_lng'] as num).toDouble(),
        destLat: (map['dest_lat'] as num).toDouble(),
        destLng: (map['dest_lng'] as num).toDouble(),
        dayOfWeek: map['day_of_week'] as int,
        typicalDepartHour: map['typical_depart_hour'] as int,
        typicalDepartMinute: map['typical_depart_minute'] as int,
        typicalArriveHour: map['typical_arrive_hour'] as int,
        typicalArriveMinute: map['typical_arrive_minute'] as int,
        tripCount: map['trip_count'] as int? ?? 1,
        lastTraveled: DateTime.fromMillisecondsSinceEpoch(
            map['last_traveled'] as int),
        avgDurationMin: (map['avg_duration_min'] as num?)?.toDouble(),
        isActive: (map['is_active'] as int?) == 1,
      );
}
