import SwiftUI
import Combine
import UserNotifications


class ShopModel: ObservableObject {
    @Published var weeklyBasket: [ScheduledProduct] = []
    @Published var showWeeklySheet: Bool = false
    @Published var products: [Product] = []
    @Published var basket: [Product] = []
    @Published var categories: [Category] = [Category(name: "All")]
    @Published var selectedCategoryId: UUID?
    @Published var isBasketInitialized = false
    @Published var lastOrder: Order?
    @Published var selectedCategory = ""
    @Published var profileImageURL: URL?
    @Published var showingLoyaltySheet = false
    @Published var isLoggedIn = false
    @Published var showOrderView = false
    @Published var showBeigelView = false
    @Published var showAdminView = false
    @Published var categorizedProducts: [String: [Product]] = [:]
    @Published var categoryOrder: [String] = []
    @Published var hearts: Int = 0
    @Published var lastCategory: String = ""
    @Published var headerHeight: CGFloat = 0
    @Published var showingBasketSheet = false
    @Published var loyaltyProducts: [Product] = []
    @Published var showLogin = false
    @Published var showLoginSheet = false
    @Published var showLoginView = false
    @Published var dynamicBasketHeight: CGFloat = 400
    @Published var isManualScroll = false
    @Published var productPositions: [UUID: CGFloat] = [:]
    @Published var isMyOrderActive = false
    @Published var weeklySubscriptions: [WeeklySubscription] = []

