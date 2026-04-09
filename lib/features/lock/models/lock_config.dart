class LockConfig {
  final String appName;

  /// Real Android package name (e.g. 'com.instagram.android').
  /// Sent to the native service as the detection target.
  final String packageName;

  final int targetPushUps;

  const LockConfig({
    required this.appName,
    required this.packageName,
    required this.targetPushUps,
  });
}
