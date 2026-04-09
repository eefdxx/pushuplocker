import 'package:flutter/services.dart';

/// Dart-side bridge to the Android MethodChannel.
///
/// All communication with [AppMonitorService] and [MainActivity] on the
/// Android side goes through this class.
class NativeBridge {
  static const _channel = MethodChannel('com.example.pushuplocker/lock_channel');

  /// Callback invoked when Android detects a locked app in the foreground.
  static void Function(String packageName)? onAppLocked;

  // ── Initialization ──────────────────────────────────────────────────────────

  /// Must be called once in [PushUpLockerApp.initState].
  static void initialize() {
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  static Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onAppLocked') {
      final pkg = call.arguments['packageName'] as String?;
      if (pkg != null) onAppLocked?.call(pkg);
    }
  }

  // ── Usage Permission ─────────────────────────────────────────────────────────

  /// Returns true if PACKAGE_USAGE_STATS permission is granted.
  static Future<bool> hasUsagePermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasUsagePermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android Usage Access settings screen.
  static Future<void> openUsageSettings() async {
    try {
      await _channel.invokeMethod('openUsageSettings');
    } catch (_) {}
  }

  // ── Battery Optimization ─────────────────────────────────────────────────────

  /// Returns true if the app is STILL battery-optimized (not whitelisted).
  /// When true, Android may kill our background service.
  static Future<bool> isBatteryOptimized() async {
    try {
      return await _channel.invokeMethod<bool>('isBatteryOptimized') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system dialog to request battery optimization exemption.
  static Future<void> requestBatteryExemption() async {
    try {
      await _channel.invokeMethod('requestBatteryExemption');
    } catch (_) {}
  }

  // ── Overlay Permission ───────────────────────────────────────────────────────

  /// Returns true if the app has SYSTEM_ALERT_WINDOW (Display over other apps) permission.
  static Future<bool> hasOverlayPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasOverlayPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system dialog to grant overlay permission.
  static Future<void> requestOverlayPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (_) {}
  }

  /// Opens Universal / MIUI specific "App Info" screen for the app to grant permissions.
  static Future<void> openAppInfoSettings() async {
    try {
      await _channel.invokeMethod('openAppInfoSettings');
    } catch (_) {}
  }

  // ── Service Control ──────────────────────────────────────────────────────────

  /// Tells the native service to reload the current configuration from persistency.
  static Future<void> startMonitoring() async {
    try {
      await _channel.invokeMethod('startMonitoring');
    } catch (_) {}
  }

  /// Updates the entire set of locked packages and their targets in the native layer.
  static Future<void> updateLockedApps(Map<String, int> configs) async {
    try {
      await _channel.invokeMethod('updateLockedApps', {
        'configs': configs,
      });
    } catch (_) {}
  }

  /// Stops background monitoring.
  static Future<void> stopMonitoring() async {
    try {
      await _channel.invokeMethod('stopMonitoring');
    } catch (_) {}
  }

  /// Reports push-up completion. Native service unlocks the app indefinitely until navigated away.
  static Future<void> reportUnlocked(String packageName) async {
    try {
      await _channel.invokeMethod('reportUnlocked', {
        'packageName': packageName,
      });
    } catch (_) {}
  }

  /// Pushes this application to the background, revealing the application underneath it.
  static Future<void> sendToBackground() async {
    try {
      await _channel.invokeMethod('sendToBackground');
    } catch (_) {}
  }

  /// Forces the system back to the Android Home Launcher.
  static Future<void> sendToHomeScreen() async {
    try {
      await _channel.invokeMethod('sendToHomeScreen');
    } catch (_) {}
  }

  /// Gets all persisted locked apps from Android SharedPreferences.
  static Future<Map<String, int>?> getLockedApps() async {
    try {
      final result = await _channel.invokeMethod('getLockedApps');
      if (result != null) {
        return Map<String, int>.from(result as Map);
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
