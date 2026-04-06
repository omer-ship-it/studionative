import Foundation
import SwiftUI
import CoreLocation
import UIKit
import ActivityKit

class WeeklySubscription: Identifiable, ObservableObject {
    let id = UUID()
    let day: String
    let name: String
    let productId: String
    let imageUrl: String
    @Published var amount: Int

    init(day: String, name: String, productId: String, imageUrl: String, amount: Int) {
        self.day = day
        self.name = name
        self.productId = productId
        self.imageUrl = imageUrl
        self.amount = amount
    }
}

struct DeliveryAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var eta: String
        var orderStage: String
        var progress: Double
        var lastModified: Date
        var deliveryTime: Date
        var driver: String
    }
    var orderId: String
}

struct Reward: Identifiable {
    let id: Int
    let title: String
    let starsRequired: Int
    let image: String?
}

enum CategoryStyle: String, CaseIterable {
    case fill = "Fill"
    case underline = "Underline"
    case dottedUnderline = "DottedUnderline"
}


class Product: ObservableObject, Identifiable, Equatable, Codable {
    var id: Int
    @Published var name: String
    @Published var description: String
    @Published var price: Double
    @Published var imageURL: String
    @Published var status: Int
    @Published var category: String
    @Published var updatedImage: UIImage?
    @Published var liked: Bool = false
    @Published var lastUpdated: Date = Date()
    @Published var options: [Option] = []
    @Published var amount: Int = 1
    @Published var basketId: String?
    @Published var sortOrder: Int?
    @Published var popular: String = ""
    @Published var diet: String = ""
    @Published var maxAmount: Int? = nil
    @Published var oneTime: Int? = nil
    @Published var deliveryDiscount: Double? = nil

    var uniqueIdentifier: String { basketId ?? "\(id)" }

    init(
        id: Int,
        name: String,
        description: String,
        price: Double,
        imageURL: String,
        status: Int,
        category: String,
        updatedImage: UIImage? = nil,
        liked: Bool = false,
        lastUpdated: Date = Date(),
        options: [Option] = [],
        amount: Int = 1,
        basketId: String? = nil,
        sortOrder: Int? = nil,
        popular: String = "",
        diet: String = "",
        maxAmount: Int? = nil,
        oneTime: Int? = nil,
        deliveryDiscount: Double? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.price = price
        self.imageURL = imageURL
        self.status = status
        self.category = category
        self.updatedImage = updatedImage
        self.liked = liked
        self.lastUpdated = lastUpdated
        self.options = options
        self.amount = amount
        self.basketId = basketId
        self.sortOrder = sortOrder
        self.popular = popular
        self.diet = diet
        self.maxAmount = maxAmount
        self.oneTime = oneTime
        self.deliveryDiscount = deliveryDiscount
    }

    static func == (lhs: Product, rhs: Product) -> Bool {
        lhs.id == rhs.id &&
        lhs.name == rhs.name &&
        lhs.description == rhs.description &&
        lhs.price == rhs.price &&
        lhs.imageURL == rhs.imageURL &&
        lhs.status == rhs.status &&
        lhs.category == rhs.category &&
        lhs.updatedImage == rhs.updatedImage &&
        lhs.liked == rhs.liked &&
        lhs.lastUpdated == rhs.lastUpdated &&
        lhs.amount == rhs.amount &&
        lhs.basketId == rhs.basketId &&
        lhs.options == rhs.options &&
        lhs.sortOrder == rhs.sortOrder &&
        lhs.popular == rhs.popular &&
        lhs.diet == rhs.diet &&
        lhs.maxAmount == rhs.maxAmount &&
        lhs.oneTime == rhs.oneTime &&
        lhs.deliveryDiscount == rhs.deliveryDiscount
    }

    enum CodingKeys: String, CodingKey {
        case id, name, description, price, imageURL, status, category, liked, lastUpdated, options, amount, basketId, sortOrder, popular, diet, maxAmount, oneTime, deliveryDiscount
    }

