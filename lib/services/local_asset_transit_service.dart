import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:path/path.dart' as p;
import 'transit_repository.dart';

/// Local offline transit provider backed by a read-only SQLite database
/// with R*Tree spatial indexing for sub-2ms bounding box queries.
///
/// The database is pre-built with domestic transit data (e.g., Peshawar BRT,
/// Punjab Metro) and bundled as a local asset. It is opened unencrypted and
/// read-only — it contains no user data, only public GTFS schedule info.
///
/// Schema:
/// ```sql
/// CREATE TABLE stops (
///   stop_id TEXT PRIMARY KEY,
///   stop_name TEXT NOT NULL,
///   stop_lat REAL NOT NULL,
///   stop_lng REAL NOT NULL,
///   platform_code TEXT
/// );
///
/// -- R*Tree spatial index for fast bounding box lookups
/// CREATE VIRTUAL TABLE stops_rtree USING rtree(
///   id,
///   min_lat, max_lat,
///   min_lng, max_lng
/// );
///
/// CREATE TABLE routes (
///   route_id TEXT PRIMARY KEY,
///   route_short_name TEXT NOT NULL,
///   route_type INTEGER NOT NULL DEFAULT 3,
///   route_color TEXT
/// );
///
/// CREATE TABLE stop_times (
///   id INTEGER PRIMARY KEY AUTOINCREMENT,
///   stop_id TEXT NOT NULL,
///   route_id TEXT NOT NULL,
///   headsign TEXT NOT NULL,
///   departure_hour INTEGER NOT NULL,
///   departure_minute INTEGER NOT NULL,
///   arrival_offset_minutes INTEGER NOT NULL DEFAULT 30,
///   service_days TEXT NOT NULL DEFAULT '1111100',
///   FOREIGN KEY(stop_id) REFERENCES stops(stop_id),
///   FOREIGN KEY(route_id) REFERENCES routes(route_id)
/// );
/// ```
class LocalAssetTransitService implements TransitProvider {
  Database? _db;

  /// Path to the pre-built transit SQLite file in the app bundle.
  /// Set during initialization. Defaults to the bundled asset path.
  final String dbPath;

  LocalAssetTransitService({this.dbPath = ''});

  /// Initialize (open) the local transit database.
  /// Call this once during app startup.
  Future<void> init() async {
    if (_db != null) return;

    try {
      final path = dbPath.isNotEmpty
          ? dbPath
          : p.join(await getDatabasesPath(), 'transit_local.db');

      final exists = await databaseExists(path);
      if (!exists) {
        try {
          final data = await rootBundle.load('assets/transit_local.db');
          final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
          await Directory(p.dirname(path)).create(recursive: true);
          await File(path).writeAsBytes(bytes, flush: true);
        } catch (e) {
          // Asset might not exist yet during initial dev builds
          debugPrint("Failed to copy transit database asset: $e");
        }
      }

      // Open without encryption (public schedule data, not user data)
      _db = await openDatabase(
        path,
        readOnly: true,
        singleInstance: true,
      );
    } catch (_) {
      _db = null;
    }
  }

  @override
  Future<List<TransitDeparture>> getDepartures(
    double lat,
    double lng, {
    double radiusMeters = 500,
  }) async {
    if (_db == null) return [];

    try {
      // Convert radius to approximate lat/lng delta
      // 1 degree latitude ≈ 111,320 meters
      final latDelta = radiusMeters / 111320.0;
      final lngDelta = radiusMeters / (111320.0 * cos(lat * pi / 180.0));

      final minLat = lat - latDelta;
      final maxLat = lat + latDelta;
      final minLng = lng - lngDelta;
      final maxLng = lng + lngDelta;

      // R*Tree spatial query — executes in < 2ms
      final stops = await _db!.rawQuery('''
        SELECT s.stop_id, s.stop_name, s.stop_lat, s.stop_lng, s.platform_code
        FROM stops s
        INNER JOIN stops_rtree sr ON s.rowid = sr.id
        WHERE sr.min_lat >= ? AND sr.max_lat <= ?
          AND sr.min_lng >= ? AND sr.max_lng <= ?
        LIMIT 5
      ''', [minLat, maxLat, minLng, maxLng]);

      if (stops.isEmpty) return [];

      final now = DateTime.now();
      final currentDay = now.weekday; // 1=Monday, 7=Sunday
      final currentMinutes = now.hour * 60 + now.minute;

      final List<TransitDeparture> departures = [];

      for (final stop in stops) {
        final stopId = stop['stop_id'] as String;
        final stopName = stop['stop_name'] as String;
        final stopLat = stop['stop_lat'] as double;
        final stopLng = stop['stop_lng'] as double;
        final platform = stop['platform_code'] as String?;

        // Fetch upcoming departures for this stop
        final times = await _db!.rawQuery('''
          SELECT st.departure_hour, st.departure_minute,
                 st.arrival_offset_minutes, st.headsign, st.service_days,
                 r.route_id, r.route_short_name, r.route_type
          FROM stop_times st
          INNER JOIN routes r ON st.route_id = r.route_id
          WHERE st.stop_id = ?
            AND (st.departure_hour * 60 + st.departure_minute) >= ?
          ORDER BY st.departure_hour, st.departure_minute
          LIMIT 5
        ''', [stopId, currentMinutes]);

        for (final t in times) {
          // Check service day (service_days is '1111100' for Mon-Fri)
          final serviceDays = t['service_days'] as String? ?? '1111111';
          final dayIndex = currentDay - 1; // 0=Monday
          if (dayIndex < serviceDays.length &&
              serviceDays[dayIndex] == '0') {
            continue; // Not running today
          }

          final depHour = t['departure_hour'] as int;
          final depMinute = t['departure_minute'] as int;
          final arrivalOffset = t['arrival_offset_minutes'] as int;
          final routeType = t['route_type'] as int;

          final depTime = DateTime(
            now.year, now.month, now.day,
            depHour, depMinute,
          );

          // Skip if already departed
          if (depTime.isBefore(now)) continue;

          final arrTime = depTime.add(Duration(minutes: arrivalOffset));

          departures.add(TransitDeparture(
            mode: _routeTypeToMode(routeType),
            routeId: t['route_id'] as String,
            routeShortName: t['route_short_name'] as String,
            headsign: t['headsign'] as String,
            scheduledDeparture: depTime,
            scheduledArrival: arrTime,
            platform: platform,
            stopName: stopName,
            stopLat: stopLat,
            stopLng: stopLng,
            source: 'local',
          ));
        }
      }

      departures.sort((a, b) =>
          a.scheduledDeparture.compareTo(b.scheduledDeparture));

      return departures;
    } catch (_) {
      return [];
    }
  }

  String _routeTypeToMode(int routeType) {
    switch (routeType) {
      case 0:
        return 'tram';
      case 1:
        return 'subway';
      case 2:
        return 'train';
      case 3:
        return 'bus';
      default:
        return 'bus';
    }
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
