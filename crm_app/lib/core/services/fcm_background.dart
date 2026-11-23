import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';
import 'fcm_data_message_display.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
  if (kDebugMode) {
    debugPrint(
      'FCM background data keys=${message.data.keys} '
      'hasNotification=${message.notification != null}',
    );
  }
  // Notification-payload alerts are displayed by Android/iOS. This isolate
  // only posts a local tray for data-only messages while the process can run.
  await showFcmDataMessageAsLocalNotification(message);
}
