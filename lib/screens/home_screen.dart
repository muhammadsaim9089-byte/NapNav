import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../utils/constants.dart';
import '../utils/map_styles.dart';
import '../widgets/glass_card.dart';
import '../widgets/glass_button.dart';
import '../widgets/destination_search.dart';
import '../services/distance_service.dart';
import '../services/location_service.dart';
import '../models/waypoint_model.dart';
import '../models/saved_route_model.dart';
import '../models/daily_path_model.dart';
import '../services/database_service.dart';
import '../providers/trip_provider.dart';
import '../providers/saved_routes_provider.dart';
import '../widgets/gloop_nav_bar.dart';
import '../widgets/expandable_search_bar.dart';
import '../widgets/advanced_side_pill.dart';
import '../widgets/weather_pill.dart';
import '../widgets/profile_quick_info.dart';

/// Main home screen — full-bleed map with floating Liquid Glass UI overlay.
///
/// Layout (reference-exact):
///   TOP-LEFT   : WeatherPill  (safe-area-top + 16)
///   BOTTOM-LEFT: SearchButton (bottom: safeBottom+40, left: 32)
///   BOTTOM-RIGHT stack:
///     - AdvancedSidePill  (above nav dock, bottom: safeBottom+128, right: 24)
///     - AdvancedBottomNav (bottom: safeBottom+40,  right: 32)
///   OVERLAYS   : top + bottom vignette gradients
///   LIGHT ONLY : vertical distance ruler on the left edge
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  String? _mapStyle;
  final LocationService _locationService = LocationService();
  GoogleMapController? _mapController;

  LatLng? _currentLatLng;
  LatLng? _destinationLatLng;
  String _destinationName = '';

  bool _isLoadingLocation = true;
  bool _isTransitMode     = false;
  int  _navIndex = 2; // default to Alarm (index 2 in 5-item gloop bar)
  MapType _mapType = MapType.normal;

  final List<Waypoint> _waypoints = [];

  late AnimationController _fadeCtrl;
  late Animation<double>   _fadeAnim;

  // Predictive Commute Suggestion State
  DailyPath? _suggestedPath;
  String? _suggestedTrafficDelay;
  bool _suggestionDismissed = false;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOutCubic);
    _initLocation();
    _initNotifications();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _locationService.dispose();
    super.dispose();
  }

  Future<void> _initLocation() async {
    final hasPermission = await _locationService.checkAndRequestPermission();
    if (hasPermission) {
      final position = await _locationService.getCurrentPosition();
      if (position != null && mounted) {
        setState(() {
          _currentLatLng = LatLng(position.latitude, position.longitude);
          _isLoadingLocation = false;
        });
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(_currentLatLng!, AppDefaults.defaultZoom),
        );
        // Check for predictive commute suggestion now that we have coordinates
        _checkSuggestedCommute();
      }
    } else {
      if (mounted) setState(() => _isLoadingLocation = false);
    }
    _fadeCtrl.forward();
  }

  // ─── Notification Initialization (Cold & Warm Boot) ───────────────────

  Future<void> _initNotifications() async {
    final flnp = FlutterLocalNotificationsPlugin();

    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );

    await flnp.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // Warm boot: app is running in background/foreground
        final payloadStr = response.payload;
        if (payloadStr != null && payloadStr.isNotEmpty) {
          _handleNotificationPayload(payloadStr);
        }
      },
    );

    // Cold boot: app was completely killed, user tapped notification to launch
    final launchDetails = await flnp.getNotificationAppLaunchDetails();
    if (launchDetails != null && launchDetails.didNotificationLaunchApp) {
      final payloadStr = launchDetails.notificationResponse?.payload;
      if (payloadStr != null && payloadStr.isNotEmpty) {
        // Defer navigation until the widget tree is fully mounted
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _handleNotificationPayload(payloadStr);
        });
      }
    }
  }

  /// Parse the notification JSON payload and navigate to /tracking.
  void _handleNotificationPayload(String payloadStr) {
    try {
      final Map<String, dynamic> data = json.decode(payloadStr);
      final lat = (data['destLat'] as num).toDouble();
      final lng = (data['destLng'] as num).toDouble();
      final name = data['destName'] as String;

      // Set destination state first
      setState(() {
        _destinationLatLng = LatLng(lat, lng);
        _destinationName = name;
      });

      // Navigate to tracking
      _startTracking();
    } catch (e) {
      debugPrint('⚠️ Error handling notification payload: $e');
    }
  }

  // ─── Predictive Commute Suggestion Engine ─────────────────────────────

  Future<void> _checkSuggestedCommute() async {
    if (_currentLatLng == null || _suggestionDismissed) return;

    try {
      final now = DateTime.now();
      final dayOfWeek = now.weekday;
      final paths = await DatabaseService.instance.fetchPathsForDay(dayOfWeek);

      if (paths.isEmpty) return;

      final currentMinutes = now.hour * 60 + now.minute;

      for (final path in paths) {
        // 1. Time Check: departure within ±30 minutes
        final departMinutes = path.typicalDepartHour * 60 + path.typicalDepartMinute;
        final diff = (departMinutes - currentMinutes).abs();

        if (diff <= 30) {
          // 2. Spatial Check: current location within 500m of path origin
          final distToOrigin = DistanceService.calculateDistance(
            startLat: _currentLatLng!.latitude,
            startLng: _currentLatLng!.longitude,
            endLat: path.originLat,
            endLng: path.originLng,
          );

          if (distToOrigin <= 500.0) {
            // Match found — fetch latest traffic alert if any
            String? delayText;
            final alert = await DatabaseService.instance
                .fetchLatestAlertForPath(path.id ?? 0);
            if (alert != null && alert.delayMinutes > 2.0) {
              delayText = alert.delayLabel;
            }

            if (mounted) {
              setState(() {
                _suggestedPath = path;
                _suggestedTrafficDelay = delayText;
              });
            }
            return; // First match wins
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ Error checking suggested commute: $e');
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
    _setMapStyle();
    if (_currentLatLng != null) {
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(_currentLatLng!, AppDefaults.defaultZoom),
      );
    }
  }

  void _setMapStyle() {
    _mapStyle = _isTransitMode
        ? MapStyles.transitNightModeJson
        : MapStyles.standardModeJson;
    if (mounted) setState(() {});
  }

  void _onPlaceSelected(double lat, double lng, String name) {
    setState(() {
      _destinationLatLng = LatLng(lat, lng);
      _destinationName   = name;
    });
    if (_currentLatLng != null) {
      final bounds = LatLngBounds(
        southwest: LatLng(
          math.min(_currentLatLng!.latitude,  lat),
          math.min(_currentLatLng!.longitude, lng),
        ),
        northeast: LatLng(
          math.max(_currentLatLng!.latitude,  lat),
          math.max(_currentLatLng!.longitude, lng),
        ),
      );
      _mapController?.animateCamera(CameraUpdate.newLatLngBounds(bounds, 80));
    } else {
      _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(LatLng(lat, lng), AppDefaults.defaultZoom));
    }
  }

  void _onMapTap(LatLng position) {
    setState(() {
      _destinationLatLng = position;
      _destinationName =
          '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
    });
  }

  Future<void> _startTracking({bool saveRoute = false}) async {
    String? customName;
    if (saveRoute) {
      final nameCtrl = TextEditingController();
      customName = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.darkSurface,
          title: const Text('Save Route',
              style: TextStyle(color: AppColors.textPrimary)),
          content: TextField(
            controller: nameCtrl,
            style: const TextStyle(color: AppColors.textPrimary),
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'e.g., Morning Commute',
              hintStyle: TextStyle(color: AppColors.textTertiary),
              enabledBorder: UnderlineInputBorder(
                  borderSide: BorderSide(color: AppColors.glassBorder)),
              focusedBorder: const UnderlineInputBorder(
                  borderSide: BorderSide(color: AppColors.accentPrimary)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, nameCtrl.text),
              child: const Text('Save & Start',
                  style: TextStyle(color: AppColors.accentPrimary)),
            ),
          ],
        ),
      );
      if (customName == null || customName.isEmpty) return;
    }

    if (_waypoints.isNotEmpty) {
      final allWaypoints = List<Waypoint>.from(_waypoints);
      if (_destinationLatLng != null) {
        allWaypoints.add(Waypoint(
          id: Waypoint.generateId(),
          lat: _destinationLatLng!.latitude,
          lng: _destinationLatLng!.longitude,
          name: _destinationName.isNotEmpty ? _destinationName : 'Final Destination',
          order: allWaypoints.length,
        ));
      }
      final trip = TripRoute(waypoints: allWaypoints, name: customName ?? 'My Trip');
      if (saveRoute && customName != null) {
        final saved = SavedRoute.fromTripRoute(trip, customName);
        await ref.read(savedRoutesProvider.notifier).saveRoute(saved);
      }
      ref.read(tripProvider.notifier).startTrip(trip);
      final firstWp = trip.waypoints.first;
      double initialDistance = 0;
      if (_currentLatLng != null) {
        initialDistance = DistanceService.calculateDistance(
          startLat: _currentLatLng!.latitude,
          startLng: _currentLatLng!.longitude,
          endLat: firstWp.lat,
          endLng: firstWp.lng,
        );
      }
      _fadeCtrl.reverse();
      setState(() {
        _isTransitMode = true;
      });
      _setMapStyle();
      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted) {
        Navigator.pushNamed(context, '/tracking', arguments: {
          'destLat': firstWp.lat,
          'destLng': firstWp.lng,
          'destName': firstWp.name,
          'initialDistance': initialDistance,
        }).then((_) {
          if (mounted) {
            setState(() {
              _isTransitMode = false;
              _waypoints.clear();
            });
            _setMapStyle();
            _fadeCtrl.forward();
          }
        });
      }
      return;
    }

    if (_destinationLatLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a destination first')),
      );
      return;
    }

    ref.read(tripProvider.notifier).startSingleDestination(
      lat: _destinationLatLng!.latitude,
      lng: _destinationLatLng!.longitude,
      name: customName ?? _destinationName,
    );
    if (saveRoute && customName != null) {
      final tripState = ref.read(tripProvider);
      if (tripState.activeTrip != null) {
        final saved = SavedRoute.fromTripRoute(tripState.activeTrip!, customName);
        await ref.read(savedRoutesProvider.notifier).saveRoute(saved);
      }
    }

    double initialDistance = 0;
    if (_currentLatLng != null) {
      initialDistance = DistanceService.calculateDistance(
        startLat: _currentLatLng!.latitude,
        startLng: _currentLatLng!.longitude,
        endLat: _destinationLatLng!.latitude,
        endLng: _destinationLatLng!.longitude,
      );
    }

    _fadeCtrl.reverse();
    setState(() {
      _isTransitMode = true;
    });
    _setMapStyle();
    await Future.delayed(const Duration(milliseconds: 800));

    if (mounted) {
      Navigator.pushNamed(context, '/tracking', arguments: {
        'destLat': _destinationLatLng!.latitude,
        'destLng': _destinationLatLng!.longitude,
        'destName': _destinationName,
        'initialDistance': initialDistance,
      }).then((_) {
        if (mounted) {
          setState(() {
            _isTransitMode = false;
          });
          _setMapStyle();
          _fadeCtrl.forward();
        }
      });
    }
  }

  void _showProfilePopup() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const ProfileQuickInfo(),
    );
  }

  void _onNavItemSelected(int index) {
    setState(() => _navIndex = index);
    switch (index) {
      case 1: // Bus icon → Saved Routes
        Navigator.pushNamed(context, '/saved-routes').then((_) {
          if (mounted) setState(() => _navIndex = 2);
        });
        break;
      case 3: // Shield icon → POI Reminders
        Navigator.pushNamed(context, '/poi-reminders').then((_) {
          if (mounted) setState(() => _navIndex = 2);
        });
        break;
      case 4: // Profile avatar
        _showProfilePopup();
        if (mounted) setState(() => _navIndex = 2);
        break;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mq = MediaQuery.of(context);
    final double safeTop    = mq.padding.top;
    final double safeBottom = mq.padding.bottom;

    // Build markers and polylines (real map only)
    final Set<Marker> markers = {};
    if (_destinationLatLng != null) {
      markers.add(Marker(
        markerId: const MarkerId('destination'),
        position: _destinationLatLng!,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
      ));
    }
    final Set<Polyline> polylines = {};
    if (_currentLatLng != null && _destinationLatLng != null) {
      polylines.add(Polyline(
        polylineId: const PolylineId('route'),
        points: [_currentLatLng!, _destinationLatLng!],
        color: AppColors.accentPrimary.withValues(alpha: 0.8),
        width: 4,
        patterns: [PatternItem.dash(20), PatternItem.gap(10)],
      ));
    }

    return Scaffold(
      extendBody: true,
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // 0. MAP CANVAS — full-bleed background
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          Positioned.fill(
            child: _isLoadingLocation
                ? Container(
                    decoration: BoxDecoration(
                        gradient: AppColors.backgroundGradient(context)),
                    child: const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.accentPrimary),
                    ),
                  )
                : (AppDefaults.useMockMap
                    ? _buildMockMap(context, isDark)
                    : GoogleMap(
                        onMapCreated: _onMapCreated,
                        initialCameraPosition: CameraPosition(
                          target: _currentLatLng ??
                              const LatLng(AppDefaults.defaultLat,
                                  AppDefaults.defaultLng),
                          zoom: AppDefaults.defaultZoom,
                        ),
                        onTap: _onMapTap,
                        mapType: _mapType,
                        markers: markers,
                        polylines: polylines,
                        style: _mapType == MapType.normal ? _mapStyle : null,
                        trafficEnabled: _suggestedPath != null || _destinationLatLng != null,
                        myLocationEnabled: true,
                        myLocationButtonEnabled: false,
                        compassEnabled: false,
                        mapToolbarEnabled: false,
                        zoomControlsEnabled: false,
                      )),
          ),

          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // 1. VIGNETTE OVERLAYS — top + bottom refractive gradients
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // Top vignette
          Positioned(
            top: 0, left: 0, right: 0,
            height: 128,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? [
                            AppColors.darkBackground.withValues(alpha: 0.60),
                            Colors.transparent,
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.40),
                            Colors.transparent,
                          ],
                  ),
                ),
              ),
            ),
          ),
          // Bottom vignette
          Positioned(
            bottom: 0, left: 0, right: 0,
            height: 128,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: isDark
                        ? [
                            AppColors.darkBackground.withValues(alpha: 0.60),
                            Colors.transparent,
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.40),
                            Colors.transparent,
                          ],
                  ),
                ),
              ),
            ),
          ),

          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // 2. LIGHT-MODE DISTANCE RULER — vertical line on left edge
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          if (!isDark)
            Positioned(
              left: 40,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Center(
                  child: SizedBox(
                    height: 160,
                    width: 2,
                    child: CustomPaint(painter: _RulerPainter()),
                  ),
                ),
              ),
            ),

          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // 3. WEATHER PILL — top-left, safe-area aware
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          Positioned(
            top: safeTop + 16,
            left: 24,
            child: FadeTransition(
              opacity: _fadeAnim,
              child: WeatherPill(
                temperature: '26°C',
                icon: Icons.cloud_rounded, // ignored; auto-selected by pill
                latitude: _currentLatLng?.latitude,
                longitude: _currentLatLng?.longitude,
              ),
            ),
          ),

          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // 3b. EXPANDABLE SEARCH — top-right, compact glass field
          //     Phase 1: Expands to full-width on tap with Cancel slide-in
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          Positioned(
            top: safeTop + 16,
            right: 24,
            child: FadeTransition(
              opacity: _fadeAnim,
              child: ExpandableSearchBar(
                onSearch: (query) {
                  // Trigger destination search with the query
                  showDialog(
                    context: context,
                    builder: (context) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: DestinationSearch(onPlaceSelected: _onPlaceSelected),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // 4a. SUGGESTED COMMUTE CARD — predictive suggestion overlay
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          if (_suggestedPath != null && _destinationLatLng == null)
            Positioned(
              left: AppSpacing.md,
              right: AppSpacing.md,
              bottom: safeBottom + 100,
              child: FadeTransition(
                opacity: _fadeAnim,
                child: GlassCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.accentPrimary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.radar_rounded,
                              color: AppColors.accentPrimary,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Heading to ${_suggestedPath!.routeName}?',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Typically departs at ${_suggestedPath!.departureTimeLabel}'
                                  '${_suggestedTrafficDelay != null ? ' · $_suggestedTrafficDelay' : ''}',
                                  style: TextStyle(
                                    color: _suggestedTrafficDelay != null
                                        ? AppColors.warning
                                        : AppColors.textTertiary,
                                    fontSize: 11,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: Colors.white54, size: 18),
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              setState(() {
                                _suggestedPath = null;
                                _suggestionDismissed = true;
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: GlassButton(
                          label: 'Start Commute Tracking',
                          icon: Icons.navigation_rounded,
                          onPressed: () {
                            _onPlaceSelected(
                              _suggestedPath!.destLat,
                              _suggestedPath!.destLng,
                              _suggestedPath!.routeName,
                            );
                            _startTracking();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // 4b. DESTINATION INFO CARD — above nav dock when destination set
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          if (_destinationLatLng != null)
            Positioned(
              left: AppSpacing.md,
              right: AppSpacing.md,
              bottom: safeBottom + 100,
              child: FadeTransition(
                opacity: _fadeAnim,
                child: GlassCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.place_rounded,
                              color: AppColors.accentSecondary, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _destinationName.isNotEmpty
                                  ? _destinationName
                                  : 'Destination',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: GlassButton(
                          label: 'Start Tracking',
                          icon: Icons.navigation_rounded,
                          onPressed: () => _startTracking(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // 5. RIGHT SIDE CONTROL STACK — Compass / 3D / Earth
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          Positioned(
            right: 24,
            bottom: safeBottom + 100,
            child: FadeTransition(
              opacity: _fadeAnim,
              child: AdvancedSidePill(
                isSatellite: _mapType == MapType.satellite,
                onLocationTap: () {
                  if (_currentLatLng != null) {
                    _mapController?.animateCamera(
                      CameraUpdate.newLatLngZoom(
                          _currentLatLng!, AppDefaults.defaultZoom),
                    );
                  }
                },
                onEarthTap: () {
                  setState(() {
                    _mapType = _mapType == MapType.normal
                        ? MapType.satellite
                        : MapType.normal;
                  });
                },
                onCompassTap: () {
                  _mapController?.animateCamera(
                    CameraUpdate.newCameraPosition(
                      CameraPosition(
                        target: _currentLatLng ??
                            const LatLng(
                                AppDefaults.defaultLat, AppDefaults.defaultLng),
                        zoom: AppDefaults.defaultZoom,
                        bearing: 0,
                        tilt: 0,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          // 6. GLOOP NAV BAR — Bottom Center, SafeArea-aware
          //    Phase 1+3: Adaptive floating nav with gloop physics indicator
          // ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
          Positioned(
            bottom: safeBottom + 24,
            left: 0,
            right: 0,
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Center(
                child: GloopNavBar(
                  selectedIndex: _navIndex,
                  onItemSelected: _onNavItemSelected,
                  onSearchTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: DestinationSearch(onPlaceSelected: _onPlaceSelected),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // MOCK MAP — "Luminous Tech" style
  // Dark : obsidian base + rotated cyan wireframe grid + satellite overlay
  // Light: soft mint base + 3D perspective wireframe SVG + light overlay
  // ─────────────────────────────────────────────────────────────────────────
  Widget _buildMockMap(BuildContext context, bool isDark) {
    return Stack(
      children: [
        // Base color
        Container(
          color: isDark ? AppColors.darkBackground : const Color(0xFFF2F4EC),
        ),

        // Diagonal gradient wash (matches reference bg-gradient-to-tr)
        if (!isDark)
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFFE8EDE4), Colors.white, Colors.transparent],
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),

        // Wireframe building overlay
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: isDark
                  ? _DarkWireframePainter()
                  : _LightWireframePainter(),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// PAINTERS
// ─────────────────────────────────────────────────────────────────────────────

/// Light mode: 3D perspective building wireframe (matches the SVG in Light_mode_code.html).
/// Paths are scaled to fill the canvas proportionally.
class _LightWireframePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double sx = size.width  / 800;
    final double sy = size.height / 800;

    final stroke = Paint()
      ..color = const Color(0xFF00D2FF).withValues(alpha: 0.20) // #00D2FF opacity-20
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;

    // Reference path 1: building footprint
    final buildingPath = Path()
      ..moveTo(100*sx, 600*sy)
      ..lineTo(300*sx, 500*sy)
      ..lineTo(500*sx, 550*sy)
      ..lineTo(700*sx, 450*sy)
      ..lineTo(700*sx, 250*sy)
      ..lineTo(500*sx, 350*sy)
      ..lineTo(300*sx, 300*sy)
      ..lineTo(100*sx, 400*sy)
      ..close();
    canvas.drawPath(buildingPath, stroke);

    // Reference path 2: vertical + connecting lines
    final detailPath = Path()
      ..moveTo(300*sx, 500*sy)..lineTo(300*sx, 300*sy)
      ..moveTo(500*sx, 550*sy)..lineTo(500*sx, 350*sy)
      ..moveTo(100*sx, 400*sy)..lineTo(300*sx, 300*sy)
      ..moveTo(300*sx, 500*sy)..lineTo(500*sx, 550*sy)
      ..moveTo(300*sx, 300*sy)..lineTo(500*sx, 350*sy);
    canvas.drawPath(detailPath, stroke);

    // Node circles — #6C63FF fill-opacity 0.5
    final dot = Paint()
      ..color = const Color(0xFF6C63FF).withValues(alpha: 0.50)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(300*sx, 500*sy), 4*sx, dot);
    canvas.drawCircle(Offset(500*sx, 550*sy), 4*sx, dot);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Dark mode: rotated rectangular grid (matches the tilted grid div in Dark_mode_code.html).
/// Draws a -12° rotated building footprint grid of cyan lines at 30–40% opacity.
class _DarkWireframePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    // Center + rotate -12° (matching `transform -rotate-12`)
    final cx = size.width  / 2;
    final cy = size.height / 2;
    canvas.translate(cx, cy);
    canvas.rotate(-12 * math.pi / 180);
    canvas.translate(-cx, -cy);

    final double w = size.width  * 0.80; // w-[80%]
    final double h = size.height * 0.60; // h-[60%]
    final double ox = (size.width  - w) / 2;
    final double oy = (size.height - h) / 2;

    final outerBorder = Paint()
      ..color = const Color(0xFF00D2FF).withValues(alpha: 0.30) // border-secondary/30
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // Outer rounded rect — border-2 border-secondary/30 rounded-3xl
    final outerRR = RRect.fromRectAndRadius(
      Rect.fromLTWH(ox, oy, w, h),
      const Radius.circular(24),
    );
    canvas.drawRRect(outerRR, outerBorder);

    // Inner grid — 4 cols × 3 rows, gap-4, p-8
    final double pad  = 32.0;
    final double gap  = 16.0;
    final double cellW = (w - pad * 2 - gap * 3) / 4;
    final double cellH = (h - pad * 2 - gap * 2) / 3;

    final cellPaint = Paint()
      ..color = const Color(0xFF00D2FF).withValues(alpha: 0.40) // border-secondary/40
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Reference cells (col-span aware):
    //   Row 0: [1] [2 colspan=2] [1]
    //   Row 1: [2 colspan=2 rowspan=2] [1] [1]
    //   Row 2: (bottom of rowspan) [1]
    final List<List<int>> layout = [
      // [col, row, colSpan, rowSpan]
      [0, 0, 1, 1], [1, 0, 2, 1], [3, 0, 1, 1],
      [0, 1, 2, 2], [2, 1, 1, 1], [3, 1, 1, 1],
      [2, 2, 1, 1],
    ];

    for (final cell in layout) {
      final int col = cell[0], row = cell[1], cs = cell[2], rs = cell[3];
      final double x = ox + pad + col * (cellW + gap);
      final double y = oy + pad + row * (cellH + gap);
      final double cw = cs * cellW + (cs - 1) * gap;
      final double ch = rs * cellH + (rs - 1) * gap;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, cw, ch), const Radius.circular(8)),
        cellPaint,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Light-mode vertical distance ruler — gradient line with endpoint dots.
class _RulerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          const Color(0xFF675DF9).withValues(alpha: 0.50), // primary-container
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      paint,
    );

    final dotPaint = Paint()
      ..color = const Color(0xFF675DF9).withValues(alpha: 0.50)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(size.width / 2, 0), 4, dotPaint);
    canvas.drawCircle(Offset(size.width / 2, size.height), 4, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
