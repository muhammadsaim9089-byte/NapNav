import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/tone_generator.dart';
import '../utils/constants.dart';

/// Settings state — all user preferences.
class SettingsState {
  final double alertDistance;
  final double safetyBuffer;
  final String selectedToneId;
  final bool requireBiometrics;
  final bool bluetoothTetherEnabled;
  final String? tetherDeviceId;
  final String? tetherDeviceName;
  final bool onboardingComplete;

  // ── Alarm Type Settings ───────────────────────
  /// 'soft' = speed-aware single-ring reminder
  /// 'hard' = continuous alarm until dismissed
  final String alarmType;

  /// Soft alarm speed-distance multiplier: 'conservative', 'normal', 'aggressive'
  final String softAlarmSensitivity;

  /// Hard alarm minimum ring duration in minutes (5, 10, or 15)
  final int hardAlarmDuration;

  /// Hard alarm fixed proximity trigger range in meters
  final double hardAlarmProximity;

  /// TomTom Traffic API key
  final String tomtomApiKey;

  const SettingsState({
    this.alertDistance = AppDefaults.alertDistanceMeters,
    this.safetyBuffer = AppDefaults.safetyBufferMeters,
    this.selectedToneId = 'classic_alarm',
    this.requireBiometrics = true,
    this.bluetoothTetherEnabled = false,
    this.tetherDeviceId,
    this.tetherDeviceName,
    this.onboardingComplete = false,
    this.alarmType = 'soft',
    this.softAlarmSensitivity = 'normal',
    this.hardAlarmDuration = 5,
    this.hardAlarmProximity = 1000.0,
    this.tomtomApiKey = '',
  });

  double get effectiveTriggerDistance => alertDistance + safetyBuffer;

  SettingsState copyWith({
    double? alertDistance,
    double? safetyBuffer,
    String? selectedToneId,
    bool? requireBiometrics,
    bool? bluetoothTetherEnabled,
    String? tetherDeviceId,
    String? tetherDeviceName,
    bool? onboardingComplete,
    String? alarmType,
    String? softAlarmSensitivity,
    int? hardAlarmDuration,
    double? hardAlarmProximity,
    String? tomtomApiKey,
  }) {
    return SettingsState(
      alertDistance: alertDistance ?? this.alertDistance,
      safetyBuffer: safetyBuffer ?? this.safetyBuffer,
      selectedToneId: selectedToneId ?? this.selectedToneId,
      requireBiometrics: requireBiometrics ?? this.requireBiometrics,
      bluetoothTetherEnabled: bluetoothTetherEnabled ?? this.bluetoothTetherEnabled,
      tetherDeviceId: tetherDeviceId ?? this.tetherDeviceId,
      tetherDeviceName: tetherDeviceName ?? this.tetherDeviceName,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      alarmType: alarmType ?? this.alarmType,
      softAlarmSensitivity: softAlarmSensitivity ?? this.softAlarmSensitivity,
      hardAlarmDuration: hardAlarmDuration ?? this.hardAlarmDuration,
      hardAlarmProximity: hardAlarmProximity ?? this.hardAlarmProximity,
      tomtomApiKey: tomtomApiKey ?? this.tomtomApiKey,
    );
  }
}

/// Manages user settings — loads from and saves to SharedPreferences.
class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier() : super(const SettingsState()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = SettingsState(
      alertDistance: prefs.getDouble('alert_distance') ?? AppDefaults.alertDistanceMeters,
      safetyBuffer: prefs.getDouble('safety_buffer') ?? AppDefaults.safetyBufferMeters,
      selectedToneId: prefs.getString('selected_tone') ?? ToneGenerator.defaultToneId,
      requireBiometrics: prefs.getBool('require_biometrics') ?? true,
      bluetoothTetherEnabled: prefs.getBool('bluetooth_tether_enabled') ?? false,
      tetherDeviceId: prefs.getString('tether_device_id'),
      tetherDeviceName: prefs.getString('tether_device_name'),
      onboardingComplete: prefs.getBool('onboarding_complete') ?? false,
      alarmType: prefs.getString('alarm_type') ?? 'soft',
      softAlarmSensitivity: prefs.getString('soft_alarm_sensitivity') ?? 'normal',
      hardAlarmDuration: prefs.getInt('hard_alarm_duration') ?? 5,
      hardAlarmProximity: prefs.getDouble('hard_alarm_proximity') ?? 1000.0,
      tomtomApiKey: prefs.getString('tomtom_api_key') ?? '',
    );
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('alert_distance', state.alertDistance);
    await prefs.setDouble('safety_buffer', state.safetyBuffer);
    await prefs.setString('selected_tone', state.selectedToneId);
    await prefs.setBool('require_biometrics', state.requireBiometrics);
    await prefs.setBool('bluetooth_tether_enabled', state.bluetoothTetherEnabled);
    if (state.tetherDeviceId != null) {
      await prefs.setString('tether_device_id', state.tetherDeviceId!);
    }
    if (state.tetherDeviceName != null) {
      await prefs.setString('tether_device_name', state.tetherDeviceName!);
    }
    await prefs.setBool('onboarding_complete', state.onboardingComplete);
    await prefs.setString('alarm_type', state.alarmType);
    await prefs.setString('soft_alarm_sensitivity', state.softAlarmSensitivity);
    await prefs.setInt('hard_alarm_duration', state.hardAlarmDuration);
    await prefs.setDouble('hard_alarm_proximity', state.hardAlarmProximity);
    await prefs.setString('tomtom_api_key', state.tomtomApiKey);
  }

  void setAlertDistance(double value) {
    state = state.copyWith(alertDistance: value);
    _save();
  }

  void setSafetyBuffer(double value) {
    state = state.copyWith(safetyBuffer: value);
    _save();
  }

  void setSelectedTone(String toneId) {
    state = state.copyWith(selectedToneId: toneId);
    _save();
  }

  void setRequireBiometrics(bool value) {
    state = state.copyWith(requireBiometrics: value);
    _save();
  }

  void setBluetoothTether({required bool enabled, String? deviceId, String? deviceName}) {
    state = state.copyWith(
      bluetoothTetherEnabled: enabled,
      tetherDeviceId: deviceId ?? state.tetherDeviceId,
      tetherDeviceName: deviceName ?? state.tetherDeviceName,
    );
    _save();
  }

  void setOnboardingComplete(bool value) {
    state = state.copyWith(onboardingComplete: value);
    _save();
  }

  void setAlarmType(String value) {
    state = state.copyWith(alarmType: value);
    _save();
  }

  void setSoftAlarmSensitivity(String value) {
    state = state.copyWith(softAlarmSensitivity: value);
    _save();
  }

  void setHardAlarmDuration(int value) {
    state = state.copyWith(hardAlarmDuration: value);
    _save();
  }

  void setHardAlarmProximity(double value) {
    state = state.copyWith(hardAlarmProximity: value);
    _save();
  }

  void setTomtomApiKey(String value) {
    state = state.copyWith(tomtomApiKey: value);
    _save();
  }

  /// Force reload from SharedPreferences.
  Future<void> reload() => _load();
}

/// Global provider for settings.
final settingsProvider =
    StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier();
});
