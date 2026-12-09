import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../modal_sheet_container.dart';
import '../inset_group_card.dart';
import '../../providers/settings_provider.dart';
import '../../services/distance_service.dart';
import '../../services/bluetooth_service.dart';
import '../../utils/constants.dart';

/// Settings hub modal — main configuration screen.
class SettingsModal extends ConsumerStatefulWidget {
  const SettingsModal({super.key});

  static Future<void> show(BuildContext context) {
    return ModalSheetContainer.show(
      context,
      title: 'Settings',
      child: const SettingsModal(),
    );
  }

  @override
  ConsumerState<SettingsModal> createState() => _SettingsModalState();
}

class _SettingsModalState extends ConsumerState<SettingsModal> {
  final BluetoothService _bluetoothService = BluetoothService();
  List<TetheredDevice> _discoveredDevices = [];
  bool _isScanning = false;

  @override
  void dispose() {
    _bluetoothService.dispose();
    super.dispose();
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
      if (mounted) setState(() => _isScanning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final effectiveDistance = settings.alertDistance + settings.safetyBuffer;

    return Column(
      children: [
        // ── Alert Distance ──────────────────────────
        _buildDistanceSection(settings, effectiveDistance),
        const SizedBox(height: 24),
        // ── Bluetooth ───────────────────────────────
        _buildBluetoothSection(settings),
        const SizedBox(height: 24),
        // ── Nav to sub-modals ───────────────────────
        _buildNavigationSection(),
      ],
    );
  }

  Widget _buildDistanceSection(SettingsState settings, double effectiveDistance) {
    return InsetGroupCard(
      label: 'Alert Distance',
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Alert Distance',
                      style: TextStyle(color: Colors.white.withAlpha(180), fontSize: 14)),
                  Text(DistanceService.formatDistance(settings.alertDistance),
                      style: const TextStyle(
                          color: AppColors.accentSecondary, fontSize: 17, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 8),
              SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: AppColors.accentPrimary,
                  inactiveTrackColor: AppColors.accentPrimary.withAlpha(50),
                  thumbColor: AppColors.accentSecondary,
                  trackHeight: 4,
                ),
                child: Slider(
                  value: settings.alertDistance, min: 300, max: 5000, divisions: 47,
                  onChanged: (v) => ref.read(settingsProvider.notifier).setAlertDistance(v),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('300m', style: TextStyle(color: Colors.white.withAlpha(80), fontSize: 11)),
                  Text('5 km', style: TextStyle(color: Colors.white.withAlpha(80), fontSize: 11)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Safety Buffer',
                      style: TextStyle(color: Colors.white.withAlpha(180), fontSize: 14)),
                  Text(DistanceService.formatDistance(settings.safetyBuffer),
                      style: const TextStyle(
                          color: AppColors.warning, fontSize: 15, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 4),
              SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: AppColors.warning,
                  inactiveTrackColor: AppColors.warning.withAlpha(50),
                  thumbColor: AppColors.warning,
                  trackHeight: 3,
                ),
                child: Slider(
                  value: settings.safetyBuffer, min: 0, max: 1000, divisions: 20,
                  onChanged: (v) => ref.read(settingsProvider.notifier).setSafetyBuffer(v),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.accentPrimary.withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.accentPrimary.withAlpha(50)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.accentPrimary, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Alarm triggers at ${DistanceService.formatDistance(effectiveDistance)} from destination',
                        style: TextStyle(color: Colors.white.withAlpha(180), fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBluetoothSection(SettingsState settings) {
    return InsetGroupCard(
      label: 'Anti-Loss Reminder',
      children: [
        InsetGroupRow(
          title: 'Bluetooth Tether',
          subtitle: 'Alert if paired device disconnects',
          leadingIcon: Icons.bluetooth_rounded,
          leadingIconColor: AppColors.accentSecondary,
          trailing: Switch(
            value: settings.bluetoothTetherEnabled,
            activeThumbColor: AppColors.accentSecondary,
            inactiveThumbColor: Colors.white38,
            inactiveTrackColor: Colors.white.withAlpha(25),
            onChanged: (value) {
              ref.read(settingsProvider.notifier).setBluetoothTether(enabled: value);
              if (value && _discoveredDevices.isEmpty) _scanForDevices();
            },
          ),
        ),
        if (settings.bluetoothTetherEnabled && settings.tetherDeviceName != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.success.withAlpha(20),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.success.withAlpha(60)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bluetooth_connected_rounded, color: AppColors.success, size: 16),
                  const SizedBox(width: 8),
                  Text('Monitoring: ${settings.tetherDeviceName}',
                      style: const TextStyle(color: AppColors.success, fontSize: 13, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ),
        if (settings.bluetoothTetherEnabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: GestureDetector(
              onTap: _isScanning ? null : _scanForDevices,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.accentPrimary.withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.accentPrimary.withAlpha(60)),
                ),
                child: Center(
                  child: _isScanning
                      ? const SizedBox(
                          width: 16, height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.accentPrimary))
                      : const Text('Scan for Devices',
                          style: TextStyle(
                              color: AppColors.accentPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
        ..._discoveredDevices.map((d) {
          final isSelected = settings.tetherDeviceId == d.id;
          return InsetGroupRow(
            title: d.name,
            subtitle: '${d.rssi} dBm',
            leadingIcon: Icons.bluetooth_rounded,
            leadingIconColor: isSelected ? AppColors.accentSecondary : Colors.white38,
            trailing: isSelected
                ? const Icon(Icons.check_circle_rounded, color: AppColors.accentSecondary, size: 20)
                : null,
            onTap: () => ref.read(settingsProvider.notifier).setBluetoothTether(
              enabled: true, deviceId: d.id, deviceName: d.name,
            ),
          );
        }),
      ],
    );
  }

  Widget _buildNavigationSection() {
    return InsetGroupCard(
      label: 'Preferences',
      children: [
        InsetGroupRow(
          title: 'Alert Proximity',
          leadingIcon: Icons.near_me_rounded,
          leadingIconColor: AppColors.accentPrimary,
          trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 22),
          onTap: () {
            // Will be wired through ProfileQuickInfo
            Navigator.pop(context);
          },
        ),
        InsetGroupRow(
          title: 'Alarm Tone',
          leadingIcon: Icons.music_note_rounded,
          leadingIconColor: AppColors.warning,
          trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 22),
          onTap: () {
            Navigator.pop(context);
          },
        ),
        InsetGroupRow(
          title: 'Biometrics',
          leadingIcon: Icons.fingerprint_rounded,
          leadingIconColor: AppColors.success,
          trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38, size: 22),
          onTap: () {
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
