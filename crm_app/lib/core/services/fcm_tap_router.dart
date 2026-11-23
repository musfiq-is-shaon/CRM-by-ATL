import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../../presentation/pages/main/notifications_page.dart';
import '../navigation/app_navigator.dart';

/// Opens the existing in-app notifications list after a system-tray tap.
class FcmTapRouter {
  FcmTapRouter._();

  static String? _lastHandled;

  static String tapIdentity(RemoteMessage message) {
    final d = message.data;
    final id = (d['notificationId'] ??
            d['notification_id'] ??
            d['id'] ??
            message.messageId ??
            '')
        .toString()
        .trim();
    return id.isEmpty ? 'unknown' : id;
  }

  static Future<void> openInboxIfPossible(RemoteMessage message) async {
    final id = tapIdentity(message);
    if (_lastHandled == id) return;
    _lastHandled = id;

    final nav = appNavigatorKey.currentState;
    if (nav == null) return;

    await nav.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const NotificationsPage(),
      ),
    );
  }

  @visibleForTesting
  static void resetForTest() {
    _lastHandled = null;
  }
}
