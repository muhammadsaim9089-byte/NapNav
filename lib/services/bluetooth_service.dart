import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:vibration/vibration.dart';

/// Result object for a discovered BLE device.
class TetheredDevice {
  final String id;
  final String name;
  final int rssi;

  const TetheredDevice({
    required this.id,
    required this.name,
    required this.rssi,
  });
}

/// Service that monitors a user-selected Bluetooth device.
/// When the device disconnects at alarm time → high-intensity vibration alert:
/// "Don't forget your bag / laptop!"
class BluetoothService {
  StreamSubscription<BluetoothConnectionState>? _connectionSub;
  StreamSubscription<List<ScanResult>>? _scanSub;
  bool _isMonitoring = false;
  bool _deviceWasConnected = false;

  // ─── Support Check ───────────────────────────────────────────────────────

  /// Returns true if the device supports Bluetooth.
  Future<bool> get isSupported async {
    if (kIsWeb) return false;
    try {
      return await FlutterBluePlus.isSupported;
    } catch (_) {
      return false;
    }
  }

  // ─── Scan for Nearby Devices ─────────────────────────────────────────────

  /// Scan for visible BLE devices (max 6 seconds).
  /// Returns a list of discovered [TetheredDevice]s, sorted by signal strength.
  Future<List<TetheredDevice>> scanForDevices() async {
    if (!await isSupported) return [];

    final found = <String, TetheredDevice>{};

    try {
      // Also add already-connected system devices (paired devices)
      final connectedDevices = FlutterBluePlus.connectedDevices;
      for (final d in connectedDevices) {
        found[d.remoteId.str] = TetheredDevice(
          id: d.remoteId.str,
          name: d.platformName.isEmpty ? 'Unknown Device' : d.platformName,
          rssi: -50, // connected = strong signal, show as strong
        );
      }

      // Start scan for advertising devices
      _scanSub = FlutterBluePlus.onScanResults.listen((results) {
        for (final r in results) {
          final name = r.device.platformName.isNotEmpty
              ? r.device.platformName
              : (r.advertisementData.advName.isNotEmpty
                  ? r.advertisementData.advName
                  : null);
          if (name != null) {
            found[r.device.remoteId.str] = TetheredDevice(
              id: r.device.remoteId.str,
              name: name,
              rssi: r.rssi,
            );
          }
        }
      });

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));
      await FlutterBluePlus.isScanning.where((s) => s == false).first;
      await _scanSub?.cancel();
      _scanSub = null;
    } catch (e) {
      debugPrint('⚡ BLE scan error: $e');
    }

    // Sort by signal strength (closest first)
    final list = found.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    return list;
  }

  // ─── Monitor a Specific Device ───────────────────────────────────────────

  /// Start monitoring a paired device by its [deviceId].
  /// If the device disconnects while monitoring → triggers anti-loss vibration.
  /// Call this when tracking starts.
  Future<void> startMonitoring(String deviceId) async {
    if (!await isSupported) return;
    _isMonitoring = true;

    try {
      // Find device in connected list
      final connectedDevices = FlutterBluePlus.connectedDevices;
      final device = connectedDevices.firstWhere(
        (d) => d.remoteId.str == deviceId,
        orElse: () => BluetoothDevice(remoteId: DeviceIdentifier(deviceId)),
      );

      _deviceWasConnected = connectedDevices.any((d) => d.remoteId.str == deviceId);

      _connectionSub = device.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected && _deviceWasConnected) {
          debugPrint('⚡ Tether device disconnected — triggering anti-loss alert');
          _triggerAntiLossAlert();
        }
        if (state == BluetoothConnectionState.connected) {
          _deviceWasConnected = true;
        }
      });

      debugPrint('⚡ BLE monitoring started for device: $deviceId');
    } catch (e) {
      debugPrint('⚡ BLE monitoring error: $e');
    }
  }

  /// Check if the monitored device is still connected RIGHT NOW.
  /// Call this after alarm dismissal to emit final warning if needed.
  bool isDeviceConnected(String deviceId) {
    try {
      return FlutterBluePlus.connectedDevices
          .any((d) => d.remoteId.str == deviceId);
    } catch (_) {
      return true; // Default: assume connected to avoid false alerts
    }
  }

  /// Trigger a strong 3-burst vibration: "Don't forget your device!"
  Future<void> _triggerAntiLossAlert() async {
    if (!_isMonitoring) return;
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        // Three strong bursts: 800ms on, 200ms off, repeat 3×
        await Vibration.vibrate(
          pattern: [0, 800, 200, 800, 200, 800],
          intensities: [0, 255, 0, 255, 0, 255],
        );
      }
    } catch (e) {
      debugPrint('⚡ Anti-loss vibration error: $e');
    }
  }

  /// Manually trigger the anti-loss alert (called from tracking screen
  /// on alarm dismiss when device is no longer connected).
  Future<void> triggerAntiLossAlert() => _triggerAntiLossAlert();

  // ─── Stop & Cleanup ──────────────────────────────────────────────────────

  Future<void> stopMonitoring() async {
    _isMonitoring = false;
    _deviceWasConnected = false;
    await _connectionSub?.cancel();
    await _scanSub?.cancel();
    _connectionSub = null;
    _scanSub = null;
    try {
      if (await FlutterBluePlus.isScanning.first) {
        await FlutterBluePlus.stopScan();
      }
    } catch (_) {}
    debugPrint('⚡ BLE monitoring stopped');
  }

  void dispose() {
    stopMonitoring();
  }
}
