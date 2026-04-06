import UIKit
import UserNotifications
import FBSDKCoreKit
import AppTrackingTransparency

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil
    ) -> Bool {
        // Boot Facebook SDK
        ApplicationDelegate.shared.application(application, didFinishLaunchingWithOptions: launchOptions)

        // Push notifications
        UNUserNotificationCenter.current().delegate = self
        requestPushAuthorizationThenRegister(for: application)

        // (Optional) Ask for ATT once (noop in App Clips)
        requestTrackingIfNeeded()

        return true
    }

    // MARK: - FB URL routing (Login/Share callbacks, etc.)
    func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey : Any] = [:]
    ) -> Bool {
        // Let FBSDK handle URLs it recognizes.
        // Your SwiftUI .onOpenURL/.onContinueUserActivity can still handle your own deep links.
        ApplicationDelegate.shared.application(app, open: url, options: options)
    }

    // MARK: - Activate app event (good analytics signal for FB)
    func applicationDidBecomeActive(_ application: UIApplication) {
        AppEvents.shared.logEvent(AppEvents.Name("fb_mobile_activate_app"))
    }

    // MARK: - APNs registration
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        print("Device Token: \(token)")
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Failed to register for notifications: \(error.localizedDescription)")
    }

    // MARK: - UNUserNotificationCenterDelegate
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }

    // MARK: - Helpers
    private func requestPushAuthorizationThenRegister(for application: UIApplication) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, err in
            if let err = err { print("Push auth error: \(err.localizedDescription)") }
            DispatchQueue.main.async {
                application.registerForRemoteNotifications()
            }
        }
    }

    private func requestTrackingIfNeeded() {
#if !APPCLIP
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        ATTrackingManager.requestTrackingAuthorization { _ in /* no-op */ }
#endif
    }
}



import AppTrackingTransparency

func requestTrackingIfNeeded() async {
#if !APPCLIP
    guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
    await withCheckedContinuation { cont in
        ATTrackingManager.requestTrackingAuthorization { _ in
            cont.resume()
        }
    }
#endif
}
