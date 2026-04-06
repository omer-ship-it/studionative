import Foundation


class AppState: ObservableObject {
    @Published var rootView: RootView = .shop {
        didSet {
            UserDefaults.standard.set(rootView.rawValue, forKey: "AppRootView")
        }
    }
    @Published var isLaunchedViaLink = false
    @Published var isLoading = true
    @Published var shopId: String
    @Published var selectedCategory: String?
    @Published var selectedName: String?
    @Published var showGreetingSheet = false
    @Published var showLoyaltySheet = false
    @Published var showLogin = false
    @Published var stars = ""
    @Published var gold = true
    @Published var userName = ""
    @Published var brandFontName: String = "Caveat"
    @Published var dynamicSplashConfig: SplashConfig? = nil
    @Published var tableNumber: String? = nil

    
    init() {
        shopId = Bundle.main.object(forInfoDictionaryKey: "SHOP_ID") as? String ?? "0"
        UserDefaults.standard.removeObject(forKey: "addressSaved")
        UserDefaults.standard.removeObject(forKey: "isDarkMode")
        UserDefaults.standard.set("", forKey: "voucherValue")
        let defaults = UserDefaults.standard
        if let savedRaw = defaults.string(forKey: "AppRootView"),
           let savedRoot = RootView(rawValue: savedRaw) {
            rootView = savedRoot
        } else {
            rootView = .shop
            defaults.set(RootView.shop.rawValue, forKey: "AppRootView")
        }
    }
    
    func fetchAndSaveAssets(completion: @escaping (Bool) -> Void) {
        guard !shopId.isEmpty,
              let url = URL(string: "https://minitel.co.uk/https/request?command=getShopJson&id=\(shopId)") else {
            completion(false)
            return
        }
        URLSession.shared.dataTask(with: url) { data, _, error in
            var didFindSplash = false
            defer {
                DispatchQueue.main.async {
                    completion(didFindSplash)
                }
            }
            guard let data = data, error == nil else {
                return
            }
            do {
                if let jsonDict = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
                    let defaults = UserDefaults.standard
                    var parsedScreensConfig: String?
                    for (key, value) in jsonDict {
                        if key == "Customization",
                           let customizationStr = value as? String,
                           let customizationData = customizationStr.data(using: .utf8),
                           let customizationDict = try JSONSerialization.jsonObject(with: customizationData, options: []) as? [String: Any] {
                            for (customKey, customValue) in customizationDict {
                                switch customKey {
                                case "screensConfig":
                                    if let screenConfigStr = customValue as? String {
                                        parsedScreensConfig = screenConfigStr
                                        defaults.setValue(screenConfigStr, forKey: customKey)
                                    }
                                    
                                case "splashConfig":
                                    if let splashString = customValue as? String,
                                       let splashData = splashString.data(using: .utf8) {
                                        do {
                                            let decoded = try JSONDecoder().decode(SplashConfig.self, from: splashData)
                                            DispatchQueue.main.async {
                                                self.dynamicSplashConfig = decoded
                                            }
                                            didFindSplash = true
                                        } catch {}
                                    }
                                    
                                case "canvasTexts":
                                    // ⚠️ Handle both raw string or JSON array/object
                                    if let str = customValue as? String {
                                        defaults.setValue(str, forKey: "canvasTexts")
                                    } else if JSONSerialization.isValidJSONObject(customValue),
                                              let data = try? JSONSerialization.data(withJSONObject: customValue, options: []),
                                              let string = String(data: data, encoding: .utf8) {
                                        defaults.setValue(string, forKey: "canvasTexts")
                                    }
                                    
                                default:
                                    self.saveAnyValue(customValue, forKey: customKey, defaults: defaults)
                                }
                            }
                        } else {
                            self.saveAnyValue(value, forKey: key, defaults: defaults)
                        }
                    }
                    if let shopName = jsonDict["shopName"] as? String {
                        sendLogMessage(message: "opened the app \(shopName)")
                    }
                    DispatchQueue.main.async {
                        let hasLocalPreference = (defaults.string(forKey: "AppRootView") != nil)
                        // Suppose `parsedScreensConfig` is an optional String.
                        // 1) Lowercase parsedScreensConfig if available
                        if let config = parsedScreensConfig?.lowercased() {

                            // 2) Switch on config
                            switch config {
                            case "welcome":
                                self.rootView = .welcome
                            case "home":
                                self.rootView = .home
                            case "admin":
                                self.rootView = .admin
                            case "user":
                                self.rootView = .user
                            case "reports":
                                self.rootView = .reports
                            case "shop":
                                self.rootView = .shop

                            // 3) Only in default do we check local preference
                            default:
                                if let savedRaw = defaults.string(forKey: "AppRootView"),
                                   let savedRoot = RootView(rawValue: savedRaw) {
                                    // If local preference is saved, use it
                                    self.rootView = savedRoot
                                } else {
                                    // Otherwise default to .shop
                                    self.rootView = .shop
                                }
                            }
                        
                        } else if
                            // If we didn’t get a config, but do have a saved root in UserDefaults:
                            let savedRaw = defaults.string(forKey: "AppRootView"),
                            let savedRoot = RootView(rawValue: savedRaw)
                        {
                            self.rootView = savedRoot
                        } else {
                            // If neither config nor local preference exist, default to .shop:
                            self.rootView = .shop
                        }
                    }
                }
            } catch {}
        }.resume()
    }
    
    private func saveAnyValue(_ value: Any, forKey key: String, defaults: UserDefaults) {
        switch value {
        case is Bool, is Int, is Double, is Float,
             is String, is [Any], is [String: Any], is Data:
            defaults.setValue(value, forKey: key)
        default:
            defaults.setValue("\(value)", forKey: key)
        }
    }

    func handleLink(from url: URL) {
        isLaunchedViaLink = true
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return }
        let room = components.queryItems?.first(where: { $0.name == "room" })?.value
        let customerId = components.queryItems?.first(where: { $0.name == "cid" })?.value
        var shopIdVal = components.queryItems?.first(where: { $0.name == "shop" })?.value
        let trackerId = components.queryItems?.first(where: { $0.name == "id" })?.value
        let orderId = components.queryItems?.first(where: { $0.name == "orderid" })?.value
        if components.path.lowercased().contains("thehox") {
            shopIdVal = "9"
        }
        if components.path.lowercased().contains("dosmas") {
            shopIdVal = "8"
        }
        if let s = shopIdVal {
            DispatchQueue.main.async {
                self.shopId = s
            }
        }
        if let r = room {
            UserDefaults.standard.set(r, forKey: "room")
        }
        if components.path.contains("chat"), let cid = customerId, let s = shopIdVal {
        } else if components.path.contains("tracker"), let t = trackerId {
        } else if components.path.contains("admin"), let o = orderId {
        } else if components.path.lowercased().contains("thehox") {
        } else {
        }
    }
}
