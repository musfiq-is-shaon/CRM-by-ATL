import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/notification_model.dart';
import '../../presentation/providers/auth_provider.dart';
import '../../presentation/providers/notifications_provider.dart';
import 'notification_service.dart';

Future<void> syncNotificationsAndMaybeShowTrayFromApi(
  WidgetRef ref,
  RemoteMessage message, {
  required bool alreadyShowedTrayFromFcmPayload,
  required bool fromTap,
}) async {
  if (ref.read(authProvider).status != AuthStatus.authenticated) return;

  await ref.read(notificationsProvider.notifier).load(silent: true);

  if (fromTap || alreadyShowedTrayFromFcmPayload) return;

  final data = message.data;
  final idHint = data['notificationId']?.toString().trim() ??
      data['notification_id']?.toString().trim() ??
      data['id']?.toString().trim();

  final items = ref.read(notificationsProvider).items;

  NotificationItem? pick;
  if (idHint != null && idHint.isNotEmpty) {
    for (final i in items) {
      if (i.id == idHint) {
        pick = i;
        break;
      }
    }
  }

  pick ??= _newestUnreadByTime(items);
  if (pick == null) return;

  final ns = NotificationService();
  await ns.initialize();
  await ns.showFcmForegroundNotification(
    title: pick.displayTitle,
    body: pick.displayMessage.isNotEmpty ? pick.displayMessage : pick.title,
    payload: pick.id,
  );
}

NotificationItem? _newestUnreadByTime(List<NotificationItem> items) {
  NotificationItem? best;
  DateTime? bestTime;
  for (final i in items) {
    if (i.isRead) continue;
    final t = i.createdAt;
    if (t == null) continue;
    final prev = bestTime;
    if (prev == null || t.isAfter(prev)) {
      bestTime = t;
      best = i;
    }
  }
  return best;
}
