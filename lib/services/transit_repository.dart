import 'dart:async';

/// Represents a scheduled transit departure from a nearby stop.
class TransitDeparture {
  final String mode; // 'bus', 'train', 'subway', 'tram'
  final String routeId;
  final String routeShortName; // e.g., 'BRT-1', 'Orange Line'
  final String headsign; // e.g., 'Hayatabad → Saddar'
  final DateTime scheduledDeparture;
  final DateTime scheduledArrival;
  final String? platform;
  final String stopName; // The name of the nearby stop
  final double stopLat;
  final double stopLng;
  final String source; // 'local' or 'transitland'

  TransitDeparture({
    required this.mode,
    required this.routeId,
    required this.routeShortName,
    required this.headsign,
    required this.scheduledDeparture,
    required this.scheduledArrival,
    this.platform,
    required this.stopName,
    required this.stopLat,
    required this.stopLng,
    required this.source,
  });

  /// Time until departure from now.
  Duration get timeUntilDeparture =>
      scheduledDeparture.difference(DateTime.now());

  /// Formatted countdown string: "3 min", "1h 12m", etc.
  String get departureCountdown {
    final dur = timeUntilDeparture;
    if (dur.isNegative) return 'Departed';
    if (dur.inMinutes < 1) return 'Now';
    if (dur.inHours > 0) {
      return '${dur.inHours}h ${dur.inMinutes % 60}m';
    }
    return '${dur.inMinutes} min';
  }

  /// Trip duration.
  Duration get tripDuration =>
      scheduledArrival.difference(scheduledDeparture);

  /// Icon name mapped to mode.
  String get modeIcon {
    switch (mode) {
      case 'bus':
        return 'directions_bus';
      case 'train':
        return 'train';
      case 'subway':
        return 'subway';
      case 'tram':
        return 'tram';
      default:
        return 'directions_transit';
    }
  }
}

/// Interface for transit data providers (Local SQLite or Cloud REST).
abstract class TransitProvider {
  /// Fetch upcoming departures near [lat],[lng] within [radiusMeters].
  Future<List<TransitDeparture>> getDepartures(
    double lat,
    double lng, {
    double radiusMeters = 500,
  });
}

/// Smart Router that resolves transit data from the fastest available source.
///
/// Priority order:
/// 1. Local Asset Provider (SQLite R*Tree) — zero-cost, offline, < 2ms
/// 2. Transitland v2 Cloud REST — global coverage, free tier
class TransitRepository {
  final TransitProvider localProvider;
  final TransitProvider cloudProvider;

  TransitRepository({
    required this.localProvider,
    required this.cloudProvider,
  });

  /// Fetch next departures, prioritizing local offline database.
  /// Falls back to Transitland v2 if local coverage is empty.
  Future<List<TransitDeparture>> getNextDepartures(
    double lat,
    double lng,
  ) async {
    // 1. Try local asset provider (R*Tree SQLite) — zero cost, perfect offline
    try {
      final localDepartures = await localProvider.getDepartures(lat, lng);
      if (localDepartures.isNotEmpty) {
        return localDepartures;
      }
    } catch (_) {
      // Swallow local lookup errors to allow cloud fallback
    }

    // 2. Cloud fallback: Transitland v2 REST API
    try {
      final cloudDepartures = await cloudProvider.getDepartures(lat, lng);
      return cloudDepartures;
    } catch (_) {
      return [];
    }
  }
}
