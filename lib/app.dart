import 'package:flutter/material.dart';
import 'core/platform/native_bridge.dart';
import 'core/theme/app_theme.dart';
import 'features/lock/controllers/lock_controller.dart';
import 'features/lock/pages/home_page.dart';
import 'features/lock/pages/lock_screen_page.dart';
import 'features/lock/services/app_lock_service.dart';
import 'features/lock/models/lock_config.dart';
import 'features/me/pages/me_page.dart';
import 'features/me/services/user_profile_service.dart';


class PushUpLockerApp extends StatefulWidget {
  const PushUpLockerApp({super.key});

  @override
  State<PushUpLockerApp> createState() => _PushUpLockerAppState();
}

class _PushUpLockerAppState extends State<PushUpLockerApp> {
  /// Global navigator key — lets us navigate from outside the widget tree
  /// (e.g., when a lock event arrives from the native service).
  static final _navigatorKey = GlobalKey<NavigatorState>();

  /// Shared AppLockService instance passed down to HomePage.
  final _appLockService = AppLockService();

  /// User Profile Service for tracking push ups
  final _userProfileService = UserProfileService();


  /// Prevents stacking multiple LockScreenPages when the service fires quickly.
  bool _lockScreenVisible = false;

  @override
  void initState() {
    super.initState();

    // Initialise the native bridge and assign the lock callback.
    NativeBridge.initialize();
    NativeBridge.onAppLocked = _handleAppLocked;
  }

  @override
  void dispose() {
    NativeBridge.onAppLocked = null;
    super.dispose();
  }

  // ── Lock Trigger ─────────────────────────────────────────────────────────────

  /// Called by [NativeBridge] when Android detects a locked app in the foreground.
  Future<void> _handleAppLocked(String packageName) async {
    // Guard: do not stack multiple lock screens
    if (_lockScreenVisible) return;

    // Try to load state from Native if Flutter state is empty
    if (!_appLockService.shouldBlockPackage(packageName)) {
      await _appLockService.loadFromNative();
    }

    var config = _appLockService.getLockConfig(packageName);

    // Final fallback (should not happen often with SharedPreferences fix)
    if (config == null) {
      config = LockConfig(appName: packageName, packageName: packageName, targetPushUps: 10);
      _appLockService.saveLockConfig(config);
    }

    _lockScreenVisible = true;

    final selectedConfig = config;
    final controller = LockController()..startLock(selectedConfig);

    // Use PageRouteBuilder to eliminate sliding animation (instant takeover)
    final route = PageRouteBuilder<bool>(
      opaque: true,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, __, ___) => LockScreenPage(controller: controller),
    );

    void executePush() {
      _navigatorKey.currentState?.push<bool>(route).then((didUnlock) {
        _lockScreenVisible = false;
        if (didUnlock == true) {
          _userProfileService.addPushUps(selectedConfig.targetPushUps);
          NativeBridge.reportUnlocked(packageName);
          NativeBridge.sendToBackground();
        }
      });
    }

    // If already mounted and hot, push instantly. Otherwise wait 1 frame for cold boot.
    if (_navigatorKey.currentState != null) {
      executePush();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => executePush());
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PushUpLocker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      navigatorKey: _navigatorKey,
      home: MainShell(appLockService: _appLockService),
    );
  }
}

class MainShell extends StatefulWidget {
  final AppLockService appLockService;
  const MainShell({super.key, required this.appLockService});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(appLockService: widget.appLockService),
      const MePage(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Me',
          ),
        ],
      ),
    );
  }
}

