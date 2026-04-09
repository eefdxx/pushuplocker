class LockAppItem {
  final String name;
  final String iconName;

  /// Real Android package name (e.g. 'com.instagram.android').
  /// Used by the native monitoring service to detect foreground app.
  final String packageName;

  const LockAppItem({
    required this.name,
    required this.iconName,
    required this.packageName,
  });
}
