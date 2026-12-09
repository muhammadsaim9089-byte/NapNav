import 'package:flutter/foundation.dart';
import '../models/daily_path_model.dart';
import 'database_service.dart';
import 'distance_service.dart';
import 'commute_scheduler.dart';

/// Engine to automatically learn user commute patterns.
///
/// Analyzes successful trips and clusters them into DailyPath entries.
class RouteLearningService {
  /// Analyzes a completed trip and learns the route pattern.
  static Future<void> learnTrip({
    required String name,
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    required DateTime startTime,
    required DateTime endTime,
  }) async {
    try {
      final now = DateTime.now();
      final dayOfWeek = now.weekday; // 1 = Monday, 7 = Sunday
      final tripDuration = endTime.difference(startTime).inMinutes.toDouble();

      // Fetch all learned paths for this day of the week
      final existingPaths = await DatabaseService.instance.fetchPathsForDay(dayOfWeek);

      DailyPath? matchedPath;

      for (final path in existingPaths) {
        final distOrigin = DistanceService.calculateDistance(
          startLat: originLat,
          startLng: originLng,
          endLat: path.originLat,
          endLng: path.originLng,
        );

        final distDest = DistanceService.calculateDistance(
          startLat: destLat,
          startLng: destLng,
          endLat: path.destLat,
          endLng: path.destLng,
        );

        // If start and end are within 500m of an existing path, it's a match
        if (distOrigin <= 500.0 && distDest <= 500.0) {
          matchedPath = path;
          break;
        }
      }

      if (matchedPath != null) {
        // Update existing path's time cluster using weighted averages
        final count = matchedPath.tripCount;
        
        final currentDepartHour = startTime.hour;
        final currentDepartMinute = startTime.minute;
        final currentArriveHour = endTime.hour;
        final currentArriveMinute = endTime.minute;

        // Weighted rolling average calculation
        final avgDepartMinTotal = ((matchedPath.typicalDepartHour * 60 + matchedPath.typicalDepartMinute) * count + 
                                  (currentDepartHour * 60 + currentDepartMinute)) ~/ (count + 1);
        
        final avgArriveMinTotal = ((matchedPath.typicalArriveHour * 60 + matchedPath.typicalArriveMinute) * count + 
                                  (currentArriveHour * 60 + currentArriveMinute)) ~/ (count + 1);

        final newDepartHour = avgDepartMinTotal ~/ 60;
        final newDepartMin = avgDepartMinTotal % 60;

        final newArriveHour = avgArriveMinTotal ~/ 60;
        final newArriveMin = avgArriveMinTotal % 60;

        final double oldDuration = matchedPath.avgDurationMin ?? tripDuration;
        final double newAvgDuration = (oldDuration * count + tripDuration) / (count + 1);

        await DatabaseService.instance.updateDailyPathCluster(
          id: matchedPath.id!,
          newDepartHour: newDepartHour,
          newDepartMinute: newDepartMin,
          newArriveHour: newArriveHour,
          newArriveMinute: newArriveMin,
          newAvgDuration: newAvgDuration,
        );
        debugPrint('🎓 Learned Route: Updated commute pattern "${matchedPath.routeName}" (Trip Count: ${count + 1})');

        // Fetch updated path and schedule/reschedule native exact notification alarm
        final updatedPath = await DatabaseService.instance.fetchDailyPathById(matchedPath.id!);
        if (updatedPath != null) {
          await CommuteScheduler.scheduleCommuteNotification(updatedPath);
        }
      } else {
        // Create new learned route pattern
        final newPath = DailyPath(
          routeName: name.isNotEmpty ? name : 'Commute Commute',
          originLat: originLat,
          originLng: originLng,
          destLat: destLat,
          destLng: destLng,
          dayOfWeek: dayOfWeek,
          typicalDepartHour: startTime.hour,
          typicalDepartMinute: startTime.minute,
          typicalArriveHour: endTime.hour,
          typicalArriveMinute: endTime.minute,
          tripCount: 1,
          avgDurationMin: tripDuration,
          lastTraveled: now,
          isActive: true,
        );

        final insertedPath = await DatabaseService.instance.insertDailyPath(newPath);
        debugPrint('🎓 Learned Route: Created new commute pattern "${newPath.routeName}"');

        // Schedule native exact notification alarm
        await CommuteScheduler.scheduleCommuteNotification(insertedPath);
      }
    } catch (e) {
      debugPrint('⚠️ Error in Route Learning Engine: $e');
    }
  }
}
