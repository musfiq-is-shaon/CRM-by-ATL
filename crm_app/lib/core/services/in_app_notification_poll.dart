import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/notification_model.dart';
import '../../presentation/providers/auth_provider.dart';
import '../../presentation/providers/notifications_provider.dart';
import 'notification_service.dart';

/// Poll `/api/notifications` while the app is foregrounded so alerts appear without push.
/// Call on a timer + on resume.
///
/// Shows a tray notification only when a **new** row appears (id not seen before last fetch).
Future<void> pollForNewInAppNotifications(WidgetRef ref) async {
  if (ref.read(authProvider).status != AuthStatus.authenticated) return;

  final before = ref.read(notificationsProvider).items;
  final idsBefore = {for (final x in before) x.id};

  await ref.read(notificationsProvider.notifier).load(silent: true);

  final after = ref.read(notificationsProvider).items;

  NotificationItem? toShow;
  for (final i in after) {
    if (!i.isRead && !idsBefore.contains(i.id)) {
      toShow = i;
      break;
    }
  }
  if (toShow == null) return;

  // First-ever load: many rows at once — don't spam one tray per row.
  if (before.isEmpty && after.length > 2) {
    return;
  }

  final ns = NotificationService();
  await ns.initialize();
  await ns.showTrayNotification(
    title: toShow.displayTitle,
    body: toShow.displayMessage.isNotEmpty ? toShow.displayMessage : toShow.title,
    payload: toShow.id,
  );
}
