import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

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
  // Native [CrmFirebaseMessagingService] already posts the tray when Dart is
  // not in the foreground (including Recents swipe). Skip a second local banner.
}
