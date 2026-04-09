import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';

class UserProfileService {
  static const String _profileKey = 'user_profile';
  static const String _pushupsKeyPrefix = 'pushups_';

  // Singleton pattern to ensure all listeners use the same notifier
  static final UserProfileService _instance = UserProfileService._internal();
  factory UserProfileService() => _instance;
  UserProfileService._internal();

  final ValueNotifier<int> pushUpsNotifier = ValueNotifier<int>(0);

  Future<void> saveProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
  }

  Future<UserProfile> getProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_profileKey);
    if (data == null) return UserProfile.defaultProfile();
    return UserProfile.fromJson(jsonDecode(data));
  }

  String _getTodayKey() {
    final now = DateTime.now();
    return '$_pushupsKeyPrefix${now.year}_${now.month}_${now.day}';
  }

  Future<void> addPushUps(int count) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _getTodayKey();
    final current = prefs.getInt(key) ?? 0;
    final newValue = current + count;
    await prefs.setInt(key, newValue);
    
    // Notify listeners
    pushUpsNotifier.value = newValue;
  }

  Future<int> getTodayPushUps() async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(_getTodayKey()) ?? 0;
    pushUpsNotifier.value = count;
    return count;
  }
  
  double calculateCalories(int pushUps, UserProfile profile) {
    // MET for push ups is roughly 3.8
    // Calories = MET * Weight_kg * 3.5 / 200 * duration_mins
    // Assuming each push up takes ~2.5 seconds
    double durationMins = (pushUps * 2.5) / 60;
    return 3.8 * profile.weight * 3.5 / 200 * durationMins;
  }
}
