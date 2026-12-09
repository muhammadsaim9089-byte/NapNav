import 'package:flutter_riverpod/flutter_riverpod.dart';

class NotificationPayload {
  final double destLat;
  final double destLng;
  final String destName;

  NotificationPayload({
    required this.destLat,
    required this.destLng,
    required this.destName,
  });

  Map<String, dynamic> toMap() => {
        'destLat': destLat,
        'destLng': destLng,
        'destName': destName,
      };

  factory NotificationPayload.fromMap(Map<String, dynamic> map) => NotificationPayload(
        destLat: (map['destLat'] as num).toDouble(),
        destLng: (map['destLng'] as num).toDouble(),
        destName: map['destName'] as String,
      );
}

class NotificationLaunchNotifier extends StateNotifier<NotificationPayload?> {
  NotificationLaunchNotifier() : super(null);

  void setPayload(NotificationPayload? payload) {
    state = payload;
  }

  void clear() {
    state = null;
  }
}

final notificationLaunchProvider =
    StateNotifierProvider<NotificationLaunchNotifier, NotificationPayload?>((ref) {
  return NotificationLaunchNotifier();
});
