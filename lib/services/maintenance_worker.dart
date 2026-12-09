import 'package:flutter/foundation.dart';
import 'database_service.dart';

/// Background maintenance worker for SQLite database health.
///
/// Registered with WorkManager to run every 30 days.
/// Compacts the database file via VACUUM before cloud backup
/// and verifies data integrity.
class MaintenanceWorker {
  /// Run all maintenance tasks. Returns true if healthy.
  static Future<bool> runMaintenance() async {
    try {
      final db = await DatabaseService.instance.database;

      // 1. VACUUM — rebuild and compact the database file
      //    SQLite doesn't shrink files when rows are deleted.
      //    After 30 days of use, the .db file may be 3x larger than needed.
      //    VACUUM rebuilds from scratch → smaller backup upload.
      await db.execute('VACUUM');
      debugPrint('🗜️ VACUUM complete');

      // 2. ANALYZE — update query planner statistics
      //    Helps SQLite choose optimal indexes for complex queries
      //    (especially for daily_paths time-cluster lookups).
      await db.execute('ANALYZE');
      debugPrint('📊 ANALYZE complete');

      // 3. Integrity check — detect corruption early
      final result = await db.rawQuery('PRAGMA integrity_check');
      final status = result.first.values.first as String;

      if (status != 'ok') {
        debugPrint('⚠️ Database integrity issue detected: $status');
        return false;
      }

      debugPrint('✅ DB maintenance complete. File compacted and verified.');
      return true;
    } catch (e) {
      debugPrint('⚠️ Maintenance error: $e');
      return false;
    }
  }

  /// Prune old traffic alerts (keep only last 90 days).
  /// Prevents the traffic_alerts table from growing indefinitely.
  static Future<int> pruneOldAlerts() async {
    try {
      final db = await DatabaseService.instance.database;
      final cutoff = DateTime.now()
          .subtract(const Duration(days: 90))
          .millisecondsSinceEpoch;

      final deleted = await db.delete(
        'traffic_alerts',
        where: 'created_at < ?',
        whereArgs: [cutoff],
      );

      debugPrint('🧹 Pruned $deleted old traffic alerts');
      return deleted;
    } catch (e) {
      debugPrint('⚠️ Prune error: $e');
      return 0;
    }
  }
}
