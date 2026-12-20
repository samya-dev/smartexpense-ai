import 'package:flutter/material.dart';

class SavingsGoal {
  final String id;
  final String title;
  final double savedMad;
  final double targetMad;
  final String icon;
  final bool isArchived;

  const SavingsGoal({
    required this.id,
    required this.title,
    required this.savedMad,
    required this.targetMad,
    this.icon = 'savings',
    this.isArchived = false,
  });

  double get progress =>
      targetMad <= 0 ? 0 : (savedMad / targetMad).clamp(0, 1).toDouble();

  bool get isCompleted => targetMad > 0 && savedMad >= targetMad;

  SavingsGoal copyWith({
    String? id,
    String? title,
    double? savedMad,
    double? targetMad,
    String? icon,
    bool? isArchived,
  }) =>
      SavingsGoal(
        id: id ?? this.id,
        title: title ?? this.title,
        savedMad: savedMad ?? this.savedMad,
        targetMad: targetMad ?? this.targetMad,
        icon: icon ?? this.icon,
        isArchived: isArchived ?? this.isArchived,
      );

  Map<String, Object?> toMap(String userId) => {
        'id': id,
        'user_id': userId,
        'title': title,
        'saved_mad': savedMad,
        'target_mad': targetMad,
        'icon': icon,
        'is_archived': isArchived ? 1 : 0,
        'created_at': DateTime.now().toIso8601String(),
      };

  factory SavingsGoal.fromMap(Map<String, Object?> map) => SavingsGoal(
        id: map['id'] as String,
        title: map['title'] as String,
        savedMad: (map['saved_mad'] as num).toDouble(),
        targetMad: (map['target_mad'] as num).toDouble(),
        icon: (map['icon'] as String?) ?? 'savings',
        isArchived: ((map['is_archived'] as num?)?.toInt() ?? 0) == 1,
      );
}

const List<String> savingsGoalIcons = [
  'savings',
  'laptop',
  'flight',
  'school',
  'phone',
  'home',
  'gift',
  'directions_car',
  'flag',
];

IconData goalIconData(String key) => switch (key) {
      'laptop' => Icons.laptop_mac_rounded,
      'flight' => Icons.flight_takeoff_rounded,
      'school' => Icons.school_rounded,
      'phone' => Icons.smartphone_rounded,
      'home' => Icons.home_rounded,
      'gift' => Icons.card_giftcard_rounded,
      'directions_car' => Icons.directions_car_rounded,
      'flag' => Icons.flag_outlined,
      _ => Icons.savings_rounded,
    };