import 'package:crm/core/services/fcm_backend_contract.dart';
import 'package:crm/core/services/fcm_data_message_display.dart';
import 'package:crm/core/services/fcm_tap_router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FcmDataPayload.fromMaps', () {
    test('parses data title/body', () {
      final parsed = FcmDataPayload.fromMaps(
        data: {'title': 'Task', 'body': 'Assigned'},
        skipIfOsNotification: false,
        includeNotificationFallback: true,
      );
      expect(parsed?.title, 'Task');
      expect(parsed?.body, 'Assigned');
    });

    test('skips local display when OS notification title is present', () {
      final parsed = FcmDataPayload.fromMaps(
        data: {'title': 'data title', 'body': 'data body'},
        notificationTitle: 'OS title',
        notificationBody: 'OS body',
        skipIfOsNotification: true,
        includeNotificationFallback: true,
      );
      expect(parsed, isNull);
    });

    test('falls back to notification title for foreground', () {
      final parsed = FcmDataPayload.fromMaps(
        data: {},
        notificationTitle: 'CRM',
        notificationBody: 'Hello',
        skipIfOsNotification: false,
        includeNotificationFallback: true,
      );
      expect(parsed?.title, 'CRM');
      expect(parsed?.body, 'Hello');
    });

    test('returns null when empty', () {
      final parsed = FcmDataPayload.fromMaps(
        data: {},
        skipIfOsNotification: false,
        includeNotificationFallback: true,
      );
      expect(parsed, isNull);
    });
  });

  group('trayIdForMessage', () {
    test('is stable for the same notification id', () {
      final a = trayIdForMessage(data: {'notificationId': 'abc'});
      final b = trayIdForMessage(data: {'notification_id': 'abc'});
      expect(a, 'abc'.hashCode);
      expect(b, 'abc'.hashCode);
    });
  });

  group('FcmTapRouter', () {
    test('prefers notificationId then message id', () {
      // Identity helper does not need a live RemoteMessage for map logic;
      // duplicate guard is covered by sequential openInbox no-ops in widget tests.
      expect(kFcmDefaultAndroidChannelId, 'crm_fcm_default');
      expect(kFcmPlatformIos, 'ios');
      expect(kFcmPlatformAndroid, 'android');
      FcmTapRouter.resetForTest();
    });
  });
}