    func loadWeeklySubscriptions(for customerId: String) {
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=getSub&cid=\(customerId)") else { return }

        
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data,
                  let raw = String(data: data, encoding: .utf8) else { return }

            let trimmed = raw.trimmingCharacters(in: CharacterSet(charactersIn: "$"))

            let lines = trimmed.components(separatedBy: "$")

            let items = lines.compactMap { line -> WeeklySubscription? in
                let parts = line.components(separatedBy: "|")
                guard parts.count >= 5 else { return nil }

                let day = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                let name = parts[1]
                let productId = parts[2]
                let imageUrl = parts[4]
                let amountString = parts[3].trimmingCharacters(in: .whitespacesAndNewlines)
                let amount = Int(Double(amountString) ?? 0)

                return WeeklySubscription(
                    day: day,
                    name: name,
                    productId: productId,
                    imageUrl: imageUrl,
                    amount: amount
                )
            }

            DispatchQueue.main.async {
                self.weeklySubscriptions = items
            }
        }.resume()
    }
    private var cancellables = Set<AnyCancellable>()
    private let productsKey = "savedProducts"

    var subtotal: Double {
        let selectedOption = UserDefaults.standard.string(forKey: "selectedOption") ?? ""
        return basket.reduce(0) { result, product in
            let effectivePrice = (selectedOption == "Delivery")
                ? (product.price + (product.deliveryDiscount ?? 0.0))
                : product.price
            return result + (effectivePrice * Double(product.amount) * getPricePercentage())
        }
    }
    
    struct ScheduledProduct: Identifiable {
        let id = UUID()
        var base: Product
        var days: [String: Int]
    }
    
    func addToWeeklyBasket(product: Product, schedule: [String: Int]) {
        let scheduled = ScheduledProduct(base: product, days: schedule)
        weeklyBasket.removeAll(where: { $0.base.id == product.id }) // optional: replace if already added
        weeklyBasket.append(scheduled)
    }

    var finalAmount: Double = 0

    var deliveryDiscount: Double {
        basket.reduce(0) { partialSum, product in
            let discount = product.deliveryDiscount ?? 0.0
            return partialSum + (discount * Double(product.amount) * getPricePercentage())
        }
    }
    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            // Handle permission result
        }
    }

    
    init() {
        categories = []
        requestNotificationPermission()
    }

    func fetchProducts(oid: String?, shopId: String, uid: String) {
        let storedOrderId = UserDefaults.standard.string(forKey: "oid") ?? ""
        let storedUserId = UserDefaults.standard.string(forKey: "cid") ?? ""
        let resolvedOrderId = storedOrderId.isEmpty ? "" : storedOrderId
        
        let urlString = """
            https://minitel.co.uk/https/request?command=getProducts&orderid=\(resolvedOrderId)&shop=\(shopId)&userid=\(storedUserId)&minitel=\(minitel ? 1 : 0)
            """
        
        guard let url = URL(string:  urlString) else { return }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            guard
                let self = self,
                let data = data,
                let responseString = String(data: data, encoding: .utf8)
            else { return }

            DispatchQueue.main.async {
                self.showLogin = !responseString.contains("zzz")
                UserDefaults.standard.set(!responseString.contains("zzz"), forKey: "showLogin")
            }

            let productStrings = responseString.split(separator: "$").map(String.init)
            var categorizedProducts: [String: [Product]] = [:]
            var categoryOrder: [String] = []
            var products: [Product] = []

            let hasClaimedOffer = UserDefaults.standard.bool(forKey: "hasClaimedOffer")
            let hasPlacedOrder = UserDefaults.standard.bool(forKey: "placedOrder")

            for (index, productString) in productStrings.enumerated() {
                let components = productString.split(separator: "|", omittingEmptySubsequences: false).map(String.init)

                // For five-component row, store basic user/order details:
                if components.count == 5 {
                    DispatchQueue.main.async {
                        orderId = components[0]
                        userId = components[1]
                        
                        UserDefaults.standard.set(components[0], forKey: "oid")
                        if UserDefaults.standard.object(forKey: "cid") == nil {
                            UserDefaults.standard.set(components[1], forKey: "cid")
                        }
                        let parts = components[4]
                                .split(separator: "*", maxSplits: 1)
                                .map(String.init)
                        UserDefaults.standard.set(parts[0], forKey: "stamps")
                            guard parts.count == 2 else {
                                UserDefaults.standard.set("", forKey: "plus")
                                return }
                           
                            UserDefaults.standard.set(parts[1], forKey: "plus")
                    }
                }

                // For actual product details:
                if components.count >= 14 {
                    let amount = Int(components[8]) ?? 0
                    var price = (Double(components[2]) ?? 0.0) * getPricePercentage()
                    let category = components[11]

                    // Attempt to parse deliveryDiscount from components[19] if present
                    if components.count > 19 {
                        let rawCustString = components[19].replacingOccurrences(of: "&quot;", with: "\"")
                        if let jsonData = rawCustString.data(using: .utf8) {
                            do {
                                let selectedOption = UserDefaults.standard.string(forKey: "selectedOption") ?? ""
                                if let jsonObject = try JSONSerialization.jsonObject(with: jsonData, options: []) as? [String: Any],
                                   selectedOption == "Delivery",
                                   let discountValue = jsonObject["deliveryDiscount"] {
                                    if let doubleVal = discountValue as? Double {
                                        price += doubleVal
                                    } else if let stringVal = discountValue as? String, let doubleVal = Double(stringVal) {
                                        price += doubleVal
                                    }
                                }
                            } catch {
                                print("Error parsing 'cust' JSON: \(error)")
                            }
                        }
                    }

                    let product = Product(
                        id: Int(components[0]) ?? 0,
                        name: components[1],
                        description: components[3],
                        price: price,
                        imageURL: components[4],
                        status: Int(components[5]) ?? 0,
                        category: category,
                        options: self.parseOptions(components[13]),
                        amount: amount,
                        popular: components[15],
                        diet: components[16],
                        maxAmount: Int(components[17]) ?? 0,
                        oneTime: Int(components[18]) ?? 0
                    )

                    if product.id == 17067 && hasClaimedOffer {
                        continue
                    }

                    let selectedOption = UserDefaults.standard.string(forKey: "selectedOption") ?? ""
                    if selectedOption == "Delivery" && product.id == 17070 {
                        continue
                    }

                    if (product.oneTime ?? 0) > 0 && hasPlacedOrder {
                        continue
                    }

                    if categorizedProducts[category] != nil {
                        categorizedProducts[category]?.append(product)
                    } else {
                        categorizedProducts[category] = [product]
                        categoryOrder.append(category)
                    }
                    products.append(product)
                }

                if index == productStrings.count - 2 {
                    DispatchQueue.main.async {
                        UserDefaults.standard.set(productString, forKey: "hours")
                    }
                }
            }

            DispatchQueue.main.async {
                self.categorizedProducts = categorizedProducts
                self.categoryOrder = categoryOrder
                self.products = products
                self.initializeBasketIfNeeded(products: products, userId: storedUserId)
                self.saveProducts()
                self.setupCategories()
                self.fetchLastOrderAndUpdate()
            }
        }
        .resume()
    }

    var dynamicHeight: CGFloat {
        CGFloat(basket.filter { $0.amount > 0 }.count) * (shopId == "23" ? 120 : 100) + 140
    }

    
    
    private func parseOptions(_ optionsString: String) -> [Option] {
        optionsString
            .split(separator: "*", omittingEmptySubsequences: false)
            .compactMap { optionComponent in
                let parts = optionComponent
                    .split(separator: "@", omittingEmptySubsequences: false)
                    .map(String.init)
                
                guard parts.count >= 6 else {
                    return nil
                }
                
                let rawType = parts[2].lowercased()
                let optionType: OptionType
                switch rawType {
                case "options":
                    optionType = .option
                case "additions":
                    optionType = .addition
                case "removals":
                    optionType = .removal
                default:
                    optionType = .option
                }
                
                return Option(
                    id: UUID(uuidString: parts[3]) ?? UUID(),
                    name: parts[0],
                    price: Double(parts[1]) ?? 0.0,
                    type: optionType,
                    valueMax: Int(parts[4]),
                    groupTitle: parts[5].isEmpty ? nil : parts[5]
                )
            }
    }

    func initializeBasketIfNeeded(products: [Product], userId: String) {
        guard !isBasketInitialized, let firstProduct = products.first else { return }
        let initialProduct = Product(
            id: 0,
            name: firstProduct.name,
            description: firstProduct.description,
            price: firstProduct.price,
            imageURL: firstProduct.imageURL,
            status: firstProduct.status,
            category: firstProduct.category,
            options: firstProduct.options,
            amount: 0
        )
        self.addToBasket(
            userId: userId,
            product: initialProduct,
            amount: 0,
            edit: 0
        ) { success in
            if success {
                DispatchQueue.main.async {
                    self.isBasketInitialized = true
                }
            }
        }
    }

    func calculateTotal(basket: [Product]) -> String {
        let selectedOption = UserDefaults.standard.string(forKey: "selectedOption") ?? "Pickup"
        let totalAmount = basket.reduce(0.0) { sum, product in
            let effectivePrice = (selectedOption == "Delivery")
                ? (product.price + (product.deliveryDiscount ?? 0.0))
                : product.price
            return sum + (effectivePrice * Double(product.amount) * getPricePercentage())
        }
        
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "GBP"
        return formatter.string(from: NSNumber(value: totalAmount)) ?? "£0.00"
    }

    func addToBasket(
        userId: String,
        product: Product,
        amount: Int,
        edit: Int,
        completion: @escaping (Bool) -> Void
    ) {
        guard let orderId = UserDefaults.standard.string(forKey: "oid") else {
            completion(false)
            return
        }

        let unitPrice = product.price
        let selectedOptions = product.options.filter { $0.isSelected }
        let optionsPrice = selectedOptions.reduce(0.0) { $0 + $1.price }
        let finalTotal = unitPrice + optionsPrice

        let choices: String
        if selectedOptions.isEmpty && !product.options.isEmpty {
            choices = "no additions"
        } else {
            let mapped = selectedOptions.map { opt -> String in
                opt.type == .removal
                    ? "Remove: \(opt.name)"
                    : opt.name
            }
            choices = mapped.joined(separator: ", ")
        }

        let urlString = """
            https://minitel.co.uk/https/request.aspx?command=updateBasket\
            &cid=\(userId)&productId=\(product.id)&amount=\(amount)\
            &orderId=\(orderId)&price=\(finalTotal)\
            &choices=\(choices)&edit=\(edit)&platform=App
            """
        
        guard
            let encodedURL = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
            let url = URL(string: encodedURL)
        else {
            completion(false)
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            guard
                let self = self,
                let data = data,
                let responseString = String(data: data, encoding: .utf8),
                error == nil
            else {
                completion(false)
                return
            }

            DispatchQueue.main.async {
                if let productIndex = self.products.firstIndex(where: { $0.id == product.id }) {
                    self.products[productIndex].amount = amount
                }
                self.parseAndAddToBasket(responseString, product: product)
                
                if UserDefaults.standard.string(forKey: "showBasketOnce") != nil {
                    UserDefaults.standard.removeObject(forKey: "showBasketOnce")
                    self.showingBasketSheet = true
                }
                
                if amount > 0 {
                    sendLogMessage(message: "updated their basket with \(amount) x \(product.name) (ios)")
                }
                completion(true)
            }
        }
        .resume()
    }

    func addToBasketNoFetching(
        userId: String,
        product: Product,
        amount: Int,
        edit: Int,
        completion: @escaping (Bool) -> Void
    ) {
        guard let orderId = UserDefaults.standard.string(forKey: "oid") else {
            completion(false)
            return
        }
        let unitPrice = product.price
        let selectedOptions = product.options.filter { $0.isSelected }
        let optionsPrice = selectedOptions.reduce(0.0) { $0 + $1.price }
        let finalTotal = unitPrice + optionsPrice
        let choices = selectedOptions.map { $0.name }.joined(separator: ", ").isEmpty && !product.options.isEmpty
            ? "no additions"
            : selectedOptions.map { $0.name }.joined(separator: ", ")
        
        let urlString = """
            https://minitel.co.uk/https/request.aspx?command=updateBasket\
            &cid=\(userId)&productId=\(product.id)&amount=\(amount)\
            &orderId=\(orderId)&price=\(finalTotal)&choices=\(choices)\
            &edit=\(edit)&platform=App
            """
        
        guard
            let encodedURL = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
            let url = URL(string: encodedURL)
        else {
            completion(false)
            return
        }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            guard
                let self = self,
                let data = data,
                let responseString = String(data: data, encoding: .utf8),
                error == nil
            else {
                completion(false)
                return
            }
        }
        .resume()
    }

    private func parseAndAddToBasket(_ response: String, product: Product) {
        let pricePercentage = getPricePercentage()
        let selectedOption = UserDefaults.standard.string(forKey: "selectedOption") ?? ""
        var updatedBasket: [Product] = []

        response.components(separatedBy: "$").forEach { item in
            let itemComponents = item.components(separatedBy: "|")
            if itemComponents.count >= 17,
               let basePrice = Double(itemComponents[2]),
               let amount = Int(itemComponents[4]),
               let productId = Int(itemComponents[5]),
               let deliveryDiscountValue = Double(itemComponents[16]) {
                
                var adjustedPrice = basePrice * pricePercentage
                let productName = "\(itemComponents[1]) \(itemComponents[7])"
                
                updatedBasket.append(Product(
                    id: productId,
                    name: productName,
                    description: product.description,
                    price: adjustedPrice,
                    imageURL: itemComponents[3],
                    status: Int(itemComponents[9]) ?? 0,
                    category: itemComponents[11],
                    options: product.options,
                    amount: amount,
                    basketId: itemComponents[13],
                    deliveryDiscount: deliveryDiscountValue
                ))
            }
        }
        basket = updatedBasket
    }

    func saveProducts() {
        if let encoded = try? JSONEncoder().encode(products) {
            UserDefaults.standard.set(encoded, forKey: productsKey)
        }
    }

    private func fetchLastOrderAndUpdate() {
        fetchLastOrder { result in
            if case .success(let order) = result {
                DispatchQueue.main.async {
                    self.lastOrder = order
                }
            }
        }
    }

    func fetchLastOrder(completion: @escaping (Result<Order, Error>) -> Void) {
        guard
            let userId = UserDefaults.standard.string(forKey: "cid"),
            let url = URL(string: "https://minitel.co.uk/https/request?command=getLastOrder&cid=\(userId)")
        else { return }

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData

        URLSession.shared.dataTask(with: request) { data, _, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard
                let data = data,
                let responseString = String(data: data, encoding: .utf8)
            else {
                completion(.failure(NSError()))
                return
            }

            let responseParts = responseString.split(separator: "$")
            guard responseParts.count > 1 else {
                completion(.failure(NSError()))
                return
            }

            let orderDetails = responseParts[1].split(separator: "|", omittingEmptySubsequences: false)
            guard orderDetails.count >= 17 else {
                completion(.failure(NSError()))
                return
            }

            let order = Order(
                orderId: String(orderDetails[3]),
                customerName: String(orderDetails[12]),
                postcode: String(orderDetails[6]),
                address: String(orderDetails[5]),
                deliveryTime: String(orderDetails[4]),
                status: Int(String(orderDetails[1])) ?? 0,
                phone: String(orderDetails[13]),
                total: Double(String(orderDetails[0])) ?? 0.0,
                icon: "",
                pickupImageUrl: String(orderDetails[10]),
                deliveryImageUrl: String(orderDetails[11]),
                courierId: "",
                courierName: orderDetails[7]
                    .split(separator: " ")
                    .first
                    .map(String.init) ?? "",
                courierPhone: String(orderDetails[8]),
                lifecycle: String(orderDetails[9]),
                images: String(orderDetails[2]),
                deliveryFee: Double(String(orderDetails[14])),
                pickup: String(orderDetails[15]),
                discount: Double(orderDetails[16]) ?? 0,
                shopLatitude: 0,
                shopLongitude: 0,
                deliveryLatitude: 0,
                deliveryLongitude: 0
            )
            completion(.success(order))
        }
        .resume()
    }

    func setupCategories() {
        guard !products.isEmpty else { return }
        var categoryNamesSet = [String]()
        for product in products {
            let categoryName = product.category
            if !categoryNamesSet.contains(categoryName) && !categoryName.isEmpty {
                let decoded = decodeHTMLEntities(categoryName)
                categoryNamesSet.append(decoded)
            }
        }
        let categoriesList = categoryNamesSet.map { Category(name: $0) }
        categories = categoriesList
        if let selectedCategoryObj = categories.first(where: { $0.name == selectedCategory }) {
            selectedCategoryId = selectedCategoryObj.id
        } else {
            selectedCategoryId = categories.first?.id
        }
        UserDefaults.standard.set(categoryNamesSet, forKey: "savedCategories")
    }

    func reloadBasket() {
        guard
            let userId = UserDefaults.standard.string(forKey: "cid"),
            let orderId = UserDefaults.standard.string(forKey: "oid"),
            let url = URL(string: "https://minitel.co.uk/https/request.aspx?command=getBasket&cid=\(userId)&orderId=\(orderId)&platform=App")
        else { return }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            guard
                let self = self,
                let data = data,
                let responseString = String(data: data, encoding: .utf8),
                error == nil
            else {
                return
            }
            DispatchQueue.main.async {
                self.parseBasketResponse(responseString)
            }
        }
        .resume()
    }

    private func parseBasketResponse(_ response: String) {
        var updatedBasket: [Product] = []
        let pricePercentage = getPricePercentage()
        let selectedOption  = UserDefaults.standard.string(forKey: "selectedOption") ?? ""

        response.components(separatedBy: "$").forEach { item in
            let itemComponents = item.components(separatedBy: "|")
            if itemComponents.count >= 17,
               let basePrice = Double(itemComponents[2]),
               let amount = Int(itemComponents[4]),
               let productId = Int(itemComponents[5]),
               let deliveryDiscountValue = Double(itemComponents[16]) {

                var adjustedPrice = basePrice * pricePercentage
                if selectedOption == "Delivery" && deliveryDiscountValue > 0 {
                    adjustedPrice += deliveryDiscountValue
                }

                updatedBasket.append(Product(
                    id: productId,
                    name: itemComponents[1],
                    description: "",
                    price: adjustedPrice,
                    imageURL: itemComponents[3],
                    status: Int(itemComponents[9]) ?? 0,
                    category: itemComponents[11],
                    options: [],
                    amount: amount,
                    basketId: itemComponents[13],
                    deliveryDiscount: (selectedOption == "Delivery") ? deliveryDiscountValue : 0
                ))
            }
        }
        basket = updatedBasket
    }
}
