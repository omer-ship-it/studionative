import SwiftUI
import StripeApplePay
import GoogleMaps
import FBSDKCoreKit
import AppTrackingTransparency
import UIKit

@main
struct Studio_NativeApp: App {
    @StateObject private var appState = AppState()
    @State private var isAssetsLoaded = false
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UserDefaults.standard.set("", forKey: "addStamp")

        // --- SDKs that are safe pre-consent ---
        GMSServices.provideAPIKey("AIzaSyCNbwhI81iZFjR43M0TQpYF74cY2QK_VL0")
        StripeAPI.defaultPublishableKey = "pk_live_51H5URzFZIwZSNufssK4R7BjLhpqxHVcfmEZVH8Tg74MAHMA20RfkYhIfbwFjDWJ55KzHWkOhEcqVWhIO2VShjOcU00Tslmi1XT"

        // --- Global UI setup ---
        let fontName = "Inter"
        UILabel.appearance().font = UIFont(name: fontName, size: 17)
        UIButton.appearance().titleLabel?.font = UIFont(name: fontName, size: 17)
        UITextView.appearance().font = UIFont(name: fontName, size: 17)

        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = .white
        appearance.shadowColor = .clear
        appearance.shadowImage = UIImage()
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        if #available(iOS 15.0, *) {
            UINavigationBar.appearance().compactAppearance = appearance
        }
        UIBarButtonItem.appearance().setBackButtonTitlePositionAdjustment(
            UIOffset(horizontal: -1000, vertical: 0),
            for: .default
        )

        let normalFont = UIFont(name: fontName, size: 16) ?? UIFont.systemFont(ofSize: 16)
        let normalAttrs: [NSAttributedString.Key: Any] = [
            .font: normalFont,
            .foregroundColor: UIColor.black
        ]

        var selectedFont = normalFont
        if let descriptor = normalFont.fontDescriptor.withSymbolicTraits(.traitBold) {
            selectedFont = UIFont(descriptor: descriptor, size: 16)
        }

        let selectedAttrs: [NSAttributedString.Key: Any] = [
            .font: selectedFont,
            .foregroundColor: UIColor.black
        ]

        UISegmentedControl.appearance().setTitleTextAttributes(normalAttrs, for: .normal)
        UISegmentedControl.appearance().setTitleTextAttributes(selectedAttrs, for: .selected)
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                ZStack {
                    if isAssetsLoaded {
                        contentView
                            .environmentObject(appState)
                    } else {
                        if let splashConfig = appState.dynamicSplashConfig {
                            DynamicSplashView(config: splashConfig)
                        } else {
                            EmptyView()
                        }
                    }
                }
            }
            .onAppear {
                // Load assets/splash first so a visible UI exists before ATT prompt
                appState.fetchAndSaveAssets() { hasDynamicSplash in
                    if hasDynamicSplash {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                            isAssetsLoaded = true
                        }
                    } else {
                        isAssetsLoaded = true
                    }
                }
                // Request ATT shortly after UI is visible (first launch only)
                Task { await requestTrackingIfNeeded() }
            }
            .accentColor(.primary)

            // Universal Links (https://yourdomain/…)
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                guard let url = activity.webpageURL else { return }
                handleDeepLink(url: url)
            }

            // Custom URL schemes (yourapp://…)
            .onOpenURL { handleDeepLink(url: $0) }
        }
        // Foreground activation: gate any tracking behind consent
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }

            // 1) Ensure prompt is shown once if needed
            Task { await requestTrackingIfNeeded() }

            // 2) Initialize tracking SDKs only after user authorized tracking
            initializeTrackingSDKsIfAllowed()
        }
    }

    // MARK: - Views

    @ViewBuilder
    private var contentView: some View {
        // keep your current logic
       // ShopView(appState: appState)
      //  ShopView(appState: appState )
        OrdersView()
    }

    // MARK: - ATT helpers & gated SDK init

    /// Returns true only if the user explicitly allowed tracking (iOS 14.5+).
    private func isTrackingAuthorized() -> Bool {
        if #available(iOS 14.5, *) {
            return ATTrackingManager.trackingAuthorizationStatus == .authorized
        } else {
            // Pre-14.5, ATT not enforced
            return true
        }
    }

    /// Requests ATT once per install, after at least one frame is on screen.
    @MainActor
    private func requestTrackingIfNeeded() async {
        guard #available(iOS 14.5, *) else { return }

        // If already determined (authorized/denied/restricted), do nothing.
        let status = ATTrackingManager.trackingAuthorizationStatus
        guard status == .notDetermined else { return }

        // Give iOS/iPadOS a brief moment after first UI so the sheet presents reliably.
        try? await Task.sleep(nanoseconds: 500_000_000)

        // Present system prompt
        ATTrackingManager.requestTrackingAuthorization { _ in
            // After the user makes a choice, we can try initializing gated SDKs.
            DispatchQueue.main.async {
                self.initializeTrackingSDKsIfAllowed()
            }
        }
    }

    /// Initialize any SDKs that could track *only after* consent.
    private func initializeTrackingSDKsIfAllowed() {
        guard isTrackingAuthorized() else { return }

        // IMPORTANT:
        // In Info.plist set FacebookAutoInitEnabled = false
        // so the SDK does not initialize before consent.
        // Initialize *now*, after authorization:
        ApplicationDelegate.shared.initializeSDK()

        // Log FB App Events activation only after consent
        AppEvents.shared.logEvent(AppEvents.Name("fb_mobile_activate_app"))

        // If you use other attribution/ads SDKs (Adjust, AppsFlyer, etc.),
        // call their init/start here AFTER checking isTrackingAuthorized().
    }

    // MARK: - Deep Link handling

    private let lastStampSentAtKey = "lastStampSentAt"

    private func handleDeepLink(url: URL) {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return }

        let query: [String:String] = Dictionary(
            uniqueKeysWithValues: comps.queryItems?.compactMap {
                guard let v = $0.value else { return nil }
                return ($0.name, v)
            } ?? []
        )

        // cid → userId + hide login
        if let uid = query["cid"] {
            UserDefaults.standard.set(uid, forKey: "cid")
            userId = uid
            appState.showLogin = false
        }

        // name → uName + greeting
        if let name = query["name"] {
            UserDefaults.standard.set(name, forKey: "uName")
            appState.userName = name
        }

        // email → uEmail
        if let email = query["email"] {
            UserDefaults.standard.set(email, forKey: "uEmail")
        }

        // plus → “plus” flag + greeting sheet
        if let plus = query["plus"] {
            sendLogMessage(message: "user \(userId) \(appState.userName) clicked on Beigel Bake Plus")
            UserDefaults.standard.set(plus, forKey: "plus")
            if plus == "1" {
                appState.showGreetingSheet = true
            }
        }

        // addStamp → loyalty bump + optional sheet + throttled HTTP call
        if query["addStamp"] == "1" {
            sendLogMessage(message: "user \(userId) \(appState.userName) tapped add stamp")
            appState.showLoyaltySheet = true

            let now = Date()
            let last = UserDefaults.standard.object(forKey: lastStampSentAtKey) as? Date ?? .distantPast
            guard now.timeIntervalSince(last) > 60 else { return }
            UserDefaults.standard.set(now, forKey: lastStampSentAtKey)
            UserDefaults.standard.set("1", forKey: "addStamp")

            if !userId.isEmpty,
               let url = URL(string: "https://minitel.co.uk/https/request.aspx?command=addStamp&cid=\(userId)") {
                URLSession.shared.dataTask(with: url).resume()
            }
        }
    }
}
