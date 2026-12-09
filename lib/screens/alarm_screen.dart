import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import '../utils/constants.dart';
import '../services/alarm_service.dart';
import '../services/bluetooth_service.dart';
import '../providers/settings_provider.dart';
import '../providers/trip_provider.dart';
import '../widgets/liquid_animated_builder.dart';

/// Full‑screen alarm screen — loud audio + vibration until user stops.
/// In multi-stop mode, shows "Continue to Next Stop" vs. "FINAL DESTINATION".
class AlarmScreen extends ConsumerStatefulWidget {
  const AlarmScreen({super.key});

  @override
  ConsumerState<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends ConsumerState<AlarmScreen>
    with TickerProviderStateMixin {
  final AlarmService _alarmService = AlarmService();
  final BluetoothService _bluetoothService = BluetoothService();
  final LocalAuthentication _localAuth = LocalAuthentication();

  String _destName = '';
  bool _isLastWaypoint = true;
  bool _hasMultipleStops = false;
  bool _isAuthenticating = false;
  bool _showAntiLossWarning = false;

  // Animations
  late AnimationController _pulseController;
  late AnimationController _shakeController;
  late AnimationController _glowController;
  late Animation<double> _pulseAnim;
  late Animation<double> _shakeAnim;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    )..repeat(reverse: true);
    _shakeAnim = Tween<double>(begin: -4, end: 4).animate(_shakeController);

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  bool _hasStartedAlarm = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    if (args != null) {
      _destName = args['destName'] as String? ?? '';
      _isLastWaypoint = args['isLastWaypoint'] as bool? ?? true;
      _hasMultipleStops = args['hasMultipleStops'] as bool? ?? false;
    }
    
    if (!_hasStartedAlarm) {
      _hasStartedAlarm = true;
      _alarmService.startAlarm(_destName);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _shakeController.dispose();
    _glowController.dispose();
    _alarmService.dispose();
    _bluetoothService.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _stopAlarm() async {
    if (_isAuthenticating) return;
    setState(() => _isAuthenticating = true);

    final settings = ref.read(settingsProvider);

    if (settings.requireBiometrics) {
      try {
        final bool canAuthenticateWithBiometrics = await _localAuth.canCheckBiometrics;
        final bool canAuthenticate = canAuthenticateWithBiometrics || await _localAuth.isDeviceSupported();

        if (canAuthenticate) {
          final bool didAuthenticate = await _localAuth.authenticate(
            localizedReason: 'Verify it\'s you to stop the alarm',
            options: const AuthenticationOptions(
              stickyAuth: true,
              biometricOnly: false,
            ),
          );

          if (!didAuthenticate) {
            setState(() => _isAuthenticating = false);
            return;
          }
        }
      } catch (e) {
        debugPrint('Biometric auth error: $e');
      }
    }

    _alarmService.stopAlarm();

    // ── Bluetooth Anti-Loss Check ──────────────────────────────────────────
    // After biometric dismiss: check if their monitored device is still around
    if (settings.bluetoothTetherEnabled && settings.tetherDeviceId != null) {
      final stillConnected = _bluetoothService.isDeviceConnected(settings.tetherDeviceId!);
      if (!stillConnected) {
        setState(() => _showAntiLossWarning = true);
        await _bluetoothService.triggerAntiLossAlert();
        // Show warning for 4 seconds before proceeding
        await Future.delayed(const Duration(seconds: 4));
        if (!mounted) return;
        setState(() => _showAntiLossWarning = false);
      }
    }

    if (_hasMultipleStops && !_isLastWaypoint) {
      // Advance to next waypoint and go back to tracking
      _navigateToNextStop();
    } else {
      // Final destination — go home
      _navigateHome();
    }
  }

  void _navigateToNextStop() {
    final tripNotifier = ref.read(tripProvider.notifier);
    final hasMore = tripNotifier.advanceToNextWaypoint();

    if (hasMore) {
      final nextWp = ref.read(tripProvider).currentWaypoint;
      if (nextWp != null && mounted) {
        Navigator.pushReplacementNamed(
          context,
          '/tracking',
          arguments: {
            'destLat': nextWp.lat,
            'destLng': nextWp.lng,
            'destName': nextWp.name,
            'initialDistance': 0.0, // Will be recalculated
          },
        );
      }
    } else {
      _navigateHome();
    }
  }

  void _navigateHome() {
    ref.read(tripProvider.notifier).endTrip();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Different gradient for intermediate stops vs final destination
    final gradientColors = _isLastWaypoint
        ? [const Color(0xFFE53935), const Color(0xFFB71C1C), const Color(0xFF16213E)]
        : [const Color(0xFFFF8F00), const Color(0xFFFF6F00), const Color(0xFF16213E)];

    final headerText = _isLastWaypoint ? 'FINAL DESTINATION' : 'ARRIVING AT STOP';

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: gradientColors,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 2),

              // ── Anti-Loss Warning Banner ──────────
              if (_showAntiLossWarning)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: AppColors.danger.withValues(alpha: 0.6),
                        width: 2,
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.bluetooth_disabled_rounded,
                            color: Colors.white, size: 28),
                        SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "DON'T FORGET YOUR DEVICE!",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Your Bluetooth device was disconnected.',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              if (_showAntiLossWarning) const SizedBox(height: AppSpacing.lg),

