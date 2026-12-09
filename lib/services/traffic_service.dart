import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../models/traffic_alert_model.dart';

/// Service to handle TomTom Traffic API routing requests.
///
/// If no API key is provided, falls back to mock traffic alerts.
class TrafficService {
  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 5),
    receiveTimeout: const Duration(seconds: 5),
  ));

  /// Check traffic between origin and destination coordinates.
  /// Returns a TrafficAlert object.
  Future<TrafficAlert> checkTraffic({
    required int dailyPathId,
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    required String apiKey,
  }) async {
    final alertDate = DateTime.now().toIso8601String().substring(0, 10); // YYYY-MM-DD

    if (apiKey.isEmpty || apiKey == 'YOUR_TOMTOM_API_KEY') {
      debugPrint('ℹ️ TomTom API key not set, returning mock traffic data.');
      // Return clear traffic by default for offline/mock development
      return TrafficAlert(
        dailyPathId: dailyPathId,
        alertDate: alertDate,
        congestionLevel: 'clear',
        delayMinutes: 0.0,
        altRouteDesc: 'Standard route clear (mock data)',
        createdAt: DateTime.now(),
      );
    }

    try {
      final url =
          'https://api.tomtom.com/routing/1/calculateRoute/$originLat,$originLng:$destLat,$destLng/json';
      
      final response = await _dio.get(url, queryParameters: {
        'key': apiKey,
        'traffic': 'true',
        'departAt': 'now',
      });

      if (response.statusCode == 200) {
        final data = response.data;
        final routes = data['routes'] as List?;
        if (routes != null && routes.isNotEmpty) {
          final summary = routes[0]['summary'];
          if (summary != null) {
            final int travelTime = (summary['travelTimeInSeconds'] as num).toInt();
            final int noTrafficTime = (summary['noTrafficTravelTimeInSeconds'] as num).toInt();
            final int delaySec = travelTime - noTrafficTime;
            final double delayMin = delaySec > 0 ? delaySec / 60.0 : 0.0;

            String congestionLevel = 'clear';
            String? altRouteDesc;

            if (delayMin > 7.0) {
              congestionLevel = 'heavy';
              altRouteDesc = 'Heavy traffic detected. Consider taking bypass roads.';
            } else if (delayMin > 2.0) {
              congestionLevel = 'moderate';
              altRouteDesc = 'Moderate delay. Route remains optimal.';
            } else {
              altRouteDesc = 'No significant delays.';
            }

            return TrafficAlert(
              dailyPathId: dailyPathId,
              alertDate: alertDate,
              congestionLevel: congestionLevel,
              delayMinutes: delayMin,
              altRouteDesc: altRouteDesc,
              createdAt: DateTime.now(),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ TomTom API call failed: $e');
    }

    // Fallback on failure
    return TrafficAlert(
      dailyPathId: dailyPathId,
      alertDate: alertDate,
      congestionLevel: 'clear',
      delayMinutes: 0.0,
      altRouteDesc: 'Traffic API offline. Assuming clear roads.',
      createdAt: DateTime.now(),
    );
  }
}
