import SwiftUI
import StripeApplePay
import GoogleMaps

@main
struct AngioloApp: App {
    @StateObject private var appState = AppState()
    @State private var isAssetsLoaded = false
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
   // @StateObject private var tracker = trackerNewModel()
    
    init() {
        UserDefaults.standard.set("", forKey: "addStamp")
        GMSServices.provideAPIKey("AIzaSyCNbwhI81iZFjR43M0TQpYF74cY2QK_VL0")
        StripeAPI.defaultPublishableKey = "pk_live_51H5URzFZIwZSNufssK4R7BjLhpqxHVcfmEZVH8Tg74MAHMA20RfkYhIfbwFjDWJ55KzHWkOhEcqVWhIO2VShjOcU00Tslmi1XT"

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
                appState.fetchAndSaveAssets() { hasDynamicSplash in
                    if hasDynamicSplash {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                            isAssetsLoaded = true
                        }
                    } else {
                        isAssetsLoaded = true
                    }
                }
            }
            .accentColor(.primary)
            .onOpenURL { handleDeepLink(url: $0) }
            
        }
    }

    @ViewBuilder
    private var contentView: some View {
        if 1 == 2{
            MainTabView()
          //  ContentView()
           
        /*
            TrackingView(tracker: tracker)
                .onAppear {
                    // Fetch data for a particular orderId (example: "12345")
                    tracker.fetchAnnotationsAndStatus(orderId: "2116141")
                    Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { _ in
                          tracker.fetchAnnotationsAndStatus(orderId: "2116141")
                      }
                }
             */
        }else{
            switch appState.rootView {
            case .home:
                ShopView(appState: appState)
            case .user:
                ShopView(appState: appState)
                    .onAppear {
                        UserDefaults.standard.set(false, forKey: "isBar")
                    }
            case .admin:
                Kitchen()
            case .reports, .shop:
                ShopView(appState: appState)
            case .welcome:
                ShopView(appState: appState)
            }
        }
    }

    private let lastStampSentAtKey = "lastStampSentAt"

    private func handleDeepLink(url: URL) {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: true) else {
            return
        }

        // Build a [String:String] out of whatever query items exist
        let query: [String:String] = Dictionary(
            uniqueKeysWithValues:
                comps.queryItems?.compactMap { item in
                    guard let value = item.value else { return nil }
                    return (item.name, value)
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
            sendLogMessage(message: "user \(userId) \( appState.userName) clicked on Beigel Bake Plus")
            UserDefaults.standard.set(plus, forKey: "plus")
            if plus == "1" {
                appState.showGreetingSheet = true
            }
        }

        // addStamp → loyalty bump + optional sheet + throttled HTTP call
        if query["addStamp"] == "1" {
            // flag for your UI
            sendLogMessage(message: "user \(userId) \( appState.userName) tapped add stamp")
            appState.showLoyaltySheet = true

            // throttle: only fire if it's been more than 60s
            let now = Date()
            let last = UserDefaults.standard.object(forKey: lastStampSentAtKey) as? Date ?? .distantPast
            guard now.timeIntervalSince(last) > 60 else { return }
            UserDefaults.standard.set(now, forKey: lastStampSentAtKey)
            UserDefaults.standard.set("1", forKey: "addStamp")
            // fire & forget using stored userId
            if !userId.isEmpty,
               let url = URL(string: "https://minitel.co.uk/https/request.aspx?command=addStamp&cid=\(userId)")
            {
                URLSession.shared.dataTask(with: url).resume()
            }
        }
    }
}

