import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:motion/motion.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/services/app_tracking_transparency_helper.dart';
import 'core/services/fcm_background.dart';
import 'core/services/fcm_service.dart';
import 'core/services/location_service.dart';
import 'core/services/notification_service.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // Optional — use --dart-define-from-file=.env or --dart-define instead.
  }

  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }

  final notificationService = NotificationService();
  await notificationService.initialize();

  await FcmService.instance.initialize();

  await requestAppTrackingTransparencyIfNeeded();

  await Motion.instance.initialize();
  Motion.instance.setUpdateInterval(60.fps);

  final locationService = LocationService();
  await locationService.init();

  runApp(const ProviderScope(child: CRMApp()));
}
