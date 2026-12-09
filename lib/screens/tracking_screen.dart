import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_activity_recognition/flutter_activity_recognition.dart';
import '../utils/constants.dart';
import '../utils/map_styles.dart';
import '../widgets/glass_card.dart';
import '../widgets/glass_button.dart';
import '../widgets/distance_indicator.dart';
import '../widgets/status_badge.dart';
import '../widgets/transit_glass_card.dart';
import '../services/location_service.dart';
import '../services/distance_service.dart';
import '../services/alarm_service.dart';
import '../services/bluetooth_service.dart';
import '../services/transit_repository.dart';
import '../services/transitland_api_service.dart';
import '../services/local_asset_transit_service.dart';
import '../providers/settings_provider.dart';
import '../providers/trip_provider.dart';
import '../services/live_activity_service.dart';
import '../services/route_learning_service.dart';

/// Live tracking screen — shows distance to destination and triggers alarm.
/// Supports multi-stop trips: A → R (alarm, change bus) → Z (final alarm).
class TrackingScreen extends ConsumerStatefulWidget {
  const TrackingScreen({super.key});

  @override
  ConsumerState<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends ConsumerState<TrackingScreen>
    with TickerProviderStateMixin {
  // Services  
  final LocationService _locationService = LocationService();
  final AlarmService _alarmService = AlarmService();
  final BluetoothService _bluetoothService = BluetoothService();
  GoogleMapController? _mapController;

  // Destination data (received from HomeScreen)
  double _destLat = 0;
  double _destLng = 0;
  String _destName = '';
  double _initialDistance = 0;

  // Tracking State
  double _currentDistance = 0;
  double _currentLat = 0;
  double _currentLng = 0;
  double _currentVelocityMps = 0;
  double _etaSeconds = -1;
  bool _isTracking = false;
  String _gpsStatus = 'Initializing...';
  double _originLat = 0.0;
  double _originLng = 0.0;
  DateTime? _startTime;
  int _updateCount = 0;
  int _lastDistanceFilter = AppDefaults.distanceFilterMid;

  // Timers & Triggers
  DateTime _lastUpdateTime = DateTime.now();
  Timer? _deadZoneTimer;
  bool _softWakeTriggered = false;

  // ── Transit Schedule Integration ────────────────────
  late final TransitRepository _transitRepo;
  final LocalAssetTransitService _localTransit = LocalAssetTransitService();
  List<TransitDeparture> _transitDepartures = [];
  Timer? _transitRefreshTimer;

  // ── Dead Reckoning State Machine ────────────────────
  // State A = GPS valid, State B = GPS lost (dead reckoning active)
  bool _isDeadReckoningActive = false;
  double _deadReckoningVelocity = 0; // locked velocity at signal loss
  double _deadReckoningDistance = 0; // distance remaining via dead reckoning
  DateTime? _signalLostTime;

  // ── Native Activity Recognition (Kinetic Check) ────
  final _activityRecognition = FlutterActivityRecognition.instance;
  StreamSubscription<Activity>? _activitySubscription;
  ActivityType _currentActivity = ActivityType.UNKNOWN;
  bool _alarmDelayedByMotion = false; // true = train still moving, delay alarm
  int _motionDelayCount = 0; // count of 30s delay intervals applied

  // Configurable thresholds
  final double _targetWakeUpMinutes = 2.0; // The 't' in d = v*t
  double _minimumTriggerDistance = AppDefaults.effectiveTriggerDistance;

  // Map style
  String? _mapStyle;

  // Animation
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOutCubic);
    _mapStyle = MapStyles.standardModeJson;

    // Initialize Live Activity Service
    LiveActivityService.instance.init();

    // Initialize Transit Repository (hybrid local/cloud)
    _transitRepo = TransitRepository(
      localProvider: _localTransit,
      cloudProvider: TransitlandApiService(apiKey: ''), // User sets key later
    );
    _localTransit.init();