    required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        description = try c.decode(String.self, forKey: .description)
        price = try c.decode(Double.self, forKey: .price)
        imageURL = try c.decode(String.self, forKey: .imageURL)
        status = try c.decode(Int.self, forKey: .status)
        category = try c.decode(String.self, forKey: .category)
        liked = try c.decode(Bool.self, forKey: .liked)
        lastUpdated = try c.decode(Date.self, forKey: .lastUpdated)
        options = try c.decode([Option].self, forKey: .options)
        amount = try c.decode(Int.self, forKey: .amount)
        basketId = try c.decodeIfPresent(String.self, forKey: .basketId)
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder)
        popular = try c.decode(String.self, forKey: .popular)
        diet = try c.decode(String.self, forKey: .diet)
        maxAmount = try c.decodeIfPresent(Int.self, forKey: .maxAmount)
        oneTime = try c.decodeIfPresent(Int.self, forKey: .oneTime)
        deliveryDiscount = try c.decodeIfPresent(Double.self, forKey: .deliveryDiscount)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(description, forKey: .description)
        try c.encode(price, forKey: .price)
        try c.encode(imageURL, forKey: .imageURL)
        try c.encode(status, forKey: .status)
        try c.encode(category, forKey: .category)
        try c.encode(liked, forKey: .liked)
        try c.encode(lastUpdated, forKey: .lastUpdated)
        try c.encode(options, forKey: .options)
        try c.encode(amount, forKey: .amount)
        try c.encodeIfPresent(basketId, forKey: .basketId)
        try c.encodeIfPresent(sortOrder, forKey: .sortOrder)
        try c.encode(popular, forKey: .popular)
        try c.encode(diet, forKey: .diet)
        try c.encodeIfPresent(maxAmount, forKey: .maxAmount)
        try c.encodeIfPresent(oneTime, forKey: .oneTime)
        try c.encodeIfPresent(deliveryDiscount, forKey: .deliveryDiscount)
    }
}
 
struct ProductSheetData: Identifiable {
    var id: Int { product.id }
    var product: Product
    var height: CGFloat
    var isNew: Bool = false
}

class Option: ObservableObject, Identifiable, Equatable, Codable {
    let id: UUID
    let name: String
    let price: Double
    let type: OptionType
    var valueMax: Int?
    var groupTitle: String?
    @Published var isSelected: Bool

    init(
        id: UUID = UUID(),
        name: String,
        price: Double,
        type: OptionType,
        valueMax: Int? = nil,
        groupTitle: String? = nil,
        isSelected: Bool = false
    ) {
        self.id = id
        self.name = name
        self.price = price
        self.type = type
        self.valueMax = valueMax
        self.groupTitle = groupTitle
        self.isSelected = isSelected
    }

    static func == (lhs: Option, rhs: Option) -> Bool {
        lhs.id == rhs.id &&
        lhs.name == rhs.name &&
        lhs.price == rhs.price &&
        lhs.type == rhs.type &&
        lhs.valueMax == rhs.valueMax &&
        lhs.groupTitle == rhs.groupTitle &&
        lhs.isSelected == rhs.isSelected
    }

    enum CodingKeys: String, CodingKey {
        case id, name, price, type, valueMax, groupTitle, isSelected
    }

    required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        price = try c.decode(Double.self, forKey: .price)
        type = try c.decode(OptionType.self, forKey: .type)
        valueMax = try c.decodeIfPresent(Int.self, forKey: .valueMax)
        groupTitle = try c.decodeIfPresent(String.self, forKey: .groupTitle)
        isSelected = try c.decode(Bool.self, forKey: .isSelected)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(price, forKey: .price)
        try c.encode(type, forKey: .type)
        try c.encode(valueMax, forKey: .valueMax)
        try c.encode(groupTitle, forKey: .groupTitle)
        try c.encode(isSelected, forKey: .isSelected)
    }
}

enum StickyHeaderStyle {
    case underline
    case background
    case dottedUnderline
}

enum OptionType: String, Codable {
    case option, addition, removal
}

struct Category: Identifiable, Hashable {
    let id: UUID
    let name: String
    init(name: String) {
        self.id = UUID()
        self.name = name
    }
}

struct Order: Equatable, Hashable, Identifiable, Decodable {
    struct LifecycleEvent: Codable, Equatable, Hashable {
        var action: String
        var value: String
        var timestamp: String
    }

