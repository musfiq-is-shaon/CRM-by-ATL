import 'dart:async' show unawaited;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../firebase_options.dart';
import '../network/storage_service.dart';
import 'fcm_data_message_display.dart';
import 'notification_service.dart';

class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();
  static const _keepAlive = MethodChannel('app.atl.crm/oem_push');

  bool _started = false;
  String? _lastToken;

  Future<void> Function(String token, String platform)? _registerToken;
  Future<void> Function(String token)? _removeToken;

  Future<void> Function(RemoteMessage message, bool showedTray)?
      _foregroundSideEffects;

  void bindBackend({
    required Future<void> Function(String token, String platform) registerToken,
    required Future<void> Function(String token) removeToken,
  }) {
    _registerToken = registerToken;
    _removeToken = removeToken;
    final token = _lastToken;
    if (token != null && token.isNotEmpty) {
      unawaited(_persistAndRegister(token));
    }
  }

  void setForegroundSideEffects(
    Future<void> Function(RemoteMessage message, bool showedTray)? callback,
  ) {
    _foregroundSideEffects = callback;
  }

  Future<void> refreshFcmRegistrationIfPossible() async {
    if (!_started) return;
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        final notif = await Permission.notification.status;
        if (!notif.isGranted) {
          await Permission.notification.request();
        }
      }
      final token = await FirebaseMessaging.instance.getToken();
      debugPrint(
        'FCM getToken ${token == null ? "null" : "len=${token.length}"}',
      );
      if (token != null) {
        await _persistAndRegister(token);
      }
    } catch (e) {
      debugPrint('FCM getToken after login: $e');
    }
  }

  Future<void> unregisterFromBackend() async {
    await _setKeepAlive(false);
    final token = _lastToken ?? await StorageService().getFcmDeviceToken();
    if (token == null || token.isEmpty) return;
    try {
      await _removeToken?.call(token);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FCM unregister failed: $e');
      }
    }
    _lastToken = null;
    await StorageService().clearFcmDeviceToken();
  }

  Future<bool> initialize() async {
    if (_started) return true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
    } catch (e, st) {
      debugPrint('Firebase.initializeApp failed: $e\n$st');
      return false;
    }

    final messaging = FirebaseMessaging.instance;
    await messaging.setAutoInitEnabled(true);

    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
      if (kDebugMode) {
        debugPrint('FCM opened app: ${message.messageId}');
      }
      await _foregroundSideEffects?.call(message, false);
    });

    messaging.onTokenRefresh.listen((token) {
      if (kDebugMode) {
        debugPrint('FCM token refreshed (len=${token.length})');
      }
      unawaited(_persistAndRegister(token));
    });

    try {
      final token = await messaging.getToken();
      if (token != null) {
        if (kDebugMode) {
          final t = token.length > 32 ? '${token.substring(0, 32)}…' : token;
          debugPrint('FCM token: $t');
        }
        await _persistAndRegister(token);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FCM getToken failed: $e');
      }
    }

    _started = true;
    return true;
  }

  Future<void> _persistAndRegister(String token) async {
    _lastToken = token;
    await StorageService().saveFcmDeviceToken(token);
    final platform = defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    final register = _registerToken;
    if (register == null) {
      debugPrint('FCM token saved locally; backend register not bound yet');
      return;
    }
    try {
      await register(token, platform);
      debugPrint('FCM backend register OK platform=$platform');
      await _setKeepAlive(true);
    } catch (e) {
      debugPrint('FCM backend register failed: $e');
    }
  }

  Future<void> _setKeepAlive(bool on) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _keepAlive.invokeMethod<void>(on ? 'startKeepAlive' : 'stopKeepAlive');
    } catch (e) {
      debugPrint('FCM keep-alive: $e');
    }
  }

  Future<bool> _osAllowsPushPresentation() async {
    if (kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final s = await FirebaseMessaging.instance.getNotificationSettings();
      return s.authorizationStatus == AuthorizationStatus.authorized;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.notification.status;
      return status.isGranted;
    }
    return false;
  }

  Future<bool> _mayPresentForegroundTray() async {
    return _osAllowsPushPresentation();
  }

  Future<void> handleInitialMessageOpenedApp() async {
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial == null) return;
    await _foregroundSideEffects?.call(initial, false);
  }

  Future<void> _onForegroundMessage(RemoteMessage message) async {
    debugPrint(
      'FCM foreground id=${message.messageId} '
      'data=${message.data.keys} hasNotification=${message.notification != null}',
    );
    var showedTray = false;
    if (await _mayPresentForegroundTray()) {
      final parsed = FcmDataPayload.parseForForeground(message);
      final notifications = NotificationService();
      await notifications.initialize();
      await notifications.showFcmForegroundNotification(
        title: parsed?.title.isNotEmpty == true
            ? parsed!.title
            : (message.notification?.title ?? 'CRM'),
        body: parsed?.body.isNotEmpty == true
            ? parsed!.body
            : (message.notification?.body ?? 'New notification'),
      );
      showedTray = true;
    }
    await _foregroundSideEffects?.call(message, showedTray);
  }
}
