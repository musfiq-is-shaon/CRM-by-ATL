# FCM terminated-notification audit

Project: `crm_app` (Flutter CRM). Firebase project `crm-notification-17341`.

Observed (product): tray appears in **foreground** and **background (process alive)**; tray does **not** appear after **Recents swipe / process gone**, on **Android and iOS**. Backend owners state messages include a notification payload and high priority.

## Existing architecture

| Layer | Role |
| --- | --- |
| `lib/main.dart` | `WidgetsFlutterBinding.ensureInitialized`, `onBackgroundMessage`, `Firebase.initializeApp`, `FcmService.initialize` |
| `lib/core/services/fcm_service.dart` | Permission, token, `onMessage`, `onMessageOpenedApp`, `getInitialMessage` |
| `lib/core/services/fcm_background.dart` | Top-level `@pragma('vm:entry-point')` handler |
| `lib/core/services/fcm_data_message_display.dart` | Local tray for **data-only** |
| `lib/core/services/in_app_notification_poll.dart` | 25s poll **while the UI is resumed** |
| Android `CrmFirebaseMessagingService` | Native tray while process is alive |
| Android `FcmKeepAliveService` | Optional FGS after login (OEM) |
| iOS `CrmIosPush.swift` | UIScene APNs delegate + sandbox vs production token type |
| Backend (not in this repo) | Flask `notifications.py` per Postman; `POST /api/notifications/device/register` |

**IDs:** Android `applicationId` `app.atl.crm`. iOS bundle `com.musfiqul.crmapp`. Channel `crm_fcm_default`.

**Packages:** `firebase_core` 4.15.2, `firebase_messaging` 16.7.1, Flutter SDK from `crm_app` (`sdk: ^3.11.0`).

## Confirmed defects (code)

1. **Background success was process-local, not OS-alert proof.** Native Android posted a tray for **every** non-foreground FCM (including payloads the OS would also show). Dart background handler posted local trays for data-only. Recents swipe kills that process. That matches “works minimized, fails after swipe” on **both** platforms.

2. **Terminated display must not depend on Dart.** Standard FCM `notification` + APNs `alert` is shown by Play Services / APNs with the app dead. The previous native Android path hid whether the OS path worked.

3. **iOS Release + development signing.** `firebase_messaging` maps Release → APNs **production**. `flutter run --release` still uses `aps-environment = development`. Token mapping then targets the wrong APNs environment (`CrmIosPush.swift` / Podfile patch).

4. **iOS UIScene.** Plugins register after `didFinishLaunching`. `FLTFirebaseMessagingPlugin.configureNotificationCenterDelegate()` and `registerForRemoteNotifications()` must run in `AppDelegate` (now in `CrmIosPush.configureAtLaunch`).

5. **Duplicate trays.** iOS foreground used both `setForegroundNotificationPresentationOptions(alert: true)` and `flutter_local_notifications`. API sync also posted a tray on **notification tap** (`showedTray: false`).

6. **Default FCM small icon** was `@mipmap/ic_launcher` (adaptive). Play Services can drop or blank terminated Android alerts. Replaced with `@drawable/ic_stat_notify`.

7. **Backend is not in this repository.** Postman documents register/remove only (`notifications.py`). HTTP v1 `android.notification.channel_id` and `apns.headers` cannot be verified here. If `channel_id` is missing or not `crm_fcm_default`, Android 8+ may drop **killed-state** alerts while a live process still shows a local tray.

## Possible external causes (not in git)

- Firebase Console APNs auth key / Team ID / key ID for `com.musfiqul.crmapp`.
- Xcode **Push Notifications** capability vs App ID (entitlements already have `aps-environment`).
- OEM Recents swipe = force-stop (Xiaomi/Oppo/Vivo/…). Play Services will not deliver until the user opens the app. Not an application bug.
- Android Settings **Force stop**. Same.
- iOS Focus / Scheduled Summary / denied alerts.
- Backend sending `android.notification` only (iOS still data-only) or `apns.payload.aps` with `content-available` and **no** `alert` (killed iOS drops it).
- Backend sending to a stale token after reinstall.

## Android findings

- Manifest: `POST_NOTIFICATIONS`, default channel meta-data, single `MESSAGING_EVENT` service (`tools:node="replace"`).
- Channel created in `CrmApplication.onCreate` at `IMPORTANCE_HIGH`, id `crm_fcm_default`.
- R8 keeps Firebase (`proguard-rules.pro`).
- Keep-alive FGS cannot outrank OEM force-stop after Recents on aggressive skins.
- Force-stop and some OEM swipes: **no FCM** until manual launch.

## iOS findings

- `UIBackgroundModes` includes `remote-notification` (content-available only; **not** required for visible alerts).
- Entitlements: `aps-environment` `development` (correct for `flutter run`).
- `GoogleService-Info.plist` bundle id matches `firebase_options.dart`.
- APNs key upload is Console-only (not verifiable from source).

## OS limits (not bugs)

| State | Android | iOS |
| --- | --- | --- |
| Foreground | App shows local / OS presentation | App or OS presentation |
| Background, process alive | OS alert **or** data-only `onMessageReceived` | OS alert **or** awake Dart for data |
| Recents swipe / killed | OS shows **notification** payload if app is **not** stopped | OS shows **APNs alert** only |
| Settings Force Stop | No FCM | n/a |
| Data-only + killed | No tray | No tray |
| Silent `content-available` after swipe-away | n/a | Not delivered |

## Risks

- Changing backend `channel_id` to a **new** unused id would drop Android 8+ alerts until that channel is created.
- Do not treat FCM HTTP 200 / message id as device display.
