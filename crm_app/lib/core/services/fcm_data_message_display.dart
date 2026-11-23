import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'fcm_backend_contract.dart';

/// Title/body extracted from an FCM **data** map (and optional notification block).
class FcmDataPayload {
  const FcmDataPayload({required this.title, required this.body});

  final String title;
  final String body;

  static FcmDataPayload? parseForForeground(RemoteMessage message) {
    return fromMaps(
      data: message.data,
      notificationTitle: message.notification?.title,
      notificationBody: message.notification?.body,
      skipIfOsNotification: false,
      includeNotificationFallback: true,
    );
  }

  /// Local tray only when the OS will **not** already display an alert.
  static FcmDataPayload? parseForBackgroundLocalNotification(
    RemoteMessage message,
  ) {
    if (message.notification != null) {
      return null;
    }
    return fromMaps(
      data: message.data,
      notificationTitle: null,
      notificationBody: null,
      skipIfOsNotification: false,
      includeNotificationFallback: false,
    );
  }

  static FcmDataPayload? fromMaps({
    required Map<String, dynamic> data,
    String? notificationTitle,
    String? notificationBody,
    required bool skipIfOsNotification,
    required bool includeNotificationFallback,
  }) {
    final hasOsAlert = (notificationTitle != null &&
            notificationTitle.trim().isNotEmpty) ||
        (notificationBody != null && notificationBody.trim().isNotEmpty);
    if (skipIfOsNotification && hasOsAlert) {
      return null;
    }
    var title = data['title']?.toString().trim() ?? '';
    var body = data['body']?.toString().trim() ?? '';
    if (title.isEmpty) {
      title = data['gcm.notification.title']?.toString().trim() ??
          data['notification_title']?.toString().trim() ??
          '';
    }
    if (body.isEmpty) {
      body = data['gcm.notification.body']?.toString().trim() ??
          data['notification_body']?.toString().trim() ??
          '';
    }
    if (includeNotificationFallback && title.isEmpty && body.isEmpty) {
      title = notificationTitle?.trim() ?? '';
      body = notificationBody?.trim() ?? '';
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
        'FCM background: skip local show (OS alert or empty) '
        'keys=${message.data.keys} hasNotification=${message.notification != null}',
      );
    }
    return;
  }

  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@drawable/ic_stat_notify'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );

  const channel = AndroidNotificationChannel(
    kFcmDefaultAndroidChannelId,
    'Push notifications',
    description: 'Real-time alerts from your CRM (Firebase)',
    importance: Importance.max,
    playSound: true,
    showBadge: true,
  );
  await plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  const androidDetails = AndroidNotificationDetails(
    kFcmDefaultAndroidChannelId,
    'Push notifications',
    channelDescription: 'Real-time alerts from your CRM (Firebase)',
    importance: Importance.max,
    priority: Priority.max,
    icon: '@drawable/ic_stat_notify',
  );
  const iosDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );
  final id = trayIdForMessage(
    data: message.data,
    messageId: message.messageId,
    sentTimeMs: message.sentTime?.millisecondsSinceEpoch,
  );
  await plugin.show(
    id,
    parsed.title,
    parsed.body,
    const NotificationDetails(android: androidDetails, iOS: iosDetails),
  );
}

int trayIdForMessage({
  required Map<String, dynamic> data,
  String? messageId,
  int? sentTimeMs,
}) {
  final raw = (data['notificationId'] ??
          data['notification_id'] ??
          data['id'] ??
          messageId ??
          '${sentTimeMs ?? 0}')
      .toString();
  return raw.hashCode;
}