    var id: String { orderId }
    var orderId: String
    var customerName: String
    var postcode: String
    var address: String
    var pickupTime: String
    var deliveryTime: String
    var status: Int
    var packed: Int
    var phone: String
    var total: Double
    var icon: String
    var pickupImageUrl: String?
    var deliveryImageUrl: String?
    var allocatedTime: String
    var pickupETA: String
    var courierId: String
    var courierName: String
    var courierPhone: String?
    var lifecycle: String
    var images: String?
    var deliveryFee: Double?
    var pod: String?
    var pod2: String?
    var pickup: String?
    var shopAddress: String?
    var shopPostcode: String?
    var isGophr: String?
    var isPrint: String?
    var dir: String?
    var discount: Double
    var shopLatitude: Double
    var shopLongitude: Double
    var deliveryLatitude: Double
    var deliveryLongitude: Double
    var customerId: String?

    init(
        orderId: String = "",
        customerName: String = "",
        postcode: String = "",
        address: String = "",
        pickupTime: String = "",
        deliveryTime: String = "",
        status: Int = 0,
        packed: Int = 0,
        phone: String = "",
        total: Double = 0.0,
        icon: String = "",
        pickupImageUrl: String? = nil,
        deliveryImageUrl: String? = nil,
        allocatedTime: String = "",
        pickupETA: String = "",
        courierId: String = "",
        courierName: String = "",
        courierPhone: String? = nil,
        lifecycle: String = "",
        images: String? = nil,
        deliveryFee: Double? = nil,
        pod: String? = nil,
        pod2: String? = nil,
        pickup: String? = nil,
        shopAddress: String? = nil,
        shopPostcode: String? = nil,
        isGophr: String? = nil,
        isPrint: String? = nil,
        dir: String? = nil,
        discount: Double = 0.0,
        shopLatitude: Double = 0.0,
        shopLongitude: Double = 0.0,
        deliveryLatitude: Double = 0.0,
        deliveryLongitude: Double = 0.0
    ) {
        self.orderId = orderId
        self.customerName = customerName
        self.postcode = postcode
        self.address = address
        self.pickupTime = pickupTime
        self.deliveryTime = deliveryTime
        self.status = status
        self.packed = packed
        self.phone = phone
        self.total = total
        self.icon = icon
        self.pickupImageUrl = pickupImageUrl
        self.deliveryImageUrl = deliveryImageUrl
        self.allocatedTime = allocatedTime
        self.pickupETA = pickupETA
        self.courierId = courierId
        self.courierName = courierName
        self.courierPhone = courierPhone
        self.lifecycle = lifecycle
        self.images = images
        self.deliveryFee = deliveryFee
        self.pod = pod
        self.pod2 = pod2
        self.pickup = pickup
        self.shopAddress = shopAddress
        self.shopPostcode = shopPostcode
        self.isGophr = isGophr
        self.isPrint = isPrint
        self.dir = dir
        self.discount = discount
        self.shopLatitude = shopLatitude
        self.shopLongitude = shopLongitude
        self.deliveryLatitude = deliveryLatitude
        self.deliveryLongitude = deliveryLongitude
    }

    func getLifecycleEvent(for action: String) -> LifecycleEvent? {
        let trimmedAction = action.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let lifecycleEvents = lifecycle.split(separator: ",").compactMap { event -> LifecycleEvent? in
            let components = event.split(separator: "*").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard components.count >= 2 else { return nil }
            return LifecycleEvent(action: components[0], value: components.count == 3 ? components[1] : "", timestamp: components.last!)
        }
        return lifecycleEvents.first { $0.action.lowercased() == trimmedAction }
    }

    static let `default` = Order(
        orderId: "default-id",
        customerName: "Default Customer",
        postcode: "00000",
        address: "Default Address",
        pickupTime: "00:00",
        deliveryTime: "00:00",
        status: 0,
        packed: 0,
        phone: "000-000-0000",
        total: 0.0,
        icon: "default-icon",
        allocatedTime: "00:00",
        pickupETA: "00:00",
        courierId: "default-courier-id",
        courierName: "Default Courier",
        lifecycle: "default-action*default-value*0000-00-00T00:00:00Z",
        shopLatitude: 51.5074,
        shopLongitude: -0.1278,
        deliveryLatitude: 51.509865,
        deliveryLongitude: -0.118092
    )
}