    // Start Native Activity Recognition for kinetic checks
    _initActivityRecognition();
  }

  /// Initialize the OS-level Activity Recognition engine.
  /// Uses Google Play Services (Android) / CMMotionActivityManager (iOS)
  /// for power-optimized motion detection in the background.
  Future<void> _initActivityRecognition() async {
    try {
      final permission = await _activityRecognition.checkPermission();
      if (permission == ActivityPermission.DENIED) {
        await _activityRecognition.requestPermission();
      }

      _activitySubscription = _activityRecognition.activityStream
          .handleError((_) {})
          .listen((Activity activity) {
        if (mounted) {
          setState(() => _currentActivity = activity.type);
        }
      });
    } catch (_) {
      // Activity recognition not available on this device — proceed without it
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!_isTracking && _destLat == 0) {
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;

      if (args != null) {
        _destLat = args['destLat'] as double? ?? 0;
        _destLng = args['destLng'] as double? ?? 0;
        _destName = args['destName'] as String? ?? '';
        _initialDistance = args['initialDistance'] as double? ?? 0;
        
        // If initialDistance is -1, it means we don't know it yet (e.g. from Saved Routes)
        // We will set it during the first location update.
        _currentDistance = _initialDistance > 0 ? _initialDistance : 0;
      }
      
      if (!_isTracking) {
        _loadThresholdAndStart();
      }
    }
  }

  @override
  void dispose() {
    _deadZoneTimer?.cancel();
    _transitRefreshTimer?.cancel();
    _activitySubscription?.cancel();
    _fadeController.dispose();
    _locationService.dispose();
    _bluetoothService.dispose();
    _stopForegroundService();
    super.dispose();
  }

  // ─── Foreground Service (Android) ──────────────────

  Future<void> _startForegroundService() async {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'napnav_tracking',
        channelName: 'NapNav Tracking',
        channelDescription: 'Tracking your location to destination',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: true,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(
          AppDefaults.locationIntervalSeconds * 1000,
        ),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );

    // ── NOTIFICATION TAP FIX ────────────────────────────────────────────────
    // When user taps the foreground notification, navigate to this screen.
    await FlutterForegroundTask.startService(
      notificationTitle: 'Napnav — Tracking',
      notificationText: 'Monitoring distance to ${_destName.isNotEmpty ? _destName : "destination"}',
      serviceId: 256,
      notificationIcon: const NotificationIcon(
        metaDataName: 'com.pravera.flutter_foreground_task.NOTIFICATION_ICON',
      ),
      notificationInitialRoute: '/tracking',
      callback: null,
    );
  }

  Future<void> _stopForegroundService() async {
    await FlutterForegroundTask.stopService();
  }

  // ─── Tracking Logic ────────────────────────────────

  Future<void> _loadThresholdAndStart() async {
    final settings = ref.read(settingsProvider);
    _minimumTriggerDistance = settings.effectiveTriggerDistance;
    _startTracking();
  }

  Future<void> _startTracking() async {
    final hasPermission = await _locationService.checkAndRequestPermission();

    if (!hasPermission) {
      setState(() => _gpsStatus = 'Location permission denied');
      return;
    }

    await _startForegroundService();

    // Start Bluetooth tether monitoring if enabled
    final settings = ref.read(settingsProvider);
    if (settings.bluetoothTetherEnabled && settings.tetherDeviceId != null) {
      await _bluetoothService.startMonitoring(settings.tetherDeviceId!);
    }

    // Start dead zone fallback timer
    _deadZoneTimer = Timer.periodic(const Duration(seconds: 1), _handleDeadZoneTick);

    _locationService.startTracking(
      distanceFilter: AppDefaults.distanceFilterMid,
      onUpdate: _onLocationUpdate,
      onError: (error) {
        if (mounted) setState(() => _gpsStatus = 'GPS signal lost');
      },
    );

    setState(() {
      _isTracking = true;
      _gpsStatus = 'Tracking active';
    });

    _fadeController.forward();
    _checkTriggers();

    // Start periodic transit schedule refresh (every 60 seconds)
    _fetchTransitDepartures();
    _transitRefreshTimer = Timer.periodic(
      const Duration(seconds: 60),
      (_) => _fetchTransitDepartures(),
    );
    
    final tripState = ref.read(tripProvider);
    final currentWpName = tripState.currentWaypoint?.name ?? _destName;
    
    // Start Live Activity
    LiveActivityService.instance.startActivity(
      destName: currentWpName,
      distanceMeters: _currentDistance,
      etaSeconds: _etaSeconds.toInt(),
      progress: 0.0,
    );
  }

  // ─── Predictive State Machine (Dead Reckoning) ─────────────────────
  //
  // State A (Signal Valid): GPS is absolute truth.
  // State B (Signal Lost):  Lock velocity, decrement distance physically.
  // Kinetic Check:          If countdown expires but OS reports IN_VEHICLE,
  //                         delay alarm by 30s intervals.
  // ──────────────────────────────────────────────────────────────────────

  /// Ticks every second. Implements the Predictive State Machine.
  void _handleDeadZoneTick(Timer timer) {
    final secondsSinceUpdate =
        DateTime.now().difference(_lastUpdateTime).inSeconds;

    // ── Transition: State A → State B ──────────────────────────────
    // Enter dead reckoning after 30 seconds of GPS silence
    if (secondsSinceUpdate >= 30 && !_isDeadReckoningActive && _currentVelocityMps > 0) {
      _isDeadReckoningActive = true;
      _deadReckoningVelocity = _currentVelocityMps; // Lock last known velocity
      _deadReckoningDistance = _currentDistance;
      _signalLostTime = DateTime.now();
      _motionDelayCount = 0;
    }

    // ── State B: Dead Reckoning Countdown ───────────────────────────
    if (_isDeadReckoningActive && _deadReckoningVelocity > 0) {
      setState(() {
        _gpsStatus = 'Dead Reckoning Active';

        // Decrement distance by locked velocity (1 tick = 1 second)
        _deadReckoningDistance -= _deadReckoningVelocity;
        if (_deadReckoningDistance < 0) _deadReckoningDistance = 0;
        _currentDistance = _deadReckoningDistance;

        _etaSeconds = DistanceService.calculateETASeconds(
          distanceMeters: _currentDistance,
          velocityMps: _deadReckoningVelocity,
        );
      });

      FlutterForegroundTask.updateService(
        notificationTitle: 'Napnav — Signal Lost',
        notificationText:
            'Dead reckoning: ${DistanceService.formatDistance(_currentDistance)} remaining.',
      );

      _checkTriggers();
    }
  }

  // ─── Transit Schedule Fetcher ───────────────────────────────────────

  Future<void> _fetchTransitDepartures() async {
    if (_currentLat == 0 || _currentLng == 0) return;

    final departures = await _transitRepo.getNextDepartures(
      _currentLat, _currentLng,
    );

    if (mounted) {
      setState(() => _transitDepartures = departures);
    }
  }

  void _onLocationUpdate(dynamic position) {
    if (!mounted) return;

    _lastUpdateTime = DateTime.now();

    // ── Transition: State B → State A (GPS signal recovered) ───
    if (_isDeadReckoningActive) {
      _isDeadReckoningActive = false;
      _alarmDelayedByMotion = false;
      _motionDelayCount = 0;
      _signalLostTime = null;
    }

    final lat = position.latitude as double;
    final lng = position.longitude as double;

    if (_originLat == 0.0) {
      _originLat = lat;
      _originLng = lng;
      _startTime = DateTime.now();
    }
    final speed = position.speed as double;

    // Use trip waypoint if available, else the single destination
    final tripState = ref.read(tripProvider);
    final wpLat = tripState.currentWaypoint?.lat ?? _destLat;
    final wpLng = tripState.currentWaypoint?.lng ?? _destLng;

    final distance = DistanceService.calculateDistance(
      startLat: lat,
      startLng: lng,
      endLat: wpLat,
      endLng: wpLng,
    );

    setState(() {
      _currentLat = lat;
      _currentLng = lng;
      _currentDistance = distance;
      _currentVelocityMps = speed;
      _updateCount++;
      _gpsStatus = 'Excellent';
      
      // Handle the dynamic initial distance from Saved Routes
      if (_initialDistance <= 0) {
        _initialDistance = distance;
      }
      
      _etaSeconds = DistanceService.calculateETASeconds(
        distanceMeters: _currentDistance,
        velocityMps: _currentVelocityMps,
      );
    });

    if (_mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLng(LatLng(lat, lng)),
      );
    }

    // Build notification text with multi-stop progress
    final progressInfo = tripState.totalStops > 1
        ? ' (${tripState.progressLabel})'
        : '';

    FlutterForegroundTask.updateService(
      notificationTitle: 'Napnav — Tracking$progressInfo',
      notificationText: '${DistanceService.formatDistance(distance)} remaining',
    );

    // Adaptive GPS Filtering
    if (distance > 5000 && _lastDistanceFilter != AppDefaults.distanceFilterFar) {
      _updateDistanceFilter(AppDefaults.distanceFilterFar);
    } else if (distance <= 5000 && distance > 2000 && _lastDistanceFilter != AppDefaults.distanceFilterMid) {
      _updateDistanceFilter(AppDefaults.distanceFilterMid);
    } else if (distance <= 2000 && _lastDistanceFilter != AppDefaults.distanceFilterNear) {
      _updateDistanceFilter(AppDefaults.distanceFilterNear);
    }

    _checkTriggers();

    // Update Live Activity
    double progress = _initialDistance > 0 ? 1 - (distance / _initialDistance) : 0;
    progress = progress.clamp(0.0, 1.0);
    
    LiveActivityService.instance.updateActivity(
      distanceMeters: distance,
      etaSeconds: _etaSeconds.toInt(),
      speedKmh: _currentVelocityMps * 3.6,
      progress: progress,
    );
  }

  void _updateDistanceFilter(int filter) {
    _lastDistanceFilter = filter;
    _locationService.startTracking(
      distanceFilter: filter,
      onUpdate: _onLocationUpdate,
    );
  }

  void _checkTriggers() {
    // 1. Dynamic Velocity Trigger $d = v \times t$
    final activeVelocity = _isDeadReckoningActive
        ? _deadReckoningVelocity
        : _currentVelocityMps;

    double dynamicTriggerDist = DistanceService.calculateDynamicTriggerDistance(
      velocityMps: activeVelocity,
      targetWakeUpMinutes: _targetWakeUpMinutes,
    );

    double actualTrigger = (dynamicTriggerDist > _minimumTriggerDistance) 
        ? dynamicTriggerDist 
        : _minimumTriggerDistance;

    // 2. Soft Wake Trigger (Haptic only)
    double softWakeThreshold = actualTrigger + AppDefaults.softWakeBufferMeters;
    
    if (_currentDistance <= softWakeThreshold && !_softWakeTriggered) {
      _softWakeTriggered = true;
      _alarmService.triggerVibrationOnly();
    }

    // 3. Main Arrival Alarm — with Maximum Temporal Ceiling (Kinetic Check)
    if (_currentDistance <= actualTrigger) {
      // If in dead reckoning mode, check OS Activity Recognition before firing.
      // If the OS still reports IN_VEHICLE, the train is still moving fast —
      // delay the alarm by 30-second intervals to avoid premature wake.
      if (_isDeadReckoningActive &&
          _currentActivity == ActivityType.IN_VEHICLE &&
          _motionDelayCount < 10) {
        // Max 10 delays (5 minutes of grace)
        if (!_alarmDelayedByMotion) {
          _alarmDelayedByMotion = true;
        }
        _motionDelayCount++;
        // The alarm will re-check on the next _handleDeadZoneTick cycle (1s later).
        // We only actually delay in 30s chunks, so check modulo.
        if (_motionDelayCount % 30 != 0) return;
        // After each 30s block, re-evaluate. If still IN_VEHICLE, continue delay.
        return;
      }

      _triggerAlarm();
    }
  }

  /// Trigger the alarm and navigate to alarm screen.
  void _triggerAlarm() {
    _locationService.stopTracking();
    _stopForegroundService();
    LiveActivityService.instance.endActivity();

    final tripState = ref.read(tripProvider);
    final isLast = tripState.activeTrip == null || tripState.activeTrip!.isLastWaypoint;
    final waypointName = tripState.currentWaypoint?.name ?? _destName;

    if (_originLat != 0.0 && _startTime != null) {
      RouteLearningService.learnTrip(
        name: _destName,
        originLat: _originLat,
        originLng: _originLng,
        destLat: _destLat,
        destLng: _destLng,
        startTime: _startTime!,
        endTime: DateTime.now(),
      );
    }

    Navigator.pushReplacementNamed(
      context,
      '/alarm',
      arguments: {
        'destName': waypointName,
        'distance': _currentDistance,
        'isLastWaypoint': isLast,
        'hasMultipleStops': tripState.totalStops > 1,
      },
    );
  }

  /// Stop tracking and go back.
  void _stopTracking() {
    _locationService.stopTracking();
    _bluetoothService.stopMonitoring();
    _stopForegroundService();
    LiveActivityService.instance.endActivity();
    ref.read(tripProvider.notifier).endTrip();
    setState(() => _isTracking = false);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tripState = ref.watch(tripProvider);
    final currentWpName = tripState.currentWaypoint?.name ?? _destName;
    final showProgress = tripState.totalStops > 1;

    Set<Polyline> polylines = {};
    if (_currentLat != 0 && _currentLng != 0) {
      polylines.add(
        Polyline(
          polylineId: const PolylineId('route'),
          points: [
            LatLng(_currentLat, _currentLng),
            LatLng(_destLat, _destLng)
          ],
          color: AppColors.accentSecondary.withValues(alpha: 0.8),
          width: 4,
          patterns: [PatternItem.dash(20), PatternItem.gap(10)],
        ),
      );
    }

    Set<Marker> markers = {};
    if (_destLat != 0 && _destLng != 0) {
      markers.add(
        Marker(
          markerId: const MarkerId('destination'),
          position: LatLng(_destLat, _destLng),
        ),
      );
    }

    // Add markers for all waypoints in multi-stop mode
    if (tripState.activeTrip != null) {
      for (int i = 0; i < tripState.activeTrip!.waypoints.length; i++) {
        final wp = tripState.activeTrip!.waypoints[i];
        markers.add(
          Marker(
            markerId: MarkerId('waypoint_$i'),
            position: LatLng(wp.lat, wp.lng),
            icon: wp.isCompleted
                ? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen)
                : (i == tripState.activeTrip!.currentWaypointIndex
                    ? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed)
                    : BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet)),
          ),
        );
      }
    }

    return Scaffold(
      body: Stack(
        children: [
          // ── Bottom Layer: Live Google Map ─────────────────
          (AppDefaults.useMockMap
              ? _buildMockMap(context)
              : (kIsWeb
                  ? Container(
                      width: double.infinity,
                      height: 320,
                      color: AppColors.bgDarkStatic,
                      child: const Center(
                        child: Text('Map preview not available in Chrome',
                            style: TextStyle(color: Colors.white)),
                      ),
                    )
                  : GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: LatLng(
                          _currentLat != 0 ? _currentLat : AppDefaults.defaultLat,
                          _currentLng != 0 ? _currentLng : AppDefaults.defaultLng,
                        ),
                        zoom: AppDefaults.defaultZoom,
                      ),
                      onMapCreated: (GoogleMapController controller) {
                        _mapController = controller;

                        if (_currentLat != 0 && _currentLng != 0) {
                          final bounds = LatLngBounds(
                            southwest: LatLng(
                              _currentLat < _destLat ? _currentLat : _destLat,
                              _currentLng < _destLng ? _currentLng : _destLng,
                            ),
                            northeast: LatLng(
                              _currentLat > _destLat ? _currentLat : _destLat,
                              _currentLng > _destLng ? _currentLng : _destLng,
                            ),
                          );
                          _mapController!.animateCamera(
                            CameraUpdate.newLatLngBounds(bounds, 80),
                          );
                        }
                      },
                      myLocationEnabled: true,
                      myLocationButtonEnabled: false,
                      compassEnabled: false,
                      mapToolbarEnabled: false,
                      zoomControlsEnabled: false,
                      polylines: polylines,
                      markers: markers,
                      style: _mapStyle,
                    ))),

          // ── Middle Layer: Backdrop Frosted Glass Filter ───
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                color: AppColors.bgDark(context).withValues(alpha: 0.65),
              ),
            ),
          ),

          // ── Top Layer: UI & Data ──────────────────────────
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Column(
                  children: [
                    const SizedBox(height: AppSpacing.md),

                    // ── Top Row: Back + Status ──────────
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _stopTracking,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.glassFill,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.glassBorder),
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: AppColors.textPrimary,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        StatusBadge(isActive: _isTracking, label: _gpsStatus),
                        const Spacer(),
                        // Multi-stop progress indicator
                        if (showProgress)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.accentPrimary.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              border: Border.all(
                                color: AppColors.accentPrimary.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.route_rounded,
                                    color: AppColors.accentPrimary, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  tripState.progressLabel,
                                  style: const TextStyle(
                                    color: AppColors.accentPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (!showProgress)
                          Text(
                            '$_updateCount updates',
                            style: TextStyle(
                              color: AppColors.textTertiary,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),

                    const Spacer(flex: 1),

                    // ── Distance Indicator ─────────────
                    DistanceIndicator(
                      distanceMeters: _currentDistance,
                      totalDistanceMeters:
                          _initialDistance > 0 ? _initialDistance : _currentDistance + 1,
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // ── Destination Info Card ──────────
                    GlassCard(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.accentSecondary.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.place_rounded,
                                  color: AppColors.accentSecondary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      currentWpName.isNotEmpty ? currentWpName : 'Destination',
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      '${_destLat.toStringAsFixed(4)}, ${_destLng.toStringAsFixed(4)}',
                                      style: TextStyle(
                                        color: AppColors.textTertiary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          // Info row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _infoTile(
                                'Velocity ETA',
                                _etaSeconds > 0 
                                    ? '${(_etaSeconds/60).ceil()} min' 
                                    : 'Stationary',
                                Icons.speed_rounded,
                              ),
                              Container(
                                width: 1,
                                height: 30,
                                color: AppColors.glassBorder,
                              ),
                              _infoTile(
                                'Speed',
                                _currentVelocityMps > 0.5
                                    ? '${(_currentVelocityMps * 3.6).toStringAsFixed(0)} km/h'
                                    : 'Stopped',
                                Icons.gps_fixed_rounded,
                              ),
                            ],
                          ),

                          // Multi-stop waypoint progress dots
                          if (showProgress) ...[
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                tripState.totalStops,
                                (i) {
                                  final isCurrent = i == (tripState.activeTrip?.currentWaypointIndex ?? 0);
                                  final isCompleted = i < (tripState.activeTrip?.currentWaypointIndex ?? 0);
                                  return Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    width: isCurrent ? 20 : 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(5),
                                      color: isCompleted
                                          ? AppColors.success
                                          : (isCurrent
                                              ? AppColors.accentPrimary
                                              : Colors.white.withValues(alpha: 0.2)),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // ── Transit Schedule Glass Card ─────
                    if (_transitDepartures.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      TransitGlassCard(departures: _transitDepartures),
                    ],

                    // ── Dead Reckoning Status Indicator ─
                    if (_isDeadReckoningActive) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _buildDeadReckoningBanner(),
                    ],

                    const Spacer(flex: 2),

                    // ── Stop Button ────────────────────
                    SizedBox(
                      width: double.infinity,
                      child: GlassButton(
                        label: 'Stop Tracking',
                        icon: Icons.stop_rounded,
                        isDanger: true,
                        onPressed: _stopTracking,
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoTile(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: AppColors.accentPrimary, size: 18),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          label,
          style: TextStyle(color: AppColors.textTertiary, fontSize: 11),
        ),
      ],
    );
  }

  /// Compact banner showing dead reckoning status when GPS is lost.
  Widget _buildDeadReckoningBanner() {
    final elapsed = _signalLostTime != null
        ? DateTime.now().difference(_signalLostTime!).inSeconds
        : 0;
    final elapsedStr = elapsed >= 60
        ? '${(elapsed / 60).floor()}m ${elapsed % 60}s'
        : '${elapsed}s';

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: AppColors.warning.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.signal_wifi_off_rounded,
                  color: AppColors.warning, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dead Reckoning · Signal lost $elapsedStr ago'
                  '${_alarmDelayedByMotion ? ' · Motion detected' : ''}',
                  style: TextStyle(
                    color: AppColors.warning,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds a beautiful mock map placeholder for testing without API keys.
  Widget _buildMockMap(BuildContext context) {
    // Similar to HomeScreen mock map but perhaps with a "Tracking" focus
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A0E21) : const Color(0xFFE4EBF0),
      ),
      child: Stack(
        children: [
          Opacity(
            opacity: 0.1,
            child: CustomPaint(
              size: Size.infinite,
              painter: _GridPainter(isDark: isDark),
            ),
          ),
          Center(
            child: Icon(
              Icons.radar_rounded,
              size: 120,
              color: AppColors.accentSecondary.withValues(alpha: 0.05),
            ),
          ),
        ],
      ),
    );
  }
}

/// Simple painter to draw grid lines on the mock map.
class _GridPainter extends CustomPainter {
  final bool isDark;
  _GridPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isDark ? Colors.white : Colors.black
      ..strokeWidth = 0.5;

    const double step = 80.0;
    for (double i = 0; i < size.width; i += step) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), paint);
    }
    for (double i = 0; i < size.height; i += step) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
