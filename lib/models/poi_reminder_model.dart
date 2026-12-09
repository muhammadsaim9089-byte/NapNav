/// A Point-of-Interest reminder with soft-trigger geofence.
///
/// Unlike the main sleep alarm, this fires a high-priority system notification
/// and a soft chime exactly [triggerRadiusM] meters before the POI.
///
/// Use Case: "Remind me 300m before the pharmacy on University Road"
class PoiReminder {
  final int? id;
  final String name;
  final double lat;
  final double lng;

  /// Geofence trigger radius in meters (200–500m).
  final double triggerRadiusM;

  /// 'chime' | 'voice' | 'vibrate'
  final String reminderType;

  /// Whether this reminder is currently armed (active).
  final bool isActive;

  /// If true, the reminder re-arms after each trip ends.
  final bool isRecurring;

  final DateTime createdAt;

  /// Null until the reminder has been triggered at least once.
  final DateTime? triggeredAt;

  const PoiReminder({
    this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.triggerRadiusM = 300.0,
    this.reminderType = 'chime',
    this.isActive = true,
    this.isRecurring = false,
    required this.createdAt,
    this.triggeredAt,
  });

  /// Whether this POI has already fired in the current session.
  bool get hasTriggered => triggeredAt != null;

  PoiReminder copyWith({
    int? id,
    String? name,
    double? lat,
    double? lng,
    double? triggerRadiusM,
    String? reminderType,
    bool? isActive,
    bool? isRecurring,
    DateTime? createdAt,
    DateTime? triggeredAt,
  }) {
    return PoiReminder(
      id: id ?? this.id,
      name: name ?? this.name,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      triggerRadiusM: triggerRadiusM ?? this.triggerRadiusM,
      reminderType: reminderType ?? this.reminderType,
      isActive: isActive ?? this.isActive,
      isRecurring: isRecurring ?? this.isRecurring,
      createdAt: createdAt ?? this.createdAt,
      triggeredAt: triggeredAt ?? this.triggeredAt,
    );
  }

  /// Convert to SQLite-compatible map.
  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'lat': lat,
        'lng': lng,
        'trigger_radius_m': triggerRadiusM,
        'reminder_type': reminderType,
        'is_active': isActive ? 1 : 0,
        'is_recurring': isRecurring ? 1 : 0,
        'created_at': createdAt.millisecondsSinceEpoch,
        'triggered_at': triggeredAt?.millisecondsSinceEpoch,
      };

  /// Create from SQLite row.
  factory PoiReminder.fromMap(Map<String, dynamic> map) => PoiReminder(
        id: map['id'] as int?,
        name: map['name'] as String,
        lat: map['lat'] as double,
        lng: map['lng'] as double,
        triggerRadiusM: (map['trigger_radius_m'] as num?)?.toDouble() ?? 300.0,
        reminderType: map['reminder_type'] as String? ?? 'chime',
        isActive: (map['is_active'] as int?) == 1,
        isRecurring: (map['is_recurring'] as int?) == 1,
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
        triggeredAt: map['triggered_at'] != null
            ? DateTime.fromMillisecondsSinceEpoch(map['triggered_at'] as int)
            : null,
      );
}
