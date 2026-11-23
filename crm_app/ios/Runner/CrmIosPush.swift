import FirebaseCore
import FirebaseMessaging
import UIKit
import UserNotifications

/// APNs / FCM glue for UIScene + development-signed Release (`flutter run --release`).
///
/// `firebase_messaging` stamps Release as APNs **production**. A development
/// profile is **sandbox**, so FCM delivers to the wrong environment and a
/// killed iPhone never shows a banner.
enum CrmIosPush {
  private static var pendingAPNSToken: Data?
  private static var applyAttempts = 0
  private static var watchTimer: Timer?

  static func configureAtLaunch(_ application: UIApplication) {
    if FirebaseApp.app() == nil {
      FirebaseApp.configure()
    }
    FLTFirebaseMessagingPlugin.configureNotificationCenterDelegate()
    UNUserNotificationCenter.current().requestAuthorization(
      options: [.alert, .badge, .sound]
    ) { _, error in
      if let error {
        NSLog("CRM APNs auth error: %@", error.localizedDescription)
      }
      DispatchQueue.main.async {
        application.registerForRemoteNotifications()
      }
    }
    application.registerForRemoteNotifications()
  }

  static func handleAPNSDeviceToken(_ deviceToken: Data) {
    pendingAPNSToken = deviceToken
    applyAttempts = 0
    NSLog(
      "CRM APNs token bytes=%d env=%@",
      deviceToken.count,
      apsEnvironment()
    )
    applyPendingAPNSToken()
    startWatching()
  }

  static func handleAPNSRegistrationFailure(_ error: Error) {
    NSLog("CRM APNs register failed: %@", error.localizedDescription)
  }

  static func applyPendingAPNSToken() {
    guard let token = pendingAPNSToken else { return }
    guard FirebaseApp.app() != nil else {
      scheduleRetry()
      return
    }
    let type: MessagingAPNSTokenType = apsEnvironment() == "production" ? .prod : .sandbox
    Messaging.messaging().setAPNSToken(token, type: type)
  }

  static func presentDataOnlyIfNeeded(userInfo: [AnyHashable: Any]) {
    if UIApplication.shared.applicationState == .active { return }
    if let aps = userInfo["aps"] as? [AnyHashable: Any], aps["alert"] != nil {
      return
    }
    let title = string(userInfo["title"])
      ?? string(userInfo["gcm.notification.title"])
      ?? string(userInfo["notification_title"])
      ?? "CRM"
    let body = string(userInfo["body"])
      ?? string(userInfo["gcm.notification.body"])
      ?? string(userInfo["notification_body"])
      ?? ""
    if title.isEmpty && body.isEmpty { return }
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    content.userInfo = userInfo
    let id = string(userInfo["gcm.message_id"])
      ?? string(userInfo["notificationId"])
      ?? UUID().uuidString
    UNUserNotificationCenter.current().add(
      UNNotificationRequest(identifier: id, content: content, trigger: nil)
    )
  }

  private static func startWatching() {
    watchTimer?.invalidate()
    watchTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { timer in
      applyAttempts += 1
      applyPendingAPNSToken()
      if applyAttempts > 40 {
        timer.invalidate()
        watchTimer = nil
      }
    }
    if let watchTimer {
      RunLoop.main.add(watchTimer, forMode: .common)
    }
  }

  private static func scheduleRetry() {
    applyAttempts += 1
    guard applyAttempts <= 20 else { return }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
      applyPendingAPNSToken()
    }
  }

  /// `development` for `flutter run` / Xcode; `production` for App Store / TestFlight.
  private static func apsEnvironment() -> String {
    guard
      let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
      let data = try? Data(contentsOf: url),
      let text = String(data: data, encoding: .ascii),
      let match = text.range(of: "aps-environment</key>\\s*<string>(\\w+)</string>", options: .regularExpression)
    else {
      return "development"
    }
    let blob = String(text[match])
    if blob.contains("production") { return "production" }
    return "development"
  }

  private static func string(_ value: Any?) -> String? {
    guard let s = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          !s.isEmpty else {
      return nil
    }
    return s
  }
}
