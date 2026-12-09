import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Handles all runtime permission requests for the app.
class AppPermissions {
  /// Request location permissions (foreground + background).
  /// Returns true if all required permissions are granted.
  static Future<bool> requestLocationPermissions() async {
    if (kIsWeb) return true;
    // Step 1: Request foreground location
    PermissionStatus locationStatus = await Permission.locationWhenInUse.request();

    if (!locationStatus.isGranted) {
      return false;
    }

    // Step 2: Request background location (needed for tracking while minimized)
    PermissionStatus bgStatus = await Permission.locationAlways.request();

    // Background location is optional — app still works in foreground without it
    if (!bgStatus.isGranted) {
      debugPrint('⚠️ Background location denied — tracking only works in foreground');
    }

    return true;
  }

  /// Request notification permission (Android 13+).
  static Future<bool> requestNotificationPermission() async {
    if (kIsWeb) return true;
    PermissionStatus status = await Permission.notification.request();
    return status.isGranted;
  }

  /// Check if location services are enabled on the device.
  static Future<bool> isLocationServiceEnabled() async {
    if (kIsWeb) return true;
    return await Permission.location.serviceStatus.isEnabled;
  }

  /// Check if all required permissions are granted.
  static Future<Map<String, bool>> checkAllPermissions() async {
    if (kIsWeb) {
      return {
        'locationWhenInUse': true,
        'locationAlways': true,
        'notification': true,
      };
    }
    return {
      'locationWhenInUse': await Permission.locationWhenInUse.isGranted,
      'locationAlways': await Permission.locationAlways.isGranted,
      'notification': await Permission.notification.isGranted,
    };
  }

  /// Show a dialog explaining why a permission is needed.
  static Future<void> showPermissionDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Text(message, style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              openAppSettings();
            },
            child: const Text('Open Settings', style: TextStyle(color: Color(0xFF6C63FF))),
          ),
        ],
      ),
    );
  }
}
