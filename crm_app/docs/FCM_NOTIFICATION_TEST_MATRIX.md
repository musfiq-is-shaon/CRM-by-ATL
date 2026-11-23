# FCM notification test matrix

Channel ID: `crm_fcm_default`. Android package: `app.atl.crm`. iOS bundle: `com.musfiqul.crmapp`. Firebase: `crm-notification-17341`.

Do not log full FCM tokens. `FCM send accepted` ≠ displayed on device.

## Firebase Console (Test A)

1. App logged in, notifications allowed, token registered (debug log `FCM backend register OK`).
2. Firebase Console → Messaging → test message to **that app instance** / token.
3. Use **Notification title and body** (not data-only).
4. Repeat: app open, Home/minimized, Recents swipe, lock screen.

If A works and CRM events fail → backend payload/targeting. If A fails → native/permission/APNs/OEM.

## Backend (Test B)

Trigger a real CRM event that already sends FCM. Compare with A.

## Debugging

Android:

```bash
adb logcat | grep -E 'FCM|FirebaseMessaging|crm_fcm'
adb shell dumpsys package app.atl.crm | grep stopped
```

`stopped=true` after Recents on some OEMs: OS will not deliver until the user launches the app.

iOS: Xcode device console / macOS Console for `CRM APNs token` / `CRM APNs register failed`. Settings → CRM → Notifications must allow Lock Screen / Banners / Sounds.

## Android matrix

Device / version / build: **pending (not run in this session)**.

| # | State | Expected | Actual | Status |
| --- | --- | --- | --- | --- |
| 1 | Foreground | Local tray | — | pending |
| 2 | Home / minimized | OS or data-only native tray | — | pending |
| 3 | Recents swipe | OS tray if `notification` payload and app not stopped | — | pending |
| 4 | OS process kill (not force-stop) | Same as 3 | — | pending |
| 5 | Locked | Public visibility tray | — | pending |
| 6 | Screen off | Same | — | pending |
| 7 | Doze | High priority may still delay | — | pending |
| 8 | Battery Saver | May delay | — | pending |
| 9 | After reboot | After first launch + token | — | pending |
| 10 | Settings Force Stop | **No FCM** (OS) | — | N/A (limit) |
| 11 | Permission denied | No tray | — | pending |
| 12 | Permission allowed | Trays as 1–3 | — | pending |
| 13 | Channel disabled | No Android tray | — | pending |
| 14 | Tap from terminated | Opens Notifications | — | pending |
| 15 | Debug vs release | Same if signing/Firebase match | — | pending |

## iOS matrix (physical device)

| # | State | Expected | Actual | Status |
| --- | --- | --- | --- | --- |
| 1 | Foreground | One OS alert (`notification`) | — | pending |
| 2 | Minimized | OS APNs alert | — | pending |
| 3 | Swiped away | OS APNs **alert** only | — | pending |
| 4 | Locked | Banner/lock if allowed | — | pending |
| 5 | Screen off | Same | — | pending |
| 6 | Low Power | Alert still allowed | — | pending |
| 7 | Auth granted | Alerts | — | pending |
| 8 | Auth denied | None | — | pending |
| 9 | Focus | May silence | — | pending |
| 10 | Scheduled Summary | Delayed | — | pending |
| 11 | Debug | Sandbox APNs | — | pending |
| 12 | `flutter run --release` | Sandbox token type (dev profile) | — | pending |
| 13 | Tap terminated | Inbox after login | — | pending |
| 14 | Sound | Default if `aps.sound` | — | pending |
| 15 | APNs+FCM token | `getAPNSToken` then `getToken` | — | pending |

Simulator: APNs **fail**. Force-quit silent pushes: **not delivered** (Apple).

## Reproduce a failure

1. Note build type, device, OEM, permission, Focus.
2. Send Test A then Test B.
3. Record Firebase message id (send accepted only).
4. Android: `dumpsys package` `stopped`.
5. iOS: Console `CRM APNs`.
