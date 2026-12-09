/// Caches morning route check results from the TomTom Traffic API.
///
/// Stored locally to avoid re-querying the same route on the same day
/// and to provide historical congestion data.
class TrafficAlert {
  final int? id;

  /// Foreign key to daily_paths table
  final int dailyPathId;

  /// Date this alert applies to: "2026-05-03"
  final String alertDate;

  /// 'clear' | 'moderate' | 'heavy'
  final String congestionLevel;

  /// Estimated delay in minutes vs. free-flow travel time
  final double delayMinutes;

  /// Suggested alternative route description (nullable)
  final String? altRouteDesc;

  /// Whether this alert was shown to the user
  final bool wasShown;

  final DateTime createdAt;

  const TrafficAlert({
    this.id,
    required this.dailyPathId,
    required this.alertDate,
    required this.congestionLevel,
    this.delayMinutes = 0.0,
    this.altRouteDesc,
    this.wasShown = false,
    required this.createdAt,
  });

  /// Whether this alert represents significant congestion.
  bool get isSignificant =>
      congestionLevel == 'moderate' || congestionLevel == 'heavy';

  /// Human-readable delay: "12 min delay"
  String get delayLabel => '${delayMinutes.round()} min delay';

  TrafficAlert copyWith({
    int? id,
    int? dailyPathId,
    String? alertDate,
    String? congestionLevel,
    double? delayMinutes,
    String? altRouteDesc,
    bool? wasShown,
    DateTime? createdAt,
  }) {
    return TrafficAlert(
      id: id ?? this.id,
      dailyPathId: dailyPathId ?? this.dailyPathId,
      alertDate: alertDate ?? this.alertDate,
      congestionLevel: congestionLevel ?? this.congestionLevel,
      delayMinutes: delayMinutes ?? this.delayMinutes,
      altRouteDesc: altRouteDesc ?? this.altRouteDesc,
      wasShown: wasShown ?? this.wasShown,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Convert to SQLite-compatible map.
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'daily_path_id': dailyPathId,
        'alert_date': alertDate,
        'congestion_level': congestionLevel,
        'delay_minutes': delayMinutes,
        'alt_route_desc': altRouteDesc,
        'was_shown': wasShown ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  /// Create from SQLite row.
  factory TrafficAlert.fromMap(Map<String, dynamic> map) => TrafficAlert(
        id: map['id'] as int?,
        dailyPathId: map['daily_path_id'] as int,
        alertDate: map['alert_date'] as String,
        congestionLevel: map['congestion_level'] as String,
        delayMinutes: (map['delay_minutes'] as num?)?.toDouble() ?? 0.0,
        altRouteDesc: map['alt_route_desc'] as String?,
        wasShown: (map['was_shown'] as int?) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
            map['created_at'] as int),
      );
}
