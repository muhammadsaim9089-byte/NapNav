import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

/// A Nominatim (OpenStreetMap) search bar with Liquid Glass styling.
///
/// Uses the free Nominatim API for geocoding — no API key required.
class DestinationSearch extends StatefulWidget {
  final void Function(double lat, double lng, String name) onPlaceSelected;

  const DestinationSearch({super.key, required this.onPlaceSelected});

  @override
  State<DestinationSearch> createState() => _DestinationSearchState();
}

class _DestinationSearchState extends State<DestinationSearch> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  List<_PlaceSuggestion> _suggestions = [];
  bool _isLoading = false;
  bool _showSuggestions = false;

  DateTime _lastSearch = DateTime.now();

  // In-memory session cache: query → results (cleared on dispose)
  final Map<String, List<_PlaceSuggestion>> _cache = {};

  // User's approximate lat/lng for location-biased results
  double? _userLat;
  double? _userLng;

  @override
  void initState() {
    super.initState();
    _fetchUserLocation();
  }

  /// Get user's current location for viewbox bias (best-effort, non-blocking).
  Future<void> _fetchUserLocation() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 5),
        ),
      );
      _userLat = pos.latitude;
      _userLng = pos.longitude;
    } catch (_) {
      // If location unavailable, search globally (no viewbox)
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _cache.clear();
    super.dispose();
  }

  /// Search for places using Nominatim (OpenStreetMap) API — completely free.
  Future<void> _searchPlaces(String query) async {
    if (query.length < 3) {
      setState(() {
        _suggestions = [];
        _showSuggestions = false;
      });
      return;
    }

    // Check in-memory cache first — instant if repeated
    final cacheKey = query.toLowerCase().trim();
    if (_cache.containsKey(cacheKey)) {
      setState(() {
        _suggestions = _cache[cacheKey]!;
        _showSuggestions = _suggestions.isNotEmpty;
      });
      return;
    }

    // Debounce: 800ms (Nominatim usage policy: max 1 req/sec)
    _lastSearch = DateTime.now();
    final searchTime = _lastSearch;
    await Future.delayed(const Duration(milliseconds: 800));
    if (_lastSearch != searchTime) return;

    setState(() => _isLoading = true);

    // Build viewbox for location-biased results (±0.5° around user)
    String viewboxParam = '';
    if (_userLat != null && _userLng != null) {
      final minLng = _userLng! - 0.5;
      final maxLat = _userLat! + 0.5;
      final maxLng = _userLng! + 0.5;
      final minLat = _userLat! - 0.5;
      viewboxParam =
          '&viewbox=$minLng,$maxLat,$maxLng,$minLat&bounded=0';
    }

    // Attempt with retry (once) on failure
    List<_PlaceSuggestion> results = [];
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        final url = Uri.parse(
          'https://nominatim.openstreetmap.org/search'
          '?q=${Uri.encodeComponent(query)}'
          '&format=json'
          '&addressdetails=1'
          '&limit=8'
          '$viewboxParam',
        );

        final response = await http.get(url, headers: {
          'User-Agent': 'NapNav-App/1.0', // Required by Nominatim usage policy
        }).timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final List<dynamic> data = json.decode(response.body);
          results = data
              .map((p) => _PlaceSuggestion(
                    lat: double.tryParse(p['lat']?.toString() ?? '') ?? 0,
                    lng: double.tryParse(p['lon']?.toString() ?? '') ?? 0,
                    displayName: p['display_name'] ?? '',
                    type: p['type'] ?? '',
                  ))
              .where((s) => s.lat != 0 && s.lng != 0)
              .toList();
          break; // success — no retry needed
        }
      } catch (e) {
        debugPrint('⚠️ Nominatim search error (attempt ${attempt + 1}): $e');
        if (attempt == 0) {
          // Wait 1 second before retry
          await Future.delayed(const Duration(seconds: 1));
        }
      }
    }

    // Store in cache for instant subsequent access
    _cache[cacheKey] = results;

    if (mounted) {
      setState(() {
        _suggestions = results;
        _showSuggestions = _suggestions.isNotEmpty;
        _isLoading = false;
      });
    }
  }

  void _onSuggestionTap(_PlaceSuggestion suggestion) {
    _controller.text = suggestion.shortName;
    _focusNode.unfocus();
    setState(() => _showSuggestions = false);
    widget.onPlaceSelected(suggestion.lat, suggestion.lng, suggestion.shortName);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Search Bar ──────────────────────────────
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.glassFill,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Row(
                children: [
                  const SizedBox(width: AppSpacing.md),
                  Icon(Icons.search_rounded,
                      color: AppColors.textSecondary, size: 22),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      onChanged: _searchPlaces,
                      style: const TextStyle(
                          color: AppColors.textPrimary, fontSize: 16),
                      decoration: InputDecoration(
                        hintText: 'Search destination...',
                        hintStyle: TextStyle(color: AppColors.textTertiary),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.md),
                      ),
                    ),
                  ),
                  if (_isLoading)
                    const Padding(
                      padding: EdgeInsets.only(right: AppSpacing.md),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.accentPrimary,
                        ),
                      ),
                    )
                  else if (_controller.text.isNotEmpty)
                    IconButton(
                      icon: Icon(Icons.clear_rounded,
                          color: AppColors.textTertiary, size: 20),
                      onPressed: () {
                        _controller.clear();
                        setState(() {
                          _suggestions = [];
                          _showSuggestions = false;
                        });
                      },
                    ),
                ],
              ),
            ),
          ),
        ),

        // ── Suggestions Dropdown ────────────────────
        if (_showSuggestions)
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.xs),
            constraints: const BoxConstraints(maxHeight: 280),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding:
                              const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                          itemCount: _suggestions.length,
                          separatorBuilder: (_, __) => Divider(
                            color: AppColors.glassBorder,
                            height: 1,
                            indent: AppSpacing.md,
                            endIndent: AppSpacing.md,
                          ),
                          itemBuilder: (context, index) {
                            final suggestion = _suggestions[index];
                            return ListTile(
                              leading: Icon(
                                _iconForType(suggestion.type),
                                color: AppColors.accentSecondary,
                                size: 20,
                              ),
                              title: Text(
                                suggestion.shortName,
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                suggestion.displayName,
                                style: TextStyle(
                                  color: AppColors.textTertiary,
                                  fontSize: 11,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              dense: true,
                              onTap: () => _onSuggestionTap(suggestion),
                            );
                          },
                        ),
                      ),
                      // OSM Attribution (required by Nominatim terms of service)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md, vertical: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: AppColors.glassBorder),
                          ),
                        ),
                        child: Text(
                          '© OpenStreetMap contributors',
                          style: TextStyle(
                            color: AppColors.textTertiary,
                            fontSize: 9,
                          ),
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'station':
      case 'halt':
        return Icons.train_rounded;
      case 'bus_stop':
        return Icons.directions_bus_rounded;
      case 'aerodrome':
        return Icons.flight_rounded;
      case 'city':
      case 'town':
      case 'village':
        return Icons.location_city_rounded;
      default:
        return Icons.place_rounded;
    }
  }
}

class _PlaceSuggestion {
  final double lat;
  final double lng;
  final String displayName;
  final String type;

  _PlaceSuggestion({
    required this.lat,
    required this.lng,
    required this.displayName,
    required this.type,
  });

  /// Return a shorter version of the display name (first 2 parts).
  String get shortName {
    final parts = displayName.split(',');
    if (parts.length >= 2) {
      return '${parts[0].trim()}, ${parts[1].trim()}';
    }
    return displayName;
  }
}
