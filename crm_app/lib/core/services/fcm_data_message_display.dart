import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// FCM **data** payload — `"data": { "title": "...", "body": "..." }` with high priority.
class FcmDataPayload {
  const FcmDataPayload({required this.title, required this.body});

  final String title;
  final String body;

  static FcmDataPayload? parseForForeground(RemoteMessage message) {
    return _parse(message, includeNotificationFallback: true);
  }

  static FcmDataPayload? parseForBackgroundLocalNotification(
    RemoteMessage message,
  ) {
    // Prefer OS tray when a `notification` block is present (killed/background).
    // Still show a local notification for data-only so closed-app pushes appear
    // when the isolate is woken.
    if (message.notification != null) {
      return null;
    }
    return _parse(message, includeNotificationFallback: true);
  }

  static FcmDataPayload? _parse(
    RemoteMessage message, {
    required bool includeNotificationFallback,
  }) {
    final d = message.data;
    var title = d['title']?.toString().trim() ?? '';
    var body = d['body']?.toString().trim() ?? '';
    if (title.isEmpty) {
      title = d['gcm.notification.title']?.toString().trim() ??
          d['notification_title']?.toString().trim() ??
          '';
    }
    if (body.isEmpty) {
      body = d['gcm.notification.body']?.toString().trim() ??
          d['notification_body']?.toString().trim() ??
          '';
    }
    if (includeNotificationFallback && title.isEmpty && body.isEmpty) {
      final n = message.notification;
      title = n?.title?.trim() ?? '';
      body = n?.body?.trim() ?? '';
    }
    if (title.isEmpty && body.isEmpty) {
      return null;
    }
    return FcmDataPayload(
      title: title.isEmpty ? 'Notification' : title,
      body: body,
    );
  }
}

Future<void> showFcmDataMessageAsLocalNotification(RemoteMessage message) async {
  final parsed = FcmDataPayload.parseForBackgroundLocalNotification(message);
  if (parsed == null) {
    if (kDebugMode) {
      debugPrint(
        'FCM background: skip local show '
        'keys=${message.data.keys} hasNotification=${message.notification != null}',
      );
    }
    return;
  }

  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );

  const channel = AndroidNotificationChannel(
    'crm_fcm_default',
    'Push notifications',
    description: 'Real-time data messages (Firebase)',
    importance: Importance.max,
    playSound: true,
    showBadge: true,
  );
  await plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  const androidDetails = AndroidNotificationDetails(
    'crm_fcm_default',
    'Push notifications',
    channelDescription: 'Real-time data messages (Firebase)',
    importance: Importance.max,
    priority: Priority.max,
    icon: '@mipmap/ic_launcher',
  );
  const iosDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );
  await plugin.show(
    DateTime.now().millisecondsSinceEpoch.remainder(100000),
    parsed.title,
    parsed.body,
    const NotificationDetails(android: androidDetails, iOS: iosDetails),
  );
}
