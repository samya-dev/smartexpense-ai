import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'local_notification_service.dart';

enum NotificationChannel { alerts, goals, nourAi }

class StoredAppNotification {
  final String id;
  final String title;
  final String body;
  final NotificationChannel channel;
  final String kind;
  final DateTime createdAt;
  final bool isHighlighted;

  const StoredAppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.channel,
    required this.kind,
    required this.createdAt,
    this.isHighlighted = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'channel': channel.name,
        'kind': kind,
        'createdAt': createdAt.toIso8601String(),
        'isHighlighted': isHighlighted,
      };

  factory StoredAppNotification.fromJson(Map<String, dynamic> json) {
    final channel = NotificationChannel.values.firstWhere(
      (value) => value.name == json['channel'],
      orElse: () => NotificationChannel.alerts,
    );
    return StoredAppNotification(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      channel: channel,
      kind: (json['kind'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
              DateTime.now(),
      isHighlighted: json['isHighlighted'] as bool? ?? false,
    );
  }
}

class MizaNotificationLog {
  MizaNotificationLog._();

  static String _key(String userId) => 'user_${userId}_notification_events';

  static Future<void> record({
    required String? userId,
    required String id,
    required String title,
    required String body,
    required NotificationChannel channel,
    required String kind,
    bool isHighlighted = false,
    bool pushToSystem = true,
  }) async {
    if (userId == null || userId.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final existing = await load(userId);
    existing.removeWhere((event) => event.id == id);
    existing.insert(
      0,
      StoredAppNotification(
        id: id,
        title: title,
        body: body,
        channel: channel,
        kind: kind,
        createdAt: DateTime.now(),
        isHighlighted: isHighlighted,
      ),
    );
    final trimmed = existing.take(40).toList();
    await prefs.setString(
      _key(userId),
      jsonEncode(trimmed.map((event) => event.toJson()).toList()),
    );

    if (pushToSystem) {
      unawaited(
        LocalNotificationService.instance.showFromLog(
          userId: userId,
          id: id,
          title: title,
          body: body,
          channel: channel,
        ),
      );
    }
  }

  static Future<List<StoredAppNotification>> load(String? userId) async {
    if (userId == null || userId.isEmpty) return [];
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId));
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType()
          .map((event) =>
              StoredAppNotification.fromJson(Map<String, dynamic>.from(event)))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
