import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/constants.dart';
import '../widgets/glass_card.dart';
import '../widgets/liquid_animated_builder.dart';
import '../services/alarm_service.dart';
import '../services/bluetooth_service.dart';
import '../services/distance_service.dart';
import '../services/tone_generator.dart';
import '../providers/settings_provider.dart';

/// Settings screen — adjust alert distance and select alarm tone.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with SingleTickerProviderStateMixin {
  String? _playingToneId;

  final AlarmService _alarmService = AlarmService();
  final BluetoothService _bluetoothService = BluetoothService();
  List<TetheredDevice> _discoveredDevices = [];
  bool _isScanning = false;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim =
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOutCubic);
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _alarmService.stopPreview();
    _alarmService.dispose();
    _bluetoothService.dispose();
    super.dispose();
  }

  void _onToneSelected(String toneId) {
    ref.read(settingsProvider.notifier).setSelectedTone(toneId);
  }

  void _onTonePreview(String toneId) async {
    if (_playingToneId == toneId) {
      // Stop preview
      await _alarmService.stopPreview();
      setState(() => _playingToneId = null);
    } else {
      setState(() => _playingToneId = toneId);
      await _alarmService.previewTone(toneId);
      // Auto-stop after 3 seconds
      await Future.delayed(const Duration(seconds: 3));
      if (mounted && _playingToneId == toneId) {
        setState(() => _playingToneId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final effectiveDistance = settings.alertDistance + settings.safetyBuffer;

    return Scaffold(
      body: LiquidAnimatedBuilder(
        animation: _fadeController,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(gradient: AppColors.backgroundGradient(context)),
            child: child,
          );
        },
        child: SafeArea(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Column(
              children: [
                // ── Header ──────────────────────────────
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.glassFill,
                                borderRadius: BorderRadius.circular(14),
                                border:
                                    Border.all(color: AppColors.glassBorder),
                              ),
                              child: const Icon(Icons.arrow_back_rounded,
                                  color: AppColors.textPrimary, size: 22),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      const Text(
                        'Settings',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Content ─────────────────────────────
                Expanded(
                  child: ListView(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    children: [
                      // ── Distance Section ────────────────
                      _sectionHeader('ALERT DISTANCE', Icons.near_me_rounded),
                      const SizedBox(height: AppSpacing.sm),

                      GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Alert Distance',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  DistanceService.formatDistance(settings.alertDistance),
                                  style: const TextStyle(
                                    color: AppColors.accentSecondary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            SliderTheme(
                              data: SliderThemeData(
                                activeTrackColor: AppColors.accentPrimary,
                                inactiveTrackColor:
                                    AppColors.accentPrimary.withValues(alpha: 0.2),
                                thumbColor: AppColors.accentSecondary,
                                overlayColor:
                                    AppColors.accentSecondary.withValues(alpha: 0.15),
                                trackHeight: 4,
                              ),
                              child: Slider(
                                value: settings.alertDistance,
                                min: 300,
                                max: 5000,
                                divisions: 47,
                                onChanged: (v) {
                                  ref.read(settingsProvider.notifier).setAlertDistance(v);
                                },
                              ),
                            ),
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text('300m',
                                    style: TextStyle(
                                        color: AppColors.textTertiary,
                                        fontSize: 11)),
                                Text('5 km',
                                    style: TextStyle(
                                        color: AppColors.textTertiary,
                                        fontSize: 11)),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),

                            // Safety buffer
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Safety Buffer',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  DistanceService.formatDistance(settings.safetyBuffer),
                                  style: const TextStyle(
                                    color: AppColors.accentSecondary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            SliderTheme(
                              data: SliderThemeData(
                                activeTrackColor: AppColors.warning,
                                inactiveTrackColor:
                                    AppColors.warning.withValues(alpha: 0.2),
                                thumbColor: AppColors.warning,
                                overlayColor:
                                    AppColors.warning.withValues(alpha: 0.15),
                                trackHeight: 3,
                              ),
                              child: Slider(
                                value: settings.safetyBuffer,
                                min: 0,
                                max: 1000,
                                divisions: 20,
                                onChanged: (v) {
                                  ref.read(settingsProvider.notifier).setSafetyBuffer(v);
                                },
                              ),
                            ),
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Text('0m',
                                    style: TextStyle(
                                        color: AppColors.textTertiary,
                                        fontSize: 11)),
                                Text('1 km',
                                    style: TextStyle(
                                        color: AppColors.textTertiary,
                                        fontSize: 11)),
                              ],
                            ),

                            const SizedBox(height: AppSpacing.md),

                            // Effective distance summary
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              decoration: BoxDecoration(
                                color:
                                    AppColors.accentPrimary.withValues(alpha: 0.1),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                                border: Border.all(
                                  color: AppColors.accentPrimary
                                      .withValues(alpha: 0.2),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.info_outline_rounded,
                                    color: AppColors.accentPrimary,
                                    size: 18,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      'Alarm will trigger at ${DistanceService.formatDistance(effectiveDistance)} from destination',
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.xl),

                      // ── Enforcement Section ─────────────
                      _sectionHeader('WAKE ENFORCEMENT', Icons.fingerprint_rounded),
                      const SizedBox(height: AppSpacing.sm),

                      GlassCard(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Biometric Unlock',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Require FaceID/TouchID to dismiss the alarm, preventing accidental sleep-throughs.',
                                    style: TextStyle(
                                      color: Colors.white60,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: settings.requireBiometrics,
                              activeColor: AppColors.accentSecondary,
                              inactiveThumbColor: AppColors.textTertiary,
                              inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                              onChanged: (bool value) {
                                ref.read(settingsProvider.notifier).setRequireBiometrics(value);
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.xl),

                      // ── Bluetooth Tether Section ─────────
                      _sectionHeader('ANTI-LOSS REMINDER', Icons.bluetooth_rounded),
                      const SizedBox(height: AppSpacing.sm),

                      GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Bluetooth Tether',
                                        style: TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Alert if a paired device disconnects at your stop.',
                                        style: TextStyle(
                                          color: Colors.white60,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: settings.bluetoothTetherEnabled,
                                  activeColor: AppColors.accentSecondary,
                                  inactiveThumbColor: AppColors.textTertiary,
                                  inactiveTrackColor: Colors.white.withValues(alpha: 0.1),
                                  onChanged: (bool value) {
                                    ref.read(settingsProvider.notifier).setBluetoothTether(
                                      enabled: value,
                                    );
                                    if (value && _discoveredDevices.isEmpty) {
                                      _scanForDevices();
                                    }
                                  },
                                ),
                              ],
                            ),

                            if (settings.bluetoothTetherEnabled) ...[
                              const SizedBox(height: AppSpacing.md),

                              // Current tethered device
                              if (settings.tetherDeviceName != null)
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  decoration: BoxDecoration(
                                    color: AppColors.success.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(AppRadius.sm),
                                    border: Border.all(
                                      color: AppColors.success.withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.bluetooth_connected_rounded,
                                          color: AppColors.success, size: 18),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          'Monitoring: ${settings.tetherDeviceName}',
                                          style: const TextStyle(
                                            color: AppColors.success,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              const SizedBox(height: AppSpacing.sm),

                              // Scan button
                              GestureDetector(
                                onTap: _isScanning ? null : _scanForDevices,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                                  decoration: BoxDecoration(
                                    color: AppColors.accentPrimary.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(AppRadius.sm),
                                    border: Border.all(
                                      color: AppColors.accentPrimary.withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Center(
                                    child: _isScanning
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.accentPrimary,
                                            ),
                                          )
                                        : const Text(
                                            'Scan for Devices',
                                            style: TextStyle(
                                              color: AppColors.accentPrimary,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                  ),
                                ),
                              ),

                              // Discovered devices list
                              if (_discoveredDevices.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.sm),
                                ...List.generate(_discoveredDevices.length, (i) {
                                  final d = _discoveredDevices[i];
                                  final isSelected = settings.tetherDeviceId == d.id;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: GestureDetector(
                                      onTap: () {
                                        ref.read(settingsProvider.notifier).setBluetoothTether(
                                          enabled: true,
                                          deviceId: d.id,
                                          deviceName: d.name,
                                        );
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.sm, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppColors.accentSecondary.withValues(alpha: 0.1)
                                              : Colors.white.withValues(alpha: 0.03),
                                          borderRadius: BorderRadius.circular(AppRadius.sm),
                                          border: Border.all(
                                            color: isSelected
                                                ? AppColors.accentSecondary.withValues(alpha: 0.4)
                                                : AppColors.glassBorder,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.bluetooth_rounded,
                                              color: isSelected
                                                  ? AppColors.accentSecondary
                                                  : AppColors.textTertiary,
                                              size: 18,
                                            ),
                                            const SizedBox(width: AppSpacing.sm),
                                            Expanded(
                                              child: Text(
                                                d.name,
                                                style: TextStyle(
                                                  color: isSelected
                                                      ? AppColors.accentSecondary
                                                      : AppColors.textPrimary,
                                                  fontSize: 13,
                                                  fontWeight: isSelected
                                                      ? FontWeight.w600
                                                      : FontWeight.w400,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '${d.rssi} dBm',
                                              style: TextStyle(
                                                color: AppColors.textTertiary,
                                                fontSize: 11,
                                              ),
                                            ),
                                            if (isSelected)
                                              const Padding(
                                                padding: EdgeInsets.only(left: 6),
                                                child: Icon(Icons.check_circle_rounded,
                                                    color: AppColors.accentSecondary, size: 18),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.xl),

                      // ── Alarm Tones Section ─────────────
                      _sectionHeader(
                          'ALARM SOUND', Icons.music_note_rounded),
                      const SizedBox(height: AppSpacing.sm),

                      ...ToneGenerator.presets.map((tone) => Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: _toneCard(tone, settings.selectedToneId),
                          )),

                      const SizedBox(height: AppSpacing.xxl),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppColors.accentPrimary, size: 16),
        const SizedBox(width: AppSpacing.sm),
        Text(
          title,
          style: TextStyle(
            color: AppColors.textTertiary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _toneCard(AlarmTone tone, String selectedToneId) {
    final bool isSelected = selectedToneId == tone.id;
    final bool isPlaying = _playingToneId == tone.id;

    return GestureDetector(
      onTap: () => _onToneSelected(tone.id),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.accentPrimary.withValues(alpha: 0.15)
                  : AppColors.glassFill,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: isSelected
                    ? AppColors.accentPrimary.withValues(alpha: 0.5)
                    : AppColors.glassBorder,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                // Emoji icon
                Text(tone.icon, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: AppSpacing.md),

                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tone.name,
                        style: TextStyle(
                          color: isSelected
                              ? AppColors.accentSecondary
                              : AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                      Text(
                        tone.description,
                        style: TextStyle(
                          color: AppColors.textTertiary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                // Preview button
                GestureDetector(
                  onTap: () => _onTonePreview(tone.id),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isPlaying
                          ? AppColors.accentSecondary.withValues(alpha: 0.2)
                          : Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isPlaying
                          ? Icons.stop_rounded
                          : Icons.play_arrow_rounded,
                      color: isPlaying
                          ? AppColors.accentSecondary
                          : AppColors.textSecondary,
                      size: 22,
                    ),
                  ),
                ),

                const SizedBox(width: AppSpacing.sm),

                // Selected indicator
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? AppColors.accentPrimary
                        : Colors.transparent,
                    border: Border.all(
                      color: isSelected
                          ? AppColors.accentPrimary
                          : AppColors.textTertiary,
                      width: 2,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check_rounded,
                          color: Colors.white, size: 14)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }




  Future<void> _scanForDevices() async {
    setState(() => _isScanning = true);
    try {
      final devices = await _bluetoothService.scanForDevices();
      if (mounted) {
        setState(() {
          _discoveredDevices = devices;
          _isScanning = false;
        });
      }
    } catch (e) {
      debugPrint('BLE scan error: $e');
      if (mounted) setState(() => _isScanning = false);
    }
  }
}