              // ── Pulsing Alarm Icon ────────────────
              LiquidAnimatedBuilder(
                animation: _pulseController,
                builder: (context, _) {
                  return Transform.scale(
                    scale: _pulseAnim.value,
                    child: LiquidAnimatedBuilder(
                      animation: _glowController,
                      builder: (context, _) {
                        return Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.15),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(
                                  alpha: 0.1 + _glowController.value * 0.2,
                                ),
                                blurRadius: 60,
                                spreadRadius: 20,
                              ),
                            ],
                          ),
                          child: Icon(
                            _isLastWaypoint
                                ? Icons.alarm_on_rounded
                                : Icons.transfer_within_a_station_rounded,
                            color: Colors.white,
                            size: 72,
                          ),
                        );
                      },
                    ),
                  );
                },
              ),

              const SizedBox(height: AppSpacing.xxl),

              // ── Destination Info ──────────────────
              LiquidAnimatedBuilder(
                animation: _shakeController,
                builder: (context, _) {
                  return Transform.translate(
                    offset: Offset(_shakeAnim.value, 0),
                    child: Column(
                      children: [
                        Text(
                          headerText,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _destName.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const Spacer(flex: 3),

              // ── Stop Button ───────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: GestureDetector(
                  onTap: _stopAlarm,
                  child: LiquidAnimatedBuilder(
                    animation: _glowController,
                    builder: (context, _) {
                      return Container(
                        width: double.infinity,
                        height: 64,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.white.withValues(
                                alpha: 0.3 + _glowController.value * 0.3,
                              ),
                              blurRadius: 30,
                              spreadRadius: 5,
                            ),
                          ],
                        ),
                        child: Center(
                          child: _isAuthenticating
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Color(0xFFD50000),
                                  ),
                                )
                              : Text(
                                  _isLastWaypoint ? 'STOP ALARM' : 'STOP & CHANGE BUS',
                                  style: const TextStyle(
                                    color: Color(0xFFD50000),
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2,
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              // ── Next Stop Hint (multi-stop only) ──
              if (_hasMultipleStops && !_isLastWaypoint) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.directions_bus_rounded,
                          color: Colors.white70, size: 16),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'Dismiss to track next stop',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: AppSpacing.lg),

              // Hint text
              Text(
                _isLastWaypoint
                    ? 'Tap to stop the alarm'
                    : 'Tap to change your bus',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 13,
                ),
              ),

              const Spacer(flex: 1),
            ],
          ),
        ),
      ),
    );
  }
}
