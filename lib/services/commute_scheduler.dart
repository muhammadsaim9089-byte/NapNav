import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/daily_path_model.dart';

/// Handles scheduling exact alarms/notifications for daily commutes.
class CommuteScheduler {
  static final _notificationsPlugin = FlutterLocalNotificationsPlugin();

  /// Schedules a native exact alarm/local notification for the next occurrence of a DailyPath.
  static Future<void> scheduleCommuteNotification(DailyPath path) async {
    final pathId = path.id;
    if (pathId == null) return;

    try {
      final now = DateTime.now();
      
      // Calculate days until next occurrence of path.dayOfWeek (1=Mon, 7=Sun)
      int daysUntil = path.dayOfWeek - now.weekday;
      
      // Check if time has already passed for today
      final isTodayTimePassed = now.hour > path.typicalDepartHour || 
          (now.hour == path.typicalDepartHour && now.minute >= path.typicalDepartMinute);

      if (daysUntil < 0 || (daysUntil == 0 && isTodayTimePassed)) {
        daysUntil += 7; // Target is next week
      }

      // Schedule suggestion 10 minutes BEFORE typical departure time
      final targetDateTime = DateTime(
        now.year,
        now.month,
        now.day,
        path.typicalDepartHour,
        path.typicalDepartMinute,
      ).add(Duration(days: daysUntil)).subtract(const Duration(minutes: 10));

      final scheduledTZDateTime = tz.TZDateTime.from(targetDateTime, tz.local);

      // JSON payload containing coordinates and destination details
      final payload = json.encode({
        'destLat': path.destLat,
        'destLng': path.destLng,
        'destName': path.routeName,
      });

      // Zoned schedule using DailyPath ID deterministically.
      // Replaces previous schedules with the same ID, preventing ghost alarms.
      await _notificationsPlugin.zonedSchedule(
        pathId,
        'Heading to ${path.routeName}?',
        'Time for your daily commute! Tap to start tracking.',
        scheduledTZDateTime,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'napnav_commute_suggestions',
            'Commute Suggestions',
            channelDescription: 'Proactive route suggestions based on daily commute patterns',
            importance: Importance.high,
            priority: Priority.high,
            showWhen: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );

      debugPrint('⏰ Scheduled commute notification for "${path.routeName}" at $targetDateTime (ID: $pathId)');
    } catch (e) {
      debugPrint('⚠️ Failed to schedule commute notification: $e');
    }
  }

  /// Cancels any scheduled notification for the given DailyPath.
  static Future<void> cancelCommuteNotification(int pathId) async {
    try {
      await _notificationsPlugin.cancel(pathId);
      debugPrint('⏰ Cancelled scheduled notification for DailyPath ID: $pathId');
    } catch (e) {
      debugPrint('⚠️ Failed to cancel notification: $e');
    }
  }
}
