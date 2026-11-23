# FCM terminated-notification fix report

## Files changed

- `lib/core/services/fcm_service.dart`
- `lib/core/services/fcm_data_message_display.dart`
- `lib/core/services/fcm_background.dart`
- `lib/core/services/fcm_notification_sync.dart`
- `lib/core/services/fcm_tap_router.dart` (new)
- `lib/core/services/fcm_backend_contract.dart` (new)
- `lib/core/services/notification_service.dart` (FCM tray icon)
- `lib/app.dart`
- `lib/main.dart` (skip duplicate `Firebase.initializeApp` if native already configured)
- `android/app/src/main/kotlin/app/atl/crm/CrmFirebaseMessagingService.kt`
- `android/app/src/main/AndroidManifest.xml`
- `android/app/src/main/res/drawable/ic_stat_notify.xml` (new)
- `ios/Runner/AppDelegate.swift`
- `ios/Runner/CrmIosPush.swift`
- `ios/Runner/SceneDelegate.swift`
- `ios/Runner/Runner-Bridging-Header.h`
- `ios/Podfile` (Release APNs type patch)
- `ios/Runner.xcodeproj/project.pbxproj`
- `test/fcm_payload_test.dart` (new)
- `docs/FCM_TERMINATED_NOTIFICATION_AUDIT.md`
- `docs/FCM_TERMINATED_NOTIFICATION_FIX_REPORT.md`
- `docs/FCM_NOTIFICATION_TEST_MATRIX.md`

Backend sources are **not** in this repo. No Flask/Admin SDK files were modified.

## Fixes and why

1. **Hybrid display.** OS owns `notification` / APNs alert trays (background + terminated). Dart/native local trays only for **data-only** while the process can run. Stops tying Recents-swipe UX to a live isolate.

2. **Android `CrmFirebaseMessagingService`.** Posts a tray only when `message.notification == null`. Notification payloads are left to Play Services so killed-state delivery is not duplicated or swallowed.

3. **White status icon `ic_stat_notify`.** Manifest `default_notification_icon` and FCM local notifications use it so terminated Android alerts are visible.

4. **iOS APNs environment.** `CrmIosPush` sets token type from the provisioning `aps-environment` (sandbox vs production) and overwrites the plugin’s Release→Prod stamp. UIScene: `configureNotificationCenterDelegate` + `registerForRemoteNotifications` at launch. `FirebaseApp.configure()` when the default app is missing.

5. **Foreground duplicates.** iOS does not also post a local notification when `RemoteMessage.notification` is present. API fallback tray is skipped on **tap** (`fromTap: true`).

6. **Tap.** `getInitialMessage` / `onMessageOpenedApp` refresh the in-app list and open `NotificationsPage` once per payload id (after login).

7. **Permissions.** iOS `FirebaseMessaging.requestPermission` runs at FCM init (previously Android-only).

8. **Tokens.** iOS waits for APNs before `getToken`. No full tokens logged.

## Before vs after

| State | Before | After (intended) |
| --- | --- | --- |
| Foreground | Local (+ possible iOS OS duplicate) | Android local; iOS OS alert if `notification` present |
| Background, process alive | Native/Dart local even for OS alerts | OS alert for `notification`; local only for data-only |
| Recents swipe | No Dart/native → no tray if payload was effectively data-only | OS tray if FCM `notification` + APNs alert + valid token/channel |
| Tap from killed | List sync only; could spawn extra tray | Inbox route; no extra tray |

## Automated tests

See matrix. Payload parse + channel id tests in `test/fcm_payload_test.dart`. Analyzer on touched Dart files.

## Pending (cannot pass from this workspace)

- Physical Android Recents swipe (stock vs Xiaomi).
- Physical iPhone swipe-away after **Allow** + login on a **fresh install**.
- Firebase Console test message vs CRM backend send (A vs B).
- Confirm backend HTTP v1 includes `notification`, `android.notification.channel_id=crm_fcm_default`, `apns.headers.apns-push-type=alert`, `apns-priority=10`.
- Apple Developer Push capability + Firebase APNs key.

## Outside the repo

Backend `notifications.py` (Flask, referenced by Postman) should send the Admin SDK equivalent of:

- `notification.title` / `notification.body`
- `android.priority = high`
- `android.notification.channel_id = crm_fcm_default`
- `apns.headers`: `apns-push-type=alert`, `apns-priority=10`
- `apns.payload.aps.sound = default`
- Do **not** put `content-available: 1` in `aps` without an `alert` if the goal is a killed-iPhone banner.

## Remaining limitations

- Android **Force stop** and many OEM Recents swipes: no FCM until the user opens the app.
- iOS swipe-away: no Dart; visible banner only if APNs **alert**.
- Keep-alive FGS does not defeat OEM force-stop.
