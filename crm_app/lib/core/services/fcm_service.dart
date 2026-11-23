import 'dart:async' show unawaited;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../firebase_options.dart';
import '../network/storage_service.dart';
import 'fcm_backend_contract.dart';
import 'fcm_data_message_display.dart';
import 'fcm_tap_router.dart';
import 'notification_service.dart';

class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();
  static const _keepAlive = MethodChannel('app.atl.crm/oem_push');

  bool _started = false;
  String? _lastToken;

  Future<void> Function(String token, String platform)? _registerToken;
  Future<void> Function(String token)? _removeToken;

  Future<void> Function(
    RemoteMessage message, {
    required bool showedTray,
    required bool fromTap,
  })? _foregroundSideEffects;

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
    Future<void> Function(
      RemoteMessage message, {
      required bool showedTray,
      required bool fromTap,
    })? callback,
  ) {
    _foregroundSideEffects = callback;
  }

  Future<void> refreshFcmRegistrationIfPossible() async {
    if (!_started) return;
    try {
      await _requestPushPermission(FirebaseMessaging.instance);
      final token = await _readFcmToken();
      if (kDebugMode) {
        debugPrint(
          'FCM getToken ${token == null ? "null" : "len=${token.length}"}',
        );
      }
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

    await _requestPushPermission(messaging);

    // iOS: OS presents FCM `notification` alerts in the foreground.
    // Data-only still uses a local notification in [_onForegroundMessage].
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) async {
      if (kDebugMode) {
        debugPrint('FCM opened app id=${message.messageId}');
      }
      await _foregroundSideEffects?.call(
        message,
        showedTray: false,
        fromTap: true,
      );
      await FcmTapRouter.openInboxIfPossible(message);
    });

    messaging.onTokenRefresh.listen((token) {
      if (kDebugMode) {
        debugPrint('FCM token refreshed (len=${token.length})');
      }
      unawaited(_persistAndRegister(token));
    });

    try {
      final token = await _readFcmToken();
      if (token != null && kDebugMode) {
        debugPrint('FCM token ready len=${token.length}');
      }
      if (token != null) {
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

  Future<void> _requestPushPermission(FirebaseMessaging messaging) async {
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (kDebugMode) {
      debugPrint('FCM permission=${settings.authorizationStatus}');
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      final notif = await Permission.notification.status;
      if (!notif.isGranted) {
        await Permission.notification.request();
      }
    }
  }

  /// iOS [getToken] is empty until APNs has handed a device token.
  Future<String?> _readFcmToken() async {
    final messaging = FirebaseMessaging.instance;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      String? apns = await messaging.getAPNSToken();
      for (var i = 0; i < 12 && apns == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        apns = await messaging.getAPNSToken();
      }
      if (apns == null) {
        if (kDebugMode) {
          debugPrint('FCM skipped getToken: APNs token not ready');
        }
        return null;
      }
      if (kDebugMode) {
        debugPrint('FCM APNs token ready');
      }
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
    return messaging.getToken();
  }

  Future<void> _persistAndRegister(String token) async {
    _lastToken = token;
    await StorageService().saveFcmDeviceToken(token);
    final platform = defaultTargetPlatform == TargetPlatform.iOS
        ? kFcmPlatformIos
        : kFcmPlatformAndroid;
    final register = _registerToken;
    if (register == null) {
      if (kDebugMode) {
        debugPrint('FCM token saved locally; backend register not bound yet');
      }
      return;
    }
    try {
      await register(token, platform);
      if (kDebugMode) {
        debugPrint('FCM backend register OK platform=$platform');
      }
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
      return s.authorizationStatus == AuthorizationStatus.authorized ||
          s.authorizationStatus == AuthorizationStatus.provisional;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.notification.status;
      return status.isGranted;
    }
    return false;
  }

  Future<void> handleInitialMessageOpenedApp() async {
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial == null) return;
    if (kDebugMode) {
      debugPrint('FCM getInitialMessage id=${initial.messageId}');
    }
    await _foregroundSideEffects?.call(
      initial,
      showedTray: false,
      fromTap: true,
    );
    await FcmTapRouter.openInboxIfPossible(initial);
  }

  Future<void> _onForegroundMessage(RemoteMessage message) async {
    if (kDebugMode) {
      debugPrint(
        'FCM foreground id=${message.messageId} '
        'data=${message.data.keys} hasNotification=${message.notification != null}',
      );
    }
    var showedTray = false;
    final osHasAlert = message.notification != null;
    final skipLocalOnIos = !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        osHasAlert;
    if (!skipLocalOnIos && await _osAllowsPushPresentation()) {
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
    } else if (skipLocalOnIos) {
      showedTray = true;
    }
    await _foregroundSideEffects?.call(
      message,
      showedTray: showedTray,
      fromTap: false,
    );
  }
}
