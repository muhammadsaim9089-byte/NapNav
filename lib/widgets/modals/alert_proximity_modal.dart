import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../modal_sheet_container.dart';
import '../inset_group_card.dart';
import '../../providers/settings_provider.dart';
import '../../services/distance_service.dart';
import '../../utils/constants.dart';

/// Alert Proximity modal — Soft/Hard alarm configuration.
class AlertProximityModal extends ConsumerWidget {
  const AlertProximityModal({super.key});

  static Future<void> show(BuildContext context) {
    return ModalSheetContainer.show(
      context,
      title: 'Customize Alert Proximity',
      child: const AlertProximityModal(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final isSoft = settings.alarmType == 'soft';

    return Column(
      children: [
        // ── Segmented Control ──────────────────────
        _AlarmTypeToggle(
          isSoft: isSoft,
          onChanged: (type) =>
              ref.read(settingsProvider.notifier).setAlarmType(type),
        ),
        const SizedBox(height: 24),

        // ── Contextual Settings ────────────────────
        if (isSoft) _buildSoftAlarmSettings(ref, settings),
        if (!isSoft) _buildHardAlarmSettings(ref, settings),
      ],
    );
  }

  Widget _buildSoftAlarmSettings(WidgetRef ref, SettingsState settings) {
    return Column(
      children: [
        // Info card
        InsetGroupCard(
          label: 'How It Works',
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Soft Alarm rings once as a gentle reminder. The trigger distance '
                'is automatically calculated based on your travel speed — farther '
                'for fast vehicles like trains, closer for slower transport like buses.',
                style: TextStyle(
                  color: Colors.white.withAlpha(160),
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Sensitivity selector
        InsetGroupCard(
          label: 'Sensitivity',
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  _SensitivityPill(
                    label: 'Conservative',
                    isActive: settings.softAlarmSensitivity == 'conservative',
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .setSoftAlarmSensitivity('conservative'),
                  ),
                  const SizedBox(width: 8),
                  _SensitivityPill(
                    label: 'Normal',
                    isActive: settings.softAlarmSensitivity == 'normal',
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .setSoftAlarmSensitivity('normal'),
                  ),
                  const SizedBox(width: 8),
                  _SensitivityPill(
                    label: 'Aggressive',
                    isActive: settings.softAlarmSensitivity == 'aggressive',
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .setSoftAlarmSensitivity('aggressive'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Speed examples
        InsetGroupCard(
          label: 'Example Trigger Distances',
          children: [
            InsetGroupRow(
              title: 'City Bus (~40 km/h)',
              leadingIcon: Icons.directions_bus_rounded,
              leadingIconColor: AppColors.warning,
              trailing: Text(
                _exampleDistance(40, settings.softAlarmSensitivity),
                style: const TextStyle(
                    color: AppColors.accentSecondary, fontSize: 14),
              ),
            ),
            InsetGroupRow(
              title: 'Metro (~80 km/h)',
              leadingIcon: Icons.train_rounded,
              leadingIconColor: AppColors.accentPrimary,
              trailing: Text(
                _exampleDistance(80, settings.softAlarmSensitivity),
                style: const TextStyle(
                    color: AppColors.accentSecondary, fontSize: 14),
              ),
            ),
            InsetGroupRow(
              title: 'Bullet Train (~300 km/h)',
              leadingIcon: Icons.speed_rounded,
              leadingIconColor: AppColors.danger,
              trailing: Text(
                _exampleDistance(300, settings.softAlarmSensitivity),
                style: const TextStyle(
                    color: AppColors.accentSecondary, fontSize: 14),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHardAlarmSettings(WidgetRef ref, SettingsState settings) {
    return Column(
      children: [
        // Duration pills
        InsetGroupCard(
          label: 'Alarm Duration',
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  _DurationPill(
                    label: '5m',
                    isActive: settings.hardAlarmDuration == 5,
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .setHardAlarmDuration(5),
                  ),
                  const SizedBox(width: 10),
                  _DurationPill(
                    label: '10m',
                    isActive: settings.hardAlarmDuration == 10,
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .setHardAlarmDuration(10),
                  ),
                  const SizedBox(width: 10),
                  _DurationPill(
                    label: '15m',
                    isActive: settings.hardAlarmDuration == 15,
                    onTap: () => ref
                        .read(settingsProvider.notifier)
                        .setHardAlarmDuration(15),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Proximity Range slider
        InsetGroupCard(
          label: 'Proximity Range',
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Trigger Distance',
                          style: TextStyle(
                              color: Colors.white.withAlpha(180),
                              fontSize: 14)),
                      Text(
                        DistanceService.formatDistance(
                            settings.hardAlarmProximity),
                        style: const TextStyle(
                          color: AppColors.accentSecondary,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SliderTheme(
                    data: SliderThemeData(
                      activeTrackColor: AppColors.accentPrimary,
                      inactiveTrackColor:
                          AppColors.accentPrimary.withAlpha(50),
                      thumbColor: AppColors.accentSecondary,
                      trackHeight: 4,
                    ),
                    child: Slider(
                      value: settings.hardAlarmProximity,
                      min: 300,
                      max: 5000,
                      divisions: 47,
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setHardAlarmProximity(v),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('300m',
                          style: TextStyle(
                              color: Colors.white.withAlpha(80),
                              fontSize: 11)),
                      Text('5 km',
                          style: TextStyle(
                              color: Colors.white.withAlpha(80),
                              fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Info
        InsetGroupCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.alarm_rounded,
                      color: AppColors.danger, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Hard Alarm rings continuously for at least '
                      '${settings.hardAlarmDuration} minutes before your '
                      'stop and will not stop until manually dismissed.',
                      style: TextStyle(
                        color: Colors.white.withAlpha(160),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Calculate example trigger distance based on speed and sensitivity.
  String _exampleDistance(double speedKmh, String sensitivity) {
    // Base: 1 minute of travel time at the given speed
    final double multiplier = switch (sensitivity) {
      'conservative' => 2.5,
      'aggressive' => 0.8,
      _ => 1.5, // normal
    };
    final double distanceM = (speedKmh * 1000 / 60) * multiplier;
    return DistanceService.formatDistance(distanceM);
  }
}

// ── Private Sub-Widgets ──────────────────────────────────────────────────────

class _AlarmTypeToggle extends StatelessWidget {
  final bool isSoft;
  final ValueChanged<String> onChanged;

  const _AlarmTypeToggle({required this.isSoft, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2E),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              label: 'Soft Alarm',
              isActive: isSoft,
              onTap: () => onChanged('soft'),
            ),
          ),
          Expanded(
            child: _SegmentButton(
              label: 'Hard Alarm',
              isActive: !isSoft,
              onTap: () => onChanged('hard'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? AppColors.accentPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isActive ? Colors.white : Colors.white60,
              fontSize: 14,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _SensitivityPill extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _SensitivityPill({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.accentPrimary
                : Colors.white.withAlpha(10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive
                  ? AppColors.accentPrimary
                  : Colors.white.withAlpha(30),
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white60,
                fontSize: 13,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DurationPill extends StatelessWidget {
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _DurationPill({
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.accentPrimary
                : Colors.white.withAlpha(10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isActive
                  ? AppColors.accentPrimary
                  : Colors.white.withAlpha(30),
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white60,
                fontSize: 15,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
