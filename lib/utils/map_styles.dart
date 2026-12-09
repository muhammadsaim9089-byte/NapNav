// ───────────────────────────────────────────────
// 🗺️ Google Maps Custom JSON Styles
// ───────────────────────────────────────────────

class MapStyles {
  /// 🏙️ Discovery / Standard Mode (Used on Home Screen)
  /// Clean, shows POIs, parks, and roads clearly for searching.
  static const String standardModeJson = '''
  [
    {
      "elementType": "geometry",
      "stylers": [{"color": "#1A1A2E"}]
    },
    {
      "elementType": "labels.text.fill",
      "stylers": [{"color": "#FFFFFF"}]
    },
    {
      "elementType": "labels.text.stroke",
      "stylers": [{"color": "#0A0E21"}]
    },
    {
      "featureType": "poi",
      "elementType": "geometry",
      "stylers": [{"color": "#23233D"}]
    },
    {
      "featureType": "poi",
      "elementType": "labels.text.fill",
      "stylers": [{"color": "#A1A1CD"}]
    },
    {
      "featureType": "road",
      "elementType": "geometry",
      "stylers": [{"color": "#38385C"}]
    },
    {
      "featureType": "road",
      "elementType": "geometry.stroke",
      "stylers": [{"color": "#212a37"}]
    },
    {
      "featureType": "water",
      "elementType": "geometry",
      "stylers": [{"color": "#0A0E21"}]
    }
  ]
  ''';

  /// 🚇 Transit Mode / Night View (Deep Indigo)
  /// Hides retail clutter, highlights transit lines in Neon Cyan (#00D2FF).
  static const String transitNightModeJson = '''
  [
    {
      "elementType": "geometry",
      "stylers": [{"color": "#050505"}]
    },
    {
      "elementType": "labels.text.fill",
      "stylers": [{"color": "#757575"}]
    },
    {
      "elementType": "labels.text.stroke",
      "stylers": [{"color": "#000000"}]
    },
    {
      "featureType": "poi",
      "stylers": [{"visibility": "off"}]
    },
    {
      "featureType": "road",
      "elementType": "geometry",
      "stylers": [{"color": "#121212"}]
    },
    {
      "featureType": "road",
      "elementType": "labels.icon",
      "stylers": [{"visibility": "off"}]
    },
    {
      "featureType": "transit",
      "elementType": "geometry",
      "stylers": [{"color": "#00D2FF"}]
    },
    {
      "featureType": "water",
      "elementType": "geometry",
      "stylers": [{"color": "#000000"}]
    }
  ]
  ''';

  /// ⛅ Transit Mode / Day View (Frosted Teal)
  /// Bright, airy, highlights transit lines in Electric Blue.
  static const String transitDayModeJson = '''
  [
    {
      "elementType": "geometry",
      "stylers": [{"color": "#F2F4EC"}]
    },
    {
      "elementType": "labels.icon",
      "stylers": [{"visibility": "off"}]
    },
    {
      "elementType": "labels.text.fill",
      "stylers": [{"color": "#1A1A2E"}]
    },
    {
      "elementType": "labels.text.stroke",
      "stylers": [{"color": "#FFFFFF"}]
    },
    {
      "featureType": "poi",
      "stylers": [{"visibility": "off"}]
    },
    {
      "featureType": "road",
      "elementType": "geometry",
      "stylers": [{"color": "#FFFFFF"}]
    },
    {
      "featureType": "road",
      "elementType": "geometry.stroke",
      "stylers": [{"color": "#DDE3D5"}]
    },
    {
      "featureType": "transit",
      "elementType": "geometry",
      "stylers": [{"color": "#0066FF"}]
    },
    {
      "featureType": "water",
      "elementType": "geometry",
      "stylers": [{"color": "#DDE3D5"}]
    }
  ]
  ''';
}
