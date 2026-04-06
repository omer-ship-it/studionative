import Foundation
import PassKit
import CoreLocation
import Combine

class CheckoutViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var isScheduleLaterSelected = false
    @Published var selectedDate = initializeSelectedDate()
    @Published var selectedTime = initializeSelectedTime()
    @Published var freeDelivery: Bool = (shopId == "23") ? false : true
    @Published var shopModel: ShopModel
    @Published var adminModel: AdminModel
    @Published var selectedLanguage: String = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
    @Published var selectedOption: DeliveryOption = {
        let raw = UserDefaults.standard.string(forKey: "selectedOption")
        return raw.flatMap(DeliveryOption.init(rawValue:)) ?? .delivery
    }() {
        didSet {
            UserDefaults.standard.set(selectedOption.rawValue, forKey: "selectedOption")
            recalculateTotals()
            prepareApplePayIfNeeded()
        }
    }
    @Published var freeAbove = 0.0
    @Published var total = 0.0
    @Published var distance = 0.0
    @Published var zone = 0
    @Published var defaultAddress: Address?
    @Published var showingAddressesSheet = false
    @Published var navigateToTracker = false
    @Published var showingCard = false
    @Published var showingVoucher = false
    @Published var showingCardsSheet = false
    @Published var isDawnDelivery: Bool = false
    @Published var optionalShowingDeliveryAddressFullScreen: Bool? = nil
    var showingDeliveryAddressFullScreen: Bool {
        get { optionalShowingDeliveryAddressFullScreen ?? false }
        set { optionalShowingDeliveryAddressFullScreen = newValue }
    }
    @Published var showTimeSheet = false
    @Published var showingLoginSheet = false
    @Published var isImageLargeItemViewClicked = false
    @Published var isLoggedIn = false
    @Published var showingBasketSheet = false
    @Published var showOrderView = false
    @Published var stripe: UIViewController?
    @Published var sheetHeight: CGFloat = 200
    @Published var cards: [Payment] = []
    @Published var selectedPaymentMethod: Payment? = nil
    @Published var voucherValue: Double = UserDefaults.standard.double(forKey: "voucherValue")
    @Published var isPercentageVoucher: Bool = UserDefaults.standard.bool(forKey: "isPercentageVoucher")
    @Published var profileImageURL: URL? = nil
    @Published var orderId = UserDefaults.standard.string(forKey: "oid")
    @Published var selectedCourierId = ""
    @Published var currentOrder = Order()
    @Published var addresses: [Address] = []
    @Published var showAlert = false
    @Published var alertMessage = ""
    @Published var isLoading = false
    @Published var stars: Int = 0
    @Published var showApplePayButton = true
    @Published var showCheck = false

    // Additional Helpers
    private var isRequestInProgress = false
    private var cancellables = Set<AnyCancellable>()
    var loginManager: LoginManager
    var minitel: Bool
    
    

    // MARK: - Computed

    /// Returns true if the driver has been allocated (status==2).
    var isDriverAllocated: Bool {
        currentOrder.status == 2
    }

    /// Estimated date object for the final "displayText" used for scheduling.
    var estimatedDeliveryDate: Date? {
        let etaString = determineDeliveryTime()
        return parseDate(from: etaString)
    }

    /// Display text for scheduling/pickup times or store closings.
    var trackerText: String {
        if isDawnDelivery && selectedOption == .delivery {
            let calendar = Calendar.current
            let df = DateFormatter()
            df.dateFormat = "E dd/MM"

            if calendar.isDateInTomorrow(selectedDate) {
                return "Tomorrow before 6:00"
            }

            return "\(df.string(from: selectedDate)) before 6:00"
        }

        guard let eta = estimatedDeliveryDate else { return displayText }

        if Date() > eta && !isDriverAllocated {
            return "We’re still searching for a driver. Thanks for your patience!"
        }

        return displayText
    }

    /// Computed discount from isPercentageVoucher and voucherValue.
    var discount: Double {
        let subtotal = shopModel.subtotal
        if UserDefaults.standard.string(forKey: "plus") == "1" {
            return subtotal * 0.10
        }
        return isPercentageVoucher
            ? subtotal * voucherValue
            : voucherValue
    }

    /// Filter how many items in basket are non-zero.
    var filteredBasketCount: Int {
        shopModel.basket.filter { $0.amount > 0 }.count
    }

    /// Delivery fee or 0 if pickup. Possibly includes free threshold logic.
    var deliveryFee: Double {
        if shopId == "47" {
            return 5
        }

        guard let _ = defaultAddress else { return 0 }
        if defaultAddress?.postcode.uppercased() == "W9 1EH" {
            return 0
        }

        if UserDefaults.standard.string(forKey: "plus") == "1",
           shopModel.subtotal >= 20 {
            return 0
        }

        if minitel {
            return shopModel.subtotal >= 25 ? 0 : 3
        }

        var fee = mopedPriceForZone(fromDistance: distance)

        if freeDelivery {
            let netSubtotal = shopModel.subtotal - discount
            if netSubtotal > 0 {
                fee -= netSubtotal * 0.2
            }
        }

        fee -= shopModel.deliveryDiscount

        if selectedOption == .pickup { fee = 0 }

        return max(fee, 0)
    }
    /// Shows how many items to pay for if Apple Pay is used.
    var isApplePayDefault: Bool {
        selectedPaymentMethod == nil || selectedPaymentMethod?.id == "applePay" || cards.isEmpty
    }

    /// The main text describing scheduling, store hours, etc.
    var displayText: String {
        // [1] If there's a stored "scheduledDateTime" still valid, return it
        let expirationTimestamp = UserDefaults.standard.double(forKey: "scheduleExpirationTimestamp")
        let currentTimestamp = Date().timeIntervalSince1970
        
        if currentTimestamp < expirationTimestamp,
           let scheduledDateTime = UserDefaults.standard.string(forKey: "scheduledDateTime") {
            return scheduledDateTime
        }
        
        // [2] If user explicitly selected "schedule" mode
        if isScheduleLaterSelected {
            return formattedDate(selectedDate, time: selectedTime)
        }
        
        // [3] If store is open
        if isStoreOpenNow() {
            let timeBuffer = UserDefaults.standard.integer(forKey: "timeBuffer")
            let baseDeliveryTime = (minitel ? 20 : 20)
            let deliveryTimeMin = baseDeliveryTime + (zone * 10) + timeBuffer
            let deliveryTimeMax = deliveryTimeMin + 10

            if selectedOption == .delivery {
                // Delivery text is the same in both the App Clip and the full app
                return "Within \(deliveryTimeMin)-\(deliveryTimeMax) min"
            } else {
                // Collection or Dine-in text
                #if APPCLIP
                return "Ready in 15–20 minutes"
                #else
                return "Collection in \(15)-\(20) min"
                #endif
            }
        }
        // [4] If store is closed => parse "hours" to find next open time
        if let hoursString = UserDefaults.standard.string(forKey: "hours") {
            let nextOpen = findNextOpenTime(hoursString)
            if let nextOpen = nextOpen {
                return nextOpen
            }
        }
        // [fallback]
        return "Closed"
    }

    // MARK: - Init
    init(shopModel: ShopModel, adminModel: AdminModel) {
        self.shopModel = shopModel
        self.adminModel = adminModel
        self.loginManager = LoginManager(shopModel: shopModel)
        self.minitel = (getMinitel() == "1")
        if UserDefaults.standard.string(forKey: "plus") == "1" {
               isPercentageVoucher = true
               voucherValue = 0.10
           }
        
        shopModel.$isLoggedIn
            .receive(on: DispatchQueue.main)
            .assign(to: \.isLoggedIn, on: self)
            .store(in: &cancellables)
    }

    // MARK: - Lifecycle
    func onAppear() {
        stripe = Stripe()
        fetchCheckoutData(for: userId)
    }
    
    static func isShopClosedForToday() -> Bool {
        guard let closedDate = UserDefaults.standard.string(forKey: "shopClosedDate"),
              !closedDate.isEmpty
        else {
            return false
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let todayString = formatter.string(from: Date())
        return (closedDate == todayString)
    }

    
    static func initializeSelectedDate() -> Date {
        let now = Date()

        // If Dawn Delivery is active, skip today
        let isDawn = UserDefaults.standard.bool(forKey: "isDawnDelivery") // or another reliable source
        if isDawn {
            return Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        }

        // If today is closed
        if isShopClosedForToday() {
            return Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        }

        let currentHour = Calendar.current.component(.hour, from: now)
        if currentHour > 18 {
            return Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        }

        return now
    }

    static func initializeSelectedTime() -> Date {
        let currentDate = Date()
        let currentHour = Calendar.current.component(.hour, from: currentDate)
        let currentMinute = Calendar.current.component(.minute, from: currentDate)
        let additionalHour = (currentMinute > 0 ? 1 : 0)
        let finalHour = (currentHour + additionalHour + 1) % 24
        return Calendar.current.date(bySettingHour: finalHour, minute: 0, second: 0, of: currentDate)!
    }

    // MARK: - Payment/Checkout
    func prepareApplePayIfNeeded() {
        guard let stripeVC = self.stripe as? Stripe else { return }
        let netTotal = shopModel.subtotal + deliveryFee - discount
        let shopName = getShopName()
        let customerName = UserDefaults.standard.string(forKey: "uName") ?? "Hello"
        let oid = orderId ?? ""
        
        stripeVC.getPi(amount: netTotal,
                       shopName: shopName,
                       orderId: oid,
                       customerName: customerName) { clientSecret in
            guard let clientSecret = clientSecret else {
                print("❌ Failed to fetch PI")
                return
            }

            print("✅ Got client secret:", clientSecret)
            // Present Apple Pay here
        }
    }
    
    func sendChargeCardRequestAndCompleteOrder(orderId: String) {
        guard let url = URL(string: "https://minitel.co.uk/https/stripe?action=chargeCard&orderId=\(orderId)&total=\(String(format: "%.2f", shopModel.subtotal + deliveryFee - discount))")
        else {
            alertMessage = "Invalid URL."
            showAlert = true
            return
        }
        
        isLoading = true
        URLSession.shared.dataTask(with: url) { data, _, error in
            DispatchQueue.main.async {
                self.isLoading = false
                if let error = error {
                    self.alertMessage = "Request failed: \(error.localizedDescription)"
                    self.showAlert = true
                    return
                }
                guard let data = data, let responseString = String(data: data, encoding: .utf8) else {
                    self.alertMessage = "Invalid server response."
                    self.showAlert = true
                    return
                }
                let parts = responseString.components(separatedBy: "|")
                if responseString.lowercased().contains("suc") {
                    self.showApplePayButton = false
                    self.isLoading = true
                    self.sendCompleteOrderRequest()
                } else {
                    self.alertMessage = parts.count > 1
                        ? parts[1].replacingOccurrences(of: "£#39;", with: "'")
                        : "An error occurred. Please try again."
                    self.showAlert = true
                }
            }
        }.resume()
    }
    func parseDeliveryDate(from text: String) -> Date? {
        let lowercasedText = text.lowercased()
        let calendar = Calendar(identifier: .gregorian)
        
        // 1) "within" or "collection date now" => current date/time in UTC
        if lowercasedText.contains("within") {
            // Try to extract "40-50" from "Within 40-50 min"
            let pattern = #"within\s+(\d+)-(\d+)\s+min"#
            if let match = matchRegex(pattern: pattern, in: lowercasedText) {
                do {
                    let regex = try NSRegularExpression(pattern: pattern, options: .caseInsensitive)
                    let range = NSRange(match.startIndex..<match.endIndex, in: lowercasedText)
                    if let result = regex.firstMatch(in: lowercasedText, options: [], range: range) {
                        
                        // Capture the first number (e.g. "40" in "40-50")
                        if let firstNumberRange = Range(result.range(at: 1), in: lowercasedText) {
                            let firstNumberString = String(lowercasedText[firstNumberRange])
                            
                            if let firstNumber = Int(firstNumberString) {
                                
                                // 1) Get the local components (year, month, day, hour, minute)
                                let now = Date()
                                let calendar = Calendar.current
                                var comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second],
                                                                    from: now)
                                
                                // 2) Add 'firstNumber' minutes to the local minute
                                comps.minute = (comps.minute ?? 0) + firstNumber
                                
                                // 3) Force these components to be interpreted as UTC
                                //    so the raw Date has the same hour as local.
                                comps.timeZone = TimeZone(secondsFromGMT: 0)
                                
                                // 4) Create the Date from these UTC-forced components
                                return calendar.date(from: comps)
                            }
                        }
                    }
                } catch {
                    print("Regex creation error: \(error)")
                }
            } else {
                // If "within" is found but not in "NN-NN" format, fallback:
                return Date()
            }
        }
        if lowercasedText.contains("collection in")  {
                // Return now + 15 minutes (in local time, which for a UK user is UK time)
                return Calendar.current.date(byAdding: .minute, value: 0, to: Date())
            }
            
        
        // 2) "today at 12:30"
        if lowercasedText.hasPrefix("today"),
           let timeString = extractTime(text) {
            let (year, month, day) = currentLocalYMD()  // or you could do all UTC logic
            return buildDateUTC(year: year, month: month, day: day, timeString: timeString)
        }
        
        // 3) "tomorrow at 12:30"
        if lowercasedText.hasPrefix("tomorrow"),
           let timeString = extractTime(text) {
            let (year, month, day) = currentLocalYMDPlus(days: 1)
            return buildDateUTC(year: year, month: month, day: day, timeString: timeString)
        }
        
        // 4) "Thu 26/07 at 12:30"
        if let dayMonthMatch = matchRegex(pattern: #"(\d{1,2}\/\d{1,2})"#, in: text),
           let timeString = extractTime(text) {
            
            let components = dayMonthMatch.split(separator: "/")
            if components.count == 2,
               let day = Int(components[0]),
               let month = Int(components[1]) {
                
                let year = Calendar.current.component(.year, from: Date())
                return buildDateUTC(year: year, month: month, day: day, timeString: timeString)
            }
        }
        
        return nil
    }

    // MARK: - Helpers

    /// Force "now" as UTC
    private func nowUTC() -> Date {
        // If you literally want "now" pinned to UTC midnight offset,
        // you can also do `Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))`
        // but typically just `Date()` is fine. It’s still an absolute moment in time.
        return Date()
    }

    /// Extract the substring that looks like HH:mm from the text.
    private func extractTime(_ text: String) -> String? {
        return matchRegex(pattern: #"\b(\d{1,2}:\d{2})\b"#, in: text)
    }

    /// Build a UTC date from explicit year/month/day + HH:mm string
    private func buildDateUTC(year: Int, month: Int, day: Int, timeString: String) -> Date? {
        // Parse the HH:mm portion
        let timeParts = timeString.split(separator: ":")
        guard
            timeParts.count == 2,
            let hour = Int(timeParts[0]),
            let minute = Int(timeParts[1])
        else {
            return nil
        }
        
        // Construct date components in UTC
        var dateComponents = DateComponents()
        dateComponents.calendar = Calendar(identifier: .gregorian)
        dateComponents.timeZone = TimeZone(secondsFromGMT: 0) // Force UTC
        dateComponents.year = year
        dateComponents.month = month
        dateComponents.day = day
        dateComponents.hour = hour
        dateComponents.minute = minute
        
        return dateComponents.date  // This will be a Date at exactly YYYY-MM-DD HH:mm UTC
    }

    /// Get the current local (year, month, day)
    private func currentLocalYMD() -> (Int, Int, Int) {
        let calendar = Calendar.current
        let now = Date()
        let year = calendar.component(.year, from: now)
        let month = calendar.component(.month, from: now)
        let day = calendar.component(.day, from: now)
        return (year, month, day)
    }

    /// Get current local (year, month, day) plus some offset in days
    private func currentLocalYMDPlus(days: Int) -> (Int, Int, Int) {
        let calendar = Calendar.current
        if let future = calendar.date(byAdding: .day, value: days, to: Date()) {
            let year = calendar.component(.year, from: future)
            let month = calendar.component(.month, from: future)
            let day = calendar.component(.day, from: future)
            return (year, month, day)
        }
        return currentLocalYMD()
    }

    /// Returns the first regex match if found, otherwise nil.
    private func matchRegex(pattern: String, in text: String) -> String? {
        do {
            let regex = try NSRegularExpression(pattern: pattern)
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            if let match = regex.firstMatch(in: text, options: [], range: range),
               let matchRange = Range(match.range, in: text) {
                return String(text[matchRange])
            }
        } catch {
            print("Invalid regex: \(error)")
        }
        return nil
    }
      
      /// Returns the first regex match if found, otherwise `nil`.
     
    func sendCompleteOrderRequest() {
        isRequestInProgress = true
        isLoading = true
        sendLogMessage(message: "Complete Order for \(displayText) (iOS)!")

        let rawName  = (UserDefaults.standard.string(forKey: "uName")  ?? "").addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let rawEmail = (UserDefaults.standard.string(forKey: "uEmail") ?? "").addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let comment  = "\(UserDefaults.standard.string(forKey: "comment") ?? "") " +
                       "\(UserDefaults.standard.string(forKey: "uPhone")   ?? "")"

        let schedule = !(displayText.contains("Within") || displayText.contains("Collection"))
        let deliveryTimeString = determineDeliveryTime()
        
        guard let  deliveryTime = parseDeliveryDate(from: displayText) else {
            isRequestInProgress = false
            isLoading = false
            return
        }
       
        let pickupTime = Calendar.current.date(byAdding: .minute, value: -(40 + 10 * zone), to: deliveryTime) ?? deliveryTime
        let formattedDeliveryFee = String(format: "%.2f", deliveryFee)
        let rawStars = shopModel.subtotal + deliveryFee - discount
        let safeStars = rawStars.isFinite ? Int(ceil(max(rawStars, 0))) : 0
        let name = rawName
        let email = rawEmail

        let pickup = (selectedOption == .pickup ? "1" : "0")
        let completeURLString = """
            https://minitel.co.uk/https/request?command=completeOrder\
            &orderId=\(orderId ?? "")\
            &pickupTime=\(formatTime(pickupTime))\
            &deliveryTime=\(formatTime(deliveryTime))\
            &addressId=\
            &delivery=\(formattedDeliveryFee)\
            &shop=\(shopId)\
            &total=\
            &pickup=\(pickup)\
            &schedule=\(schedule)\
            &timeTitle=\
            &nd=0\
            &discount=\(Double(discount))\
            &minitel=\(minitel)\
            &stars=\(safeStars)\
            &name=\(name)\
            &email=\(email)\
            &cid=\(userId)\
            &comment=\(comment)
            """
        
        guard let finalUrl = URL(string: completeURLString) else {
            handleFatalError()
            return
        }
        
        print(finalUrl)
        let handleSuccess: (String)->Void = { responseStr in
            self.isRequestInProgress = false
            if responseStr.contains("Ok") {
                UserDefaults.standard.set(true, forKey: "placedOrder")
                let responseArray = responseStr.split(separator: "|")
                if responseArray.count > 1 {
                    UserDefaults.standard.set("", forKey: "oid")
                }
                self.showCheck = true
                self.showApplePayButton = false
               
            } else {
                self.handleFatalError()
            }
        }
        
        func handleFatalError() {
            self.isRequestInProgress = false
            self.isLoading = false
            guard let oid = self.orderId else { return }
            let logUrlString = "https://minitel.co.uk/utilities/whatsapp.aspx?type=log&group=MinitelLog&message=FATAL ERROR in complete order \(oid)"
            if let logUrl = URL(string: logUrlString) {
                URLSession.shared.dataTask(with: logUrl).resume()
            }
            self.navigateToOrderView(order: self.currentOrder)
        }
        
        func attemptRequest(retries: Int) {
            var request = URLRequest(url: finalUrl)
            request.httpMethod = "GET"
            request.timeoutInterval = 60
            URLSession.shared.dataTask(with: request) { data, response, error in
                if let _ = error {
                    if retries > 0 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            attemptRequest(retries: retries - 1)
                        }
                    } else {
                        handleFatalError()
                    }
                    return
                }
                guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200,
                      let data = data, let responseStr = String(data: data, encoding: .utf8)
                else {
                    if retries > 0 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            attemptRequest(retries: retries - 1)
                        }
                    } else {
                        handleFatalError()
                    }
                    return
                }
                DispatchQueue.main.async {
                    handleSuccess(responseStr)
                }
            }.resume()
        }
        
        shopModel.isBasketInitialized = false
        UserDefaults.standard.removeObject(forKey: "voucher")
        isLoading = true
        updateCurrentOrder()
        attemptRequest(retries: 3)
    }

    // MARK: - Shared

    func determineDeliveryTime() -> String {
        let isScheduled = !(displayText.contains("Within") || displayText.contains("Collection"))
        if isScheduleLaterSelected {
            return formattedDateDelivery(selectedDate, time: selectedTime)
        }
        return calculateDeliveryTime(forZone: zone)
    }

    func updateCurrentOrder() {
        currentOrder = Order(
            orderId: orderId ?? "",
            postcode: defaultAddress?.postcode ?? "",
            address: "\(defaultAddress?.street ?? "") \(defaultAddress?.building ?? "")",
            deliveryTime: determineDeliveryTime(),
            status: 1,
            phone: "",
            icon: "",
            pickupImageUrl: "",
            deliveryImageUrl: "",
            allocatedTime: "",
            pickupETA: "",
            lifecycle: "",
            deliveryFee: deliveryFee,
            pickup: (selectedOption == .pickup ? "1" : "0"),
            discount: discount
        )
    }

    func parseDate(from string: String) -> Date? {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        df.timeZone = TimeZone(secondsFromGMT: 0)
        return df.date(from: string)
    }

    func navigateToOrderView(order: Order) {
        adminModel.selectedOrder = order
        currentOrder = order
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.showOrderView = true
            self.isLoading = false
        }
    }

    func recalculateTotals() {
        let priceMultiplier = UserDefaults.standard.double(forKey: "pricePercentage")
        let rawSubtotal = shopModel.subtotal * priceMultiplier
        let final = rawSubtotal + deliveryFee - discount
        total = max(0, final)
    }

    func checkDeliveryRangeForDefaultAddress() {
        guard let defAddress = addresses.first(where: { $0.isDefault }) else {
            distance = 0; zone = 0; freeAbove = 0; return
        }
        if defAddress.lat == 0 || defAddress.lng == 0 {
            distance = 0; zone = 0; freeAbove = 0; return
        }
        if UserDefaults.standard.string(forKey: "plus") == "1" {
              freeAbove = 20
          }
        let shopLoc = CLLocation(latitude: getLat(), longitude: getLng())
        let addrLoc = CLLocation(latitude: defAddress.lat, longitude: defAddress.lng)
        distance = addrLoc.distance(from: shopLoc) / 1609.34
        zone = max(Int(distance.rounded(.down)), 0)
        let fee = mopedPriceForZone(fromDistance: distance)
        freeAbove = fee / 0.2
        defaultAddress = defAddress
        prepareApplePayIfNeeded()
    }

    func fetchCheckoutData(for customerId: String) {
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=getCheckoutData&customerId=\(userId)") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        URLSession.shared.dataTask(with: req) { [weak self] data, _, error in
            guard let self = self, let data = data, error == nil else { return }
            if let results = String(data: data, encoding: .utf8) {
                self.parseCheckoutData(results)
            }
        }.resume()
    }

    private func parseCheckoutData(_ results: String) {
        let sections = results.split(separator: "@", omittingEmptySubsequences: false)
        print("Sections from response:", sections)

        guard sections.count >= 2 else { return }
        let addressesSection = sections[1]
        let addressRows = addressesSection.split(separator: "$", omittingEmptySubsequences: false)
        var parsedAddresses: [Address] = []
        
        for row in addressRows {
            let parts = row.split(separator: "|").map(String.init)
            guard parts.count >= 6 else { continue }
            let addressId = Int(parts[0])
            let street = parts[1]
            let postcode = parts[2]
            let lat = Double(parts[3]) ?? 0.0
            let lng = Double(parts[4]) ?? 0.0
            let isDef = parts[5] == "2"
            let addr = Address(
                addressId: addressId,
                street: street,
                building: "",
                postcode: postcode,
                name: "Guest",
                phone: "",
                email: "",
                isDefault: isDef,
                lat: lat,
                lng: lng
            )
            parsedAddresses.append(addr)
        }

        var parsedPayments: [Payment] = []
        let paymentRows = sections[2].split(separator: "$", omittingEmptySubsequences: false)
        for row in paymentRows {
            let parts = row.split(separator: "|").map(String.init)
            guard parts.count >= 4 else { continue }
            let pid = parts[0]
            let last4 = parts[1]
            let cType = parts[2]
            let isDef = parts[3] == "2"
            let p = Payment(id: pid, brand: cType, last4: last4, isDefault: isDef)
            parsedPayments.append(p)
            if isDef { setDefaultCard(p) }
        }

        DispatchQueue.main.async {
            if let encAddr = try? JSONEncoder().encode(parsedAddresses) {
                UserDefaults.standard.set(encAddr, forKey: "guestAddresses")
            }
            if let encPay = try? JSONEncoder().encode(parsedPayments) {
                UserDefaults.standard.set(encPay, forKey: "guestPayments")
            }
            self.addresses = parsedAddresses
            self.cards = parsedPayments
            if let firstAddr = self.addresses.first(where: { $0.isDefault }) {
                self.defaultAddress = firstAddr
            }
            if let defPay = self.cards.first(where: { $0.isDefault }) {
                self.setDefaultPayment(defPay)
            }
            self.checkDeliveryRangeForDefaultAddress()
        }
    }

    func setDefaultCard(_ newCard: Payment) {
        cards.indices.forEach { cards[$0].isDefault = false }
        if let idx = cards.firstIndex(where: { $0.id == newCard.id }) {
            cards[idx].isDefault = true
            selectedPaymentMethod = cards[idx]
        } else {
            selectedPaymentMethod = newCard
        }
    }

    func setDefaultPayment(_ payment: Payment) {
        cards.indices.forEach { cards[$0].isDefault = false }
        if let idx = cards.firstIndex(where: { $0.id == payment.id }) {
            cards[idx].isDefault = true
        }
    }

    func applyVoucherDiscount(value: Double, isPercentage: Bool) {
        voucherValue = value
        isPercentageVoucher = isPercentage
        UserDefaults.standard.set(value, forKey: "voucherValue")
        UserDefaults.standard.set(isPercentage, forKey: "isPercentageVoucher")
        recalculateTotals()
    }

    func mopedPriceForZone(fromDistance dist: Double) -> Double {
        if minitel { return 3 }
        let parts = priceDataArray[zone].split(separator: "-").compactMap(Double.init)
        return parts.count > 1 ? parts[1] : 0.0
    }

    var priceDataArray: [String] {
        priceDataString.split(separator: "|").map(String.init)
    }

    let priceDataString = """
    0-6.0-12.6-18.0|1-6.0-12.6-18.0|2-8.7-16.04-21.7|3-12.5-16.04-21.7|4-14.06-17.67-23.5|\
    5-17.12-22.01-28.3|6-21.28-26.08-32.8|7-22.39-26.08-32.8|8-24.36-29.6-36.7|\
    9-26.3-34.76-42.4|10-28.3-34.76-42.4|11-30.26-37.47-45.4|12-31.8-40.18-48.4|\
    13-33.34-43.46-51.88|14-34.88-44.73-53.22|15-36.41-47.46-56.1|16-37.95-48.38-57.06|\
    17-39.48-50.39-59.18|18-41.02-52.4-61.29|19-42.56-53.85-62.82|20-42.56-53.85-62.82
    """

    // MARK: - Helpers

    func isStoreOpenNow() -> Bool {
        let hoursStr = UserDefaults.standard.string(forKey: "hours") ?? ""
        let splitted = hoursStr.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        let openHours: [OpeningHours] = splitted.map { str in
            let comps = str.split(separator: "-").map(String.init)
            guard comps.count == 2 else {
                return OpeningHours(open:"00:00", close:"00:00")
            }
            return OpeningHours(open: comps[0], close: comps[1])
        }
        let calendar = Calendar.current
        let rawWeekday = calendar.component(.weekday, from: Date()) // Sunday=1
        let weekday = (rawWeekday + 5) % 7                          // Monday=0?
        guard weekday >= 0, weekday < openHours.count else { return false }
        
        let today = calendar.startOfDay(for: Date())
        let schedule = openHours[weekday]
        if schedule.isClosed { return false }
        
        let openTime = dateFrom(schedule.open, for: today)
        let closeTime = dateFrom(schedule.close, for: today)
        if openTime >= closeTime { return false }
        
        let now = Date()
        return now >= openTime && now < closeTime
    }

    private func dateFrom(_ hourString: String, for day: Date) -> Date {
        let parts = hourString.split(separator: ":").compactMap { Int($0) }
        let hour = parts.first ?? 0
        let minute = parts.count > 1 ? parts[1] : 0
        return Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private func findNextOpenTime(_ hoursString: String) -> String? {
        let dayStrings = hoursString.components(separatedBy: "|")
        let hoursArray: [OpeningHours] = dayStrings.map { segment in
            let parts = segment.components(separatedBy: "-")
            guard parts.count == 2 else { return OpeningHours(open: "00:00", close: "00:00") }
            return OpeningHours(open: parts[0], close: parts[1])
        }

        let cal = Calendar.current
        let now = Date()

        for i in 0..<7 {
            // compute which weekday we're looking at
            let sysDow   = cal.component(.weekday, from: now)      // Sun=1…Sat=7
            let monFirst = (sysDow + 5) % 7 + 1                    // Mon=1…Sun=7
            let todayIdx = monFirst - 1                            // Mon=0…Sun=6
            let dayIndex = (todayIdx + i) % 7
            guard dayIndex < hoursArray.count else { continue }

            let dayHours = hoursArray[dayIndex]
            if dayHours.isClosed { continue }

            // DST-safe date shift
            guard let baseDate = cal.date(byAdding: .day, value: i, to: now) else { continue }

            // parse into [Int]
            let compsOpen  = dayHours.open.split(separator: ":").compactMap { Int($0) }
            let compsClose = dayHours.close.split(separator: ":").compactMap { Int($0) }
            guard compsOpen.count == 2, compsClose.count == 2 else { continue }

            // build open/close dates
            guard
                let openT  = cal.date(bySettingHour: compsOpen[0],  minute: compsOpen[1],  second: 0, of: baseDate),
                let closeT = cal.date(bySettingHour: compsClose[0], minute: compsClose[1], second: 0, of: baseDate),
                openT < closeT
            else { continue }

            if i == 0 {
                // “today”
                if now < openT {
                    // We’re before opening time.
                    // But we also need to ensure at least 40 minutes from now.
                    let baseDeliveryTime = 40 // or your dynamic number
                    let earliestTime = now.addingTimeInterval(Double(baseDeliveryTime * 60))

                    // If the store opens at 12:30, but “now + 40 min” is 12:55,
                    // we want to push it to 12:55
                    let finalOpenTime = max(openT, earliestTime)

                    return formatNextOpenTime(finalOpenTime, prefix: "Today")
                }
                continue
            }
            if i == 1 {
                return formatNextOpenTime(openT, prefix: "Tomorrow")
            }
            let df = DateFormatter()
            df.dateFormat = "E dd/MM 'at' HH:mm"
            return df.string(from: openT)
        }

        return nil
    }

    private func formatNextOpenTime(_ date: Date, prefix: String) -> String {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return "\(prefix) at \(df.string(from: date))"
    }

    private func calculateDeliveryTime(forZone zone: Int) -> String {
        let addedTime = (minitel ? 31 : 51) + (10 * zone)
        guard let dt = Calendar.current.date(byAdding: .minute, value: addedTime, to: Date()) else {
            return ""
        }
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df.string(from: dt)
    }
    
    func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        // Interpret/store/print everything as UTC:
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return formatter.string(from: date)
    }
    
    func handleFatalError() {
        isRequestInProgress = false
        isLoading = false
        guard let orderId = orderId else { return }
        let logUrlString = "https://minitel.co.uk/utilities/whatsapp.aspx?type=log&group=MinitelLog&message=FATAL ERROR in complete order \(orderId)"
        if let logUrl = URL(string: logUrlString) {
            URLSession.shared.dataTask(with: logUrl).resume()
        }
        navigateToOrderView(order: currentOrder)
    }
    
    private func formattedDate(_ date: Date, time: Date) -> String {
        let calendar = Calendar.current
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"
        let timePart = timeFormatter.string(from: time)
        if calendar.isDateInToday(date) {
            return "Today at \(timePart)"
        } else if calendar.isDateInTomorrow(date) {
            return "Tomorrow at \(timePart)"
        } else {
            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "E dd/MM"
            let datePart = dateFormatter.string(from: date)
            return "\(datePart) at \(timePart)"
        }
    }
    
    func saveAddresses() {
        let sortedAddresses = addresses.sorted { $0.isDefault && !$1.isDefault }
        if let encoded = try? JSONEncoder().encode(sortedAddresses) {
            UserDefaults.standard.set(encoded, forKey: "SavedAddress")
        }
    }

    func setDefaultAddress(_ selectedAddress: Address?) {
        addresses.indices.forEach { addresses[$0].isDefault = false }
        if let selectedAddress = selectedAddress, let index = addresses.firstIndex(of: selectedAddress) {
            addresses[index].isDefault = true
            defaultAddress = addresses[index]
            if let customerId = UserDefaults.standard.string(forKey: "cid"),
               let addressId = selectedAddress.addressId {
                let urlString = "https://minitel.co.uk/https/request?command=updateDefaultAddress&customerId=\(customerId)&addressId=\(addressId)"
                if let url = URL(string: urlString) {
                    var request = URLRequest(url: url)
                    request.httpMethod = "GET"
                    URLSession.shared.dataTask(with: request).resume()
                }
            }
        } else {
            defaultAddress = nil
        }
    }

    var dynamicSheetHeight: CGFloat {
        CGFloat(addresses.count * 50 + 160)
    }


    func saveCards() {
        if let encoded = try? JSONEncoder().encode(cards) {
            UserDefaults.standard.set(encoded, forKey: "SavedCards")
        }
    }

    var dynamicCardSheetHeight: CGFloat {
        let baseHeight: CGFloat = 150
        let cardHeight: CGFloat = 60
        let totalCardHeight = CGFloat(cards.count) * cardHeight
        return baseHeight + totalCardHeight
    }

  
    var dynamicBasketHeight: CGFloat {
        CGFloat(shopModel.basket.filter { $0.amount > 0 }.count) * 100 + 100
    }

    
}

