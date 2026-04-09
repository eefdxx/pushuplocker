import '../models/lock_app_item.dart';

/// Dummy app list used for simulation.
/// [packageName] is the REAL Android package name — used by the native service.
const List<LockAppItem> dummyApps = [
  LockAppItem(
    name: 'Instagram',
    iconName: 'camera',
    packageName: 'com.instagram.android',
  ),
  LockAppItem(
    name: 'TikTok',
    iconName: 'music_note',
    packageName: 'com.zhiliaoapp.musically',
  ),
  LockAppItem(
    name: 'YouTube',
    iconName: 'play_circle',
    packageName: 'com.google.android.youtube',
  ),
  LockAppItem(
    name: 'X (Twitter)',
    iconName: 'chat_bubble',
    packageName: 'com.twitter.android',
  ),
  LockAppItem(
    name: 'Facebook',
    iconName: 'group',
    packageName: 'com.facebook.katana',
  ),
];
