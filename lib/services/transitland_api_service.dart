import 'dart:convert';
import 'package:http/http.dart' as http;
import 'transit_repository.dart';

/// Transitland v2 REST API client.
///
/// Free tier: 10,000 requests/month.
/// Docs: https://www.transit.land/documentation/rest-api/
///
/// If [apiKey] is empty, the service returns an empty list gracefully,
/// so the app never crashes — it just falls back to the local provider.
class TransitlandApiService implements TransitProvider {
  static const String _baseUrl = 'https://transit.land/api/v2/rest';

  /// Set this key via environment or settings. Leave blank to disable cloud.
  final String apiKey;

  TransitlandApiService({this.apiKey = ''});

  @override
  Future<List<TransitDeparture>> getDepartures(
    double lat,
    double lng, {
    double radiusMeters = 500,
  }) async {
    // Guard: no API key → return empty (local provider will handle it)
    if (apiKey.isEmpty) return [];

    try {
      // Step 1: Find nearby stops within the bounding box
      final stopsUrl = Uri.parse(
        '$_baseUrl/stops'
        '?lat=$lat'
        '&lon=$lng'
        '&radius=${radiusMeters.toInt()}'
        '&limit=5'
        '&apikey=$apiKey',
      );

      final stopsResponse = await http
          .get(stopsUrl)
          .timeout(const Duration(seconds: 8));

      if (stopsResponse.statusCode != 200) return [];

      final stopsJson = json.decode(stopsResponse.body);
      final stops = stopsJson['stops'] as List<dynamic>? ?? [];
      if (stops.isEmpty) return [];

      final List<TransitDeparture> departures = [];

      // Step 2: For each nearby stop, fetch departures
      for (final stop in stops.take(3)) {
        final stopOnestopId = stop['onestop_id'] as String?;
        final stopName = stop['stop_name'] as String? ?? 'Unknown Stop';
        final stopGeom = stop['geometry'] as Map<String, dynamic>?;
        final stopCoords = stopGeom?['coordinates'] as List<dynamic>?;
        final sLng = (stopCoords?[0] as num?)?.toDouble() ?? lng;
        final sLat = (stopCoords?[1] as num?)?.toDouble() ?? lat;

        if (stopOnestopId == null) continue;

        final depsUrl = Uri.parse(
          '$_baseUrl/stops/$stopOnestopId/departures'
          '?limit=5'
          '&apikey=$apiKey',
        );

        final depsResponse = await http
            .get(depsUrl)
            .timeout(const Duration(seconds: 8));

        if (depsResponse.statusCode != 200) continue;

        final depsJson = json.decode(depsResponse.body);
        final deps = depsJson['stops'] as List<dynamic>? ?? [];

        for (final depStop in deps) {
          final departureTimes =
              depStop['departures'] as List<dynamic>? ?? [];

          for (final dep in departureTimes) {
            final routeShort =
                dep['trip']?['route']?['route_short_name'] as String? ?? '';
            final routeId =
                dep['trip']?['route']?['onestop_id'] as String? ?? '';
            final headsign =
                dep['trip']?['trip_headsign'] as String? ?? 'Unknown';
            final routeType =
                dep['trip']?['route']?['route_type'] as int? ?? 3;

            // Parse departure and arrival times
            final depTimeStr =
                dep['departure']?['scheduled'] as String?;
            final arrTimeStr =
                dep['arrival']?['scheduled'] as String?;

            if (depTimeStr == null) continue;

            DateTime? depTime = DateTime.tryParse(depTimeStr);
            DateTime? arrTime = arrTimeStr != null
                ? DateTime.tryParse(arrTimeStr)
                : depTime?.add(const Duration(minutes: 30));

            if (depTime == null) continue;

            // Skip departures that have already passed
            if (depTime.isBefore(DateTime.now())) continue;

            departures.add(TransitDeparture(
              mode: _gtfsRouteTypeToMode(routeType),
              routeId: routeId,
              routeShortName: routeShort.isNotEmpty ? routeShort : headsign,
              headsign: headsign,
              scheduledDeparture: depTime,
              scheduledArrival: arrTime ?? depTime.add(const Duration(minutes: 30)),
              platform: dep['stop']?['platform_code'] as String?,
              stopName: stopName,
              stopLat: sLat,
              stopLng: sLng,
              source: 'transitland',
            ));
          }
        }
      }

      // Sort by soonest departure
      departures.sort((a, b) =>
          a.scheduledDeparture.compareTo(b.scheduledDeparture));

      return departures;
    } catch (_) {
      // Network error, timeout, parse error → fail gracefully
      return [];
    }
  }

  /// Map GTFS route_type integer to a human-readable mode string.
  String _gtfsRouteTypeToMode(int routeType) {
    switch (routeType) {
      case 0:
        return 'tram';
      case 1:
        return 'subway';
      case 2:
        return 'train';
      case 3:
        return 'bus';
      case 4:
        return 'ferry';
      case 5:
        return 'cable_car';
      case 7:
        return 'funicular';
      default:
        return 'bus';
    }
  }
}
