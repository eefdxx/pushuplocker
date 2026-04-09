import '../../../core/platform/native_bridge.dart';
import '../models/lock_config.dart';

class AppLockService {
  final Map<String, LockConfig> _activeLocks = {};

  Future<void> _syncToNative() async {
    final configs = <String, int>{};
    for (var lock in _activeLocks.values) {
      configs[lock.packageName] = lock.targetPushUps;
    }
    await NativeBridge.updateLockedApps(configs);
  }

  Future<void> loadFromNative() async {
    final data = await NativeBridge.getLockedApps();
    if (data != null) {
      _activeLocks.clear();
      data.forEach((pkg, target) {
        _activeLocks[pkg] = LockConfig(
          appName: pkg,
          packageName: pkg,
          targetPushUps: target,
        );
      });
    }
  }

  Future<void> saveLockConfig(LockConfig config) async {
    _activeLocks[config.packageName] = config;
    await _syncToNative();
  }

  LockConfig? getLockConfig(String packageName) => _activeLocks[packageName];

  List<LockConfig> get allActiveLocks => _activeLocks.values.toList();

  bool hasActiveLock() => _activeLocks.isNotEmpty;

  /// Checks whether the app with [packageName] should be blocked.
  bool shouldBlockPackage(String packageName) {
    return _activeLocks.containsKey(packageName);
  }

  Future<void> clearLock(String packageName) async {
    _activeLocks.remove(packageName);
    await _syncToNative();
  }

  Future<void> clearAllLocks() async {
    _activeLocks.clear();
    await NativeBridge.stopMonitoring();
  }
}
