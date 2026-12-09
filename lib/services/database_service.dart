import 'package:path/path.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'package:flutter/foundation.dart';
import '../models/waypoint_model.dart';
import '../models/saved_route_model.dart';
import '../models/poi_reminder_model.dart';
import '../models/daily_path_model.dart';
import '../models/traffic_alert_model.dart';
import 'encryption_service.dart';

/// Service to handle AES-256 encrypted SQLite local database.
///
/// Schema v1: saved_routes, route_waypoints
/// Schema v2: + poi_reminders, daily_paths, traffic_alerts
///
/// Uses sqflite_sqlcipher — a drop-in replacement for sqflite
/// that encrypts the entire database file at rest using SQLCipher.
class DatabaseService {
  static final DatabaseService instance = DatabaseService._init();
  static Database? _database;

  DatabaseService._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('napnav_routes.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    // Retrieve the AES-256 key from hardware-backed keystore
    final encryptionKey = await EncryptionService.getOrCreateDbKey();

    return await openDatabase(
      path,
      version: 2,
      password: encryptionKey,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
      onConfigure: _onConfigure,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  // ═══════════════════════════════════════════════════════════════
  // SCHEMA CREATION (fresh install → v2)
  // ═══════════════════════════════════════════════════════════════

  Future<void> _createDB(Database db, int version) async {
    // ── Table 1: Saved Routes ──────────────────────────────────
    await db.execute('''
      CREATE TABLE saved_routes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        last_used_at INTEGER NOT NULL,
        use_count INTEGER NOT NULL DEFAULT 0,
        waypoint_count INTEGER NOT NULL
      )
    ''');

    // ── Table 2: Route Waypoints ───────────────────────────────
    await db.execute('''
      CREATE TABLE route_waypoints (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        route_id INTEGER NOT NULL,
        wp_id TEXT NOT NULL,
        name TEXT NOT NULL,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        order_index INTEGER NOT NULL,
        alert_distance REAL DEFAULT 1000.0,
        FOREIGN KEY (route_id) REFERENCES saved_routes (id) ON DELETE CASCADE
      )
    ''');

    // ── Table 3: POI Reminders (v2) ────────────────────────────
    await db.execute('''
      CREATE TABLE poi_reminders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        lat REAL NOT NULL,
        lng REAL NOT NULL,
        trigger_radius_m REAL NOT NULL DEFAULT 300.0,
        reminder_type TEXT NOT NULL DEFAULT 'chime',
        is_active INTEGER NOT NULL DEFAULT 1,
        is_recurring INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        triggered_at INTEGER
      )
    ''');

    // ── Table 4: Daily Paths (v2) ──────────────────────────────
    await db.execute('''
      CREATE TABLE daily_paths (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        route_name TEXT NOT NULL,
        origin_lat REAL NOT NULL,
        origin_lng REAL NOT NULL,
        dest_lat REAL NOT NULL,
        dest_lng REAL NOT NULL,
        day_of_week INTEGER NOT NULL,
        typical_depart_hour INTEGER NOT NULL,
        typical_depart_minute INTEGER NOT NULL,
        typical_arrive_hour INTEGER NOT NULL,
        typical_arrive_minute INTEGER NOT NULL,
        trip_count INTEGER NOT NULL DEFAULT 1,
        last_traveled INTEGER NOT NULL,
        avg_duration_min REAL,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    // ── Table 5: Traffic Alerts (v2) ───────────────────────────
    await db.execute('''
      CREATE TABLE traffic_alerts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        daily_path_id INTEGER NOT NULL,
        alert_date TEXT NOT NULL,
        congestion_level TEXT NOT NULL,
        delay_minutes REAL NOT NULL DEFAULT 0,
        alt_route_desc TEXT,
        was_shown INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (daily_path_id) REFERENCES daily_paths (id) ON DELETE CASCADE
      )
    ''');

    // ── Indexes for fast lookups ───────────────────────────────
    await db.execute(
        'CREATE INDEX idx_daily_paths_day ON daily_paths (day_of_week, is_active)');
    await db.execute(
        'CREATE INDEX idx_poi_active ON poi_reminders (is_active)');
    await db.execute(
        'CREATE INDEX idx_traffic_date ON traffic_alerts (alert_date, daily_path_id)');

    debugPrint('🗄️ Database v2 created (5 tables, 3 indexes, AES-256 encrypted)');
  }

  // ═══════════════════════════════════════════════════════════════
  // SCHEMA MIGRATION (v1 → v2)
  // ═══════════════════════════════════════════════════════════════

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    debugPrint('📦 Upgrading database from v$oldVersion to v$newVersion');

    if (oldVersion < 2) {
      try {
        // Add the 3 new tables for v2 features
        await db.execute('''
          CREATE TABLE IF NOT EXISTS poi_reminders (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            lat REAL NOT NULL,
            lng REAL NOT NULL,
            trigger_radius_m REAL NOT NULL DEFAULT 300.0,
            reminder_type TEXT NOT NULL DEFAULT 'chime',
            is_active INTEGER NOT NULL DEFAULT 1,
            is_recurring INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            triggered_at INTEGER
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS daily_paths (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            route_name TEXT NOT NULL,
            origin_lat REAL NOT NULL,
            origin_lng REAL NOT NULL,
            dest_lat REAL NOT NULL,
            dest_lng REAL NOT NULL,
            day_of_week INTEGER NOT NULL,
            typical_depart_hour INTEGER NOT NULL,
            typical_depart_minute INTEGER NOT NULL,
            typical_arrive_hour INTEGER NOT NULL,
            typical_arrive_minute INTEGER NOT NULL,
            trip_count INTEGER NOT NULL DEFAULT 1,
            last_traveled INTEGER NOT NULL,
            avg_duration_min REAL,
            is_active INTEGER NOT NULL DEFAULT 1
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS traffic_alerts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            daily_path_id INTEGER NOT NULL,
            alert_date TEXT NOT NULL,
            congestion_level TEXT NOT NULL,
            delay_minutes REAL NOT NULL DEFAULT 0,
            alt_route_desc TEXT,
            was_shown INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (daily_path_id) REFERENCES daily_paths (id) ON DELETE CASCADE
          )
        ''');

        // Indexes
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_daily_paths_day ON daily_paths (day_of_week, is_active)');
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_poi_active ON poi_reminders (is_active)');
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_traffic_date ON traffic_alerts (alert_date, daily_path_id)');

        debugPrint('✅ Migration v1 → v2 complete');
      } catch (e) {
        debugPrint('⚠️ Migration error: $e');
        // Tables may already exist from a partial migration — safe to continue
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // SAVED ROUTES CRUD (unchanged from v1)
  // ═══════════════════════════════════════════════════════════════

  /// Insert a new saved route along with all its waypoints atomically.
  Future<SavedRoute> insertRoute(SavedRoute route) async {
    final db = await instance.database;

    int routeId = -1;
    await db.transaction((txn) async {
      routeId = await txn.insert(
        'saved_routes',
        route.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      for (int i = 0; i < route.waypoints.length; i++) {
        final wp = route.waypoints[i];
        await txn.insert('route_waypoints', {
          'route_id': routeId,
          'wp_id': wp.id,
          'name': wp.name,
          'lat': wp.lat,
          'lng': wp.lng,
          'order_index': wp.order,
          'alert_distance': wp.alertDistance,
        });
      }
    });

    return route.copyWith(id: routeId);
  }

  /// Fetch all saved routes, ordered by recently used.
  Future<List<SavedRoute>> fetchAllRoutes() async {
    if (kIsWeb) return [];
    final db = await instance.database;

    final routeMaps = await db.query(
      'saved_routes',
      orderBy: 'last_used_at DESC',
    );

    List<SavedRoute> routes = [];

    for (var routeMap in routeMaps) {
      final routeId = routeMap['id'] as int;
      final wpMaps = await db.query(
        'route_waypoints',
        where: 'route_id = ?',
        whereArgs: [routeId],
        orderBy: 'order_index ASC',
      );

      List<Waypoint> waypoints = wpMaps
          .map((wpMap) => Waypoint(
                id: wpMap['wp_id'] as String,
                name: wpMap['name'] as String,
                lat: wpMap['lat'] as double,
                lng: wpMap['lng'] as double,
                order: wpMap['order_index'] as int,
                alertDistance:
                    wpMap['alert_distance'] as double? ?? 1000.0,
                isCompleted: false,
              ))
          .toList();

      routes.add(SavedRoute.fromMap(routeMap, waypoints: waypoints));
    }

    return routes;
  }

  /// Update the last_used_at timestamp and increment use_count.
  Future<void> updateLastUsed(int id) async {
    final db = await instance.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.rawUpdate('''
      UPDATE saved_routes 
      SET last_used_at = ?, use_count = use_count + 1 
      WHERE id = ?
    ''', [now, id]);
  }

  /// Delete a saved route. (ON DELETE CASCADE handles waypoints).
  Future<int> deleteRoute(int id) async {
    final db = await instance.database;
    return await db.delete(
      'saved_routes',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Rename a saved route.
  Future<int> renameRoute(int id, String newName) async {
    final db = await instance.database;
    return await db.update(
      'saved_routes',
      {'name': newName},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // POI REMINDERS CRUD (v2)
  // ═══════════════════════════════════════════════════════════════

  /// Insert a new POI reminder.
  Future<PoiReminder> insertPoiReminder(PoiReminder poi) async {
    final db = await instance.database;
    final id = await db.insert('poi_reminders', poi.toMap());
    return poi.copyWith(id: id);
  }

  /// Fetch all active (armed) POI reminders.
  Future<List<PoiReminder>> fetchActivePoiReminders() async {
    final db = await instance.database;
    final maps = await db.query(
      'poi_reminders',
      where: 'is_active = 1',
    );
    return maps.map((m) => PoiReminder.fromMap(m)).toList();
  }

  /// Fetch all POI reminders (active + dismissed).
  Future<List<PoiReminder>> fetchAllPoiReminders() async {
    final db = await instance.database;
    final maps = await db.query(
      'poi_reminders',
      orderBy: 'created_at DESC',
    );
    return maps.map((m) => PoiReminder.fromMap(m)).toList();
  }

  /// Mark a POI as triggered (set triggered_at timestamp).
  Future<void> markPoiTriggered(int id) async {
    final db = await instance.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'poi_reminders',
      {'triggered_at': now, 'is_active': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Toggle a POI reminder active state manually.
  Future<void> togglePoiActive(int id, bool isActive) async {
    final db = await instance.database;
    await db.update(
      'poi_reminders',
      {'is_active': isActive ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Re-arm a recurring POI reminder after trip ends.
  Future<void> rearmRecurringPois() async {
    final db = await instance.database;
    await db.rawUpdate('''
      UPDATE poi_reminders 
      SET is_active = 1, triggered_at = NULL 
      WHERE is_recurring = 1 AND is_active = 0
    ''');
  }

  /// Delete a POI reminder.
  Future<int> deletePoiReminder(int id) async {
    final db = await instance.database;
    return await db.delete(
      'poi_reminders',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // DAILY PATHS CRUD (v2)
  // ═══════════════════════════════════════════════════════════════

  /// Insert a new daily path.
  Future<DailyPath> insertDailyPath(DailyPath path) async {
    final db = await instance.database;
    final id = await db.insert('daily_paths', path.toMap());
    return path.copyWith(id: id);
  }

  /// Fetch active daily paths for a specific day of week.
  Future<List<DailyPath>> fetchPathsForDay(int dayOfWeek) async {
    final db = await instance.database;
    final maps = await db.query(
      'daily_paths',
      where: 'day_of_week = ? AND is_active = 1',
      whereArgs: [dayOfWeek],
    );
    return maps.map((m) => DailyPath.fromMap(m)).toList();
  }

  /// Fetch all daily paths.
  Future<List<DailyPath>> fetchAllDailyPaths() async {
    final db = await instance.database;
    final maps = await db.query(
      'daily_paths',
      orderBy: 'trip_count DESC',
    );
    return maps.map((m) => DailyPath.fromMap(m)).toList();
  }

  /// Fetch a single daily path by ID.
  Future<DailyPath?> fetchDailyPathById(int id) async {
    final db = await instance.database;
    final maps = await db.query(
      'daily_paths',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return DailyPath.fromMap(maps.first);
  }

  /// Update a daily path's time cluster and increment trip_count.
  Future<void> updateDailyPathCluster({
    required int id,
    required int newDepartHour,
    required int newDepartMinute,
    required int newArriveHour,
    required int newArriveMinute,
    required double newAvgDuration,
  }) async {
    final db = await instance.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.rawUpdate('''
      UPDATE daily_paths 
      SET typical_depart_hour = ?,
          typical_depart_minute = ?,
          typical_arrive_hour = ?,
          typical_arrive_minute = ?,
          avg_duration_min = ?,
          trip_count = trip_count + 1,
          last_traveled = ?
      WHERE id = ?
    ''', [
      newDepartHour, newDepartMinute,
      newArriveHour, newArriveMinute,
      newAvgDuration, now, id,
    ]);
  }

  /// Toggle a daily path active/inactive.
  Future<void> toggleDailyPath(int id, bool isActive) async {
    final db = await instance.database;
    await db.update(
      'daily_paths',
      {'is_active': isActive ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Delete a daily path. (CASCADE deletes its traffic alerts).
  Future<int> deleteDailyPath(int id) async {
    final db = await instance.database;
    return await db.delete(
      'daily_paths',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // TRAFFIC ALERTS CRUD (v2)
  // ═══════════════════════════════════════════════════════════════

  /// Insert a new traffic alert.
  Future<TrafficAlert> insertTrafficAlert(TrafficAlert alert) async {
    final db = await instance.database;
    final id = await db.insert('traffic_alerts', alert.toMap());
    return alert.copyWith(id: id);
  }

  /// Check if an alert already exists for a path + date combo.
  Future<TrafficAlert?> getAlertForPathAndDate(
      int dailyPathId, String date) async {
    final db = await instance.database;
    final maps = await db.query(
      'traffic_alerts',
      where: 'daily_path_id = ? AND alert_date = ?',
      whereArgs: [dailyPathId, date],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return TrafficAlert.fromMap(maps.first);
  }

  /// Fetch the latest traffic alert for a daily path.
  Future<TrafficAlert?> fetchLatestAlertForPath(int dailyPathId) async {
    final db = await instance.database;
    final maps = await db.query(
      'traffic_alerts',
      where: 'daily_path_id = ?',
      orderBy: 'created_at DESC',
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return TrafficAlert.fromMap(maps.first);
  }

  /// Mark a traffic alert as shown to the user.
  Future<void> markAlertShown(int id) async {
    final db = await instance.database;
    await db.update(
      'traffic_alerts',
      {'was_shown': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // BACKUP HELPERS
  // ═══════════════════════════════════════════════════════════════

  /// Get counts for backup metadata.
  Future<Map<String, int>> getBackupStats() async {
    final db = await instance.database;
    final routes = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM saved_routes')) ??
        0;
    final pois = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM poi_reminders')) ??
        0;
    final paths = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM daily_paths')) ??
        0;
    return {'routes': routes, 'pois': pois, 'paths': paths};
  }

  /// Get the raw database file path (for cloud backup).
  Future<String> getDatabaseFilePath() async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'napnav_routes.db');
  }

  // ═══════════════════════════════════════════════════════════════
  // LIFECYCLE
  // ═══════════════════════════════════════════════════════════════

  /// Close the database connection.
  Future<void> close() async {
    final db = await instance.database;
    _database = null;
    await db.close();
  }
}
