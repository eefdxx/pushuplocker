class UserProfile {
  final double height; // in cm
  final double weight; // in kg
  final int age;
  final int dailyPushUpTarget;

  UserProfile({
    required this.height,
    required this.weight,
    required this.age,
    this.dailyPushUpTarget = 100,
  });

  Map<String, dynamic> toJson() {
    return {
      'height': height,
      'weight': weight,
      'age': age,
      'dailyPushUpTarget': dailyPushUpTarget,
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      height: (json['height'] as num).toDouble(),
      weight: (json['weight'] as num).toDouble(),
      age: json['age'] as int,
      dailyPushUpTarget: json['dailyPushUpTarget'] as int? ?? 100,
    );
  }

  factory UserProfile.defaultProfile() {
    return UserProfile(height: 170, weight: 65, age: 25, dailyPushUpTarget: 100);
  }
}
