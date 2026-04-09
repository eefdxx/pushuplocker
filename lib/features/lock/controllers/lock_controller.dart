import '../models/lock_config.dart';

class LockController {
  LockConfig? _config;
  int _currentCount = 0;
  bool _isLocked = false;

  void startLock(LockConfig config) {
    _config = config;
    _currentCount = 0;
    _isLocked = true;
  }

  LockConfig? get config => _config;

  int get currentCount => _currentCount;

  int get target => _config?.targetPushUps ?? 0;

  String get appName => _config?.appName ?? '';

  bool get isLocked => _isLocked;

  bool get isUnlocked {
    if (_config == null) return false;
    return _currentCount >= target;
  }

  int get remaining {
    final remain = target - _currentCount;
    return remain > 0 ? remain : 0;
  }

  double get progress {
    if (target == 0) return 0;
    return (_currentCount / target).clamp(0, 1);
  }

  void increment() {
    if (!_isLocked) return;

    _currentCount++;

    if (_currentCount >= target) {
      _isLocked = false;
    }
  }

  void reset() {
    _config = null;
    _currentCount = 0;
    _isLocked = false;
  }
}