enum RootView: String {
    case home
    case user
    case admin
    case reports
    case shop
    case welcome
}
enum DetentType {
    case mediumLargeFull, mediumLarge, customHeight(CGFloat)
}

enum Field: Hashable {
    case postcode
    case street
    case building
    case floor
    case apartment
    case instructions
    case phone
    case name
    case email
    case password
    case voucher
    case comment
}

struct SplashConfig: Decodable {
    let backgroundColor: String
    let imageURL: String
    let imageWidth: CGFloat
    let imageHeight: CGFloat
    let rotationDuration: Double
    let repeatAnimation: Bool
}

struct OpeningHours {
    var open, close: String
    var isClosed: Bool {
        (open == "00:00" && close == "00:00")
    }
}

struct BasketItem: Identifiable {
    let id = UUID()
    let amount: Int
    let name: String
    let price: Double
    var totalPrice: Double { price * Double(amount) }
}

struct DeliveryPerson {
    let name: String
    let phone: String
}

struct Admin: Equatable, Codable {
    let id: String
    let name: String
    static func == (lhs: Admin, rhs: Admin) -> Bool { lhs.id == rhs.id }
}

enum AdminType: String {
    case admin, user, driverAdmin, driver, shop, hotel
    init?(from string: String) {
        self.init(rawValue: string)
    }
}

struct Chat: Identifiable, Codable, Hashable {
    var id: String
    let customerName: String
    var lastMessage: String
    var date: Date
    var unseenMessages: Int
    let icon: String
    let customerId: String
    let phone: String
    let shop: String
    var isUser: Bool?

    var formattedDate: String {
        let c = Calendar.current
        let f = DateFormatter()
        if c.isDateInToday(date) {
            f.dateFormat = "HH:mm"
        } else if c.isDateInYesterday(date) {
            return "Yesterday"
        } else if let days = c.dateComponents([.day], from: date, to: Date()).day, days <= 7 {
            f.dateFormat = "EEEE"
        } else {
            f.dateFormat = "dd/MM/yyyy"
        }
        return f.string(from: date)
    }
}

struct Message: Identifiable, Equatable {
    let id: String
    let text: String
    let image: UIImage?
    let timestamp: Date
    let isUser: Bool
    let isEphemeral: Bool
    
    var imageURL: URL? {
        if text.starts(with: "photo:") {
            let urlString = text.replacingOccurrences(of: "photo:", with: "")
            return URL(string: urlString)
        }
        return nil
    }
}

struct IdentifiableImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

enum DeliveryOption: String, CaseIterable {
    case delivery = "Delivery"
    case pickup = "Collection"
    var label: String {
        rawValue
    }
}

struct Address: Identifiable, Codable, Equatable {
    let id: UUID
    var addressId: Int?
    var street: String
    var building: String
    var postcode: String
    var name: String
    var phone: String
    var email: String
    var isDefault = false
    var lat: Double
    var lng: Double

    init(
        id: UUID = UUID(),
        addressId: Int? = nil,
        street: String,
        building: String,
        postcode: String,
        name: String,
        phone: String,
        email: String,
        isDefault: Bool = false,
        lat: Double,
        lng: Double
    ) {
        self.id = id
        self.addressId = addressId
        self.street = street
        self.building = building
        self.postcode = postcode
        self.name = name
        self.phone = phone
        self.email = email
        self.isDefault = isDefault
        self.lat = lat
        self.lng = lng
    }

    static func == (lhs: Address, rhs: Address) -> Bool {
        lhs.id == rhs.id
    }

    func distanceToShop() -> Double {
        let shopLocation = CLLocation(latitude: getLat(), longitude: getLng())
        let addressLocation = CLLocation(latitude: lat, longitude: lng)
        let distanceInMiles = addressLocation.distance(from: shopLocation) / 1609.34
        return distanceInMiles
    }

    private func getLat() -> Double {
        51.5074
    }

    private func getLng() -> Double {
        -0.1278
    }
}

struct Payment: Identifiable, Codable, Equatable {
    let id: String
    var brand: String
    let last4: String
    var isDefault: Bool = false
}
