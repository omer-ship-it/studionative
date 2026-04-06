import Foundation
import SwiftUI
import CoreLocation
import UIKit
import ActivityKit
import Kingfisher

var shopId = ""
var adminUser = false
let customerMode = 0
var minitel = getMinitel() == "1"
var userId = UserDefaults.standard.string(forKey: "cid") ?? ""
var orderId = UserDefaults.standard.string(forKey: "oid") ?? ""
var userName = UserDefaults.standard.string(forKey: "name") ?? ""
var previousChatsCount = 0

func getBgColor() -> Color {
    if let hex = UserDefaults.standard.string(forKey: "bgColor") {
        return Color(hex: hex)
    }
    return .white
}

func getBrandColor() -> Color {
    if let hex = UserDefaults.standard.string(forKey: "buttonColor") {
        return Color(hex: hex)
    }
    return Color(hex: "#FFFFFF")
}

func getColor(forKey key: String, defaultColor: Color = .white) -> Color {
    if let hexString = UserDefaults.standard.string(forKey: key)?.trimmingCharacters(in: .whitespacesAndNewlines),
       !hexString.isEmpty {
        return Color(hex: hexString)
    }
    return defaultColor
}

func getIsStarts() -> String {
    UserDefaults.standard.string(forKey: "stars") ?? "0"
}

func getStampsText() -> String {
    UserDefaults.standard.string(forKey: "stampsText") ?? "pizza"
}

func getFont() -> String {
    UserDefaults.standard.string(forKey: "font") ?? "Inter"
}

func getHTextColor() -> Color {
    if let hex = UserDefaults.standard.string(forKey: "hTextColor") {
        return Color(hex: hex)
    }
    return Color(hex: "#000000")
}

func getBrandTextColor() -> Color {
    if let hex = UserDefaults.standard.string(forKey: "buttonColor") {
        return Color(hex: hex)
    }
    return Color(hex: "#ffffff")
}

func getIcon() -> String {
    UserDefaults.standard.string(forKey: "icon") ?? ""
}

func getShopName() -> String {
    UserDefaults.standard.string(forKey: "shopName") ?? ""
}

func getPricePercentage() -> Double {
    /*
    if let s = UserDefaults.standard.string(forKey: "pricePercentage")?.trimmingCharacters(in: .whitespaces),
       let d = Double(s) {
        return d
    }
     */
    return 1.0
}

func getPickup() -> String {
    UserDefaults.standard.string(forKey: "pickup") ?? "0"
}

func getLat() -> Double {
    if let s = UserDefaults.standard.string(forKey: "shopLat")?.trimmingCharacters(in: .whitespaces),
       let d = Double(s) {
        return d
    }
    return 0.0
}

func getIconHeight() -> CGFloat {
    if let s = UserDefaults.standard.string(forKey: "iconHeight")?.trimmingCharacters(in: .whitespaces),
       let d = Double(s) {
        return CGFloat(d)
    }
    return 0
}

func getLng() -> Double {
    if let s = UserDefaults.standard.string(forKey: "shopLng")?.trimmingCharacters(in: .whitespaces),
       let d = Double(s) {
        return d
    }
    return 0.0
}

func getDarkMode() -> Bool {
    if UserDefaults.standard.bool(forKey: "isDarkMode") { return true }
    if UserDefaults.standard.bool(forKey: "adminUser") {
        return UIScreen.main.traitCollection.userInterfaceStyle == .dark
    }
    if let m = UserDefaults.standard.string(forKey: "isDarkModeSetting") {
        switch m {
        case "0": return false
        case "1": return true
        case "2": return UIScreen.main.traitCollection.userInterfaceStyle == .dark
        default: return false
        }
    }
    return false
}

func getMinitel() -> String {
    UserDefaults.standard.string(forKey: "minitel") ?? "0"
}

func getIsLogin() -> String {
    UserDefaults.standard.string(forKey: "isLogin") ?? "1"
}

func getIconDark() -> String {
    UserDefaults.standard.string(forKey: "iconDark") ?? "0"
}

func getDoodle() -> String {
    UserDefaults.standard.string(forKey: "doodle") ?? "0"
}

func getAutoRoom() -> String {
    UserDefaults.standard.string(forKey: "autoRoom") ?? "0"
}

func getTitle() -> String {
    UserDefaults.standard.string(forKey: "title") ?? ""
}

func getHeaderTitle() -> String {
    if let t = UserDefaults.standard.string(forKey: "headerTitle") {
        return decodeHTMLEntities(t)
    }
    return ""
}

func getHeaderSubitle() -> String {
    if let s = UserDefaults.standard.string(forKey: "headerSubtitle") {
        return decodeHTMLEntities(s)
    }
    return ""
}

func getPostcode() -> String {
    UserDefaults.standard.string(forKey: "postcode") ?? ""
}

func getAddress() -> String {
    UserDefaults.standard.string(forKey: "address") ?? ""
}

func getBio() -> String {
    UserDefaults.standard.string(forKey: "bio") ?? ""
}

func getPrinterSerialNumber() -> String {
    UserDefaults.standard.string(forKey: "printerSerialNumber") ?? ""
}

func getIconInvoice() -> String {
    
    UserDefaults.standard.string(forKey: "iconInvoice") ?? ""
}

func getType() -> String {
    UserDefaults.standard.string(forKey: "type") ?? ""
}

func getBrandIcon() -> String {
    UserDefaults.standard.string(forKey: "brandIcon") ?? ""
}



extension UIColor {
    /// Convert a hex string like "#FF0000" or "FF0000" or "F00" to UIColor
    convenience init(hex: String) {
        let hexString = hex.trimmingCharacters(in: .alphanumerics.inverted)
        var int = UInt64()
        Scanner(string: hexString).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hexString.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255,
                           (int >> 8) * 17,
                           (int >> 4 & 0xF) * 17,
                           (int & 0xF) * 17)
        case 6: // RRGGBB (24-bit)
            (a, r, g, b) = (255,
                           int >> 16,
                           int >> 8 & 0xFF,
                           int & 0xFF)
        case 8: // AARRGGBB (32-bit)
            (a, r, g, b) = (
                int >> 24,
                int >> 16 & 0xFF,
                int >> 8 & 0xFF,
                int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            red: CGFloat(r) / 255,
            green: CGFloat(g) / 255,
            blue: CGFloat(b) / 255,
            alpha: CGFloat(a) / 255
        )
    }

    /// Convert UIColor to hex string like "#FF0000"
    var toHex: String? {
        var r: CGFloat = 0,
            g: CGFloat = 0,
            b: CGFloat = 0,
            a: CGFloat = 0

        guard self.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }

        let rgb: Int = (Int(r * 255) << 16) |
                       (Int(g * 255) << 8) |
                       Int(b * 255)

        return String(format: "#%06X", rgb)
    }
}

extension Color {
    init(hex: String) {
        self.init(UIColor(hex: hex))
    }
}

extension TextAlignment {
    var asString: String {
        switch self {
        case .leading: return "leading"
        case .center: return "center"
        case .trailing: return "trailing"
        @unknown default: return "center"
        }
    }

    init(from string: String) {
        switch string {
        case "leading": self = .leading
        case "center": self = .center
        case "trailing": self = .trailing
        default: self = .center
        }
    }
}

extension View {
    func appFont(size: CGFloat, weight: Font.Weight = .regular) -> some View {
        let chosenFont = getFont()
        if chosenFont == "Karma" {
            return AnyView(
                self.font(.custom(chosenFont, size: size * 1.05).weight(weight))
                    .baselineOffset(-5)
            )
        } else if chosenFont == "Oswald" {
            return AnyView(
                self.font(.custom(chosenFont, size: size * 1.15).weight(weight))
                    .baselineOffset(2)
            )
        }
        else if chosenFont == "Inconsolata" {
            return AnyView(
                self.font(.custom(chosenFont, size: size * 1.15).weight(weight))
                    //.baselineOffset(2)
            )
        }
        else if chosenFont == "Assistant" {
            return AnyView(
                self.font(.custom(chosenFont, size: size * 1.1).weight(weight))
            )
        }else {
            return AnyView(
                self.font(.custom(chosenFont, size: size).weight(weight))
            )
        }
    }
    
    func invoiceFont(size: CGFloat, weight: Font.Weight = .regular) -> some View {
        let chosenFont = getFont()
        if chosenFont == "Karma" {
            return AnyView(
                self.font(.custom(chosenFont, size: size * 1.2).weight(weight))
                    .baselineOffset(-5)
            )
        } else if chosenFont == "Oswald" {
            return AnyView(
                self.font(.custom(chosenFont, size: size * 1.2).weight(weight))
                    .baselineOffset(-5)
            )
        } else if chosenFont == "Asistant" {
            return AnyView(
                self.font(.custom(chosenFont, size: size * 1.2).weight(weight))
            )
        }
        else {
            return AnyView(
                self.font(.custom(chosenFont, size: size).weight(weight))
            )
        }
    }
}

extension View {
    @ViewBuilder
    func applyDynamicDetents(_ type: DetentType) -> some View {
        if #available(iOS 16.0, *) {
            switch type {
            case .mediumLargeFull:
                self.presentationDetents([.medium, .large])
            case .mediumLarge:
                self.presentationDetents([.medium])
            case .customHeight(let h):
                self.presentationDetents([.height(h)])
            }
        } else {
            self
        }
    }
}

extension UIFont {
    static func appFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight)
    }
    static func invoiceFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight)
    }
}

extension View {
    func commonTextFieldStyle(focused: FocusState<Field?>.Binding, field: Field) -> some View {
        self
            .focused(focused, equals: field)
            .tint(focused.wrappedValue == field && UIApplication.shared.isDarkMode ? .white : .primary)
            .foregroundColor(.primary)
            .padding(.vertical, 8)
            .font(.custom("Montserrat-Regular", size: 16))
    }
}

extension UIApplication {
    var isDarkMode: Bool {
        (connectedScenes.first as? UIWindowScene)?
            .keyWindow?
            .traitCollection
            .userInterfaceStyle == .dark
    }
}

struct MeasuredViewModifier: ViewModifier {
    @Binding var size: CGSize
    func body(content: Content) -> some View {
        content.background(
            GeometryReader { proxy in
                Color.clear.preference(key: SizePreferenceKey.self, value: proxy.size)
            }
        )
        .onPreferenceChange(SizePreferenceKey.self) { newSize in
            self.size = newSize
        }
    }
}

extension View {
    func measureSize(_ size: Binding<CGSize>) -> some View {
        self.modifier(MeasuredViewModifier(size: size))
    }
}

struct SizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {}
}

class ScrollManager: ObservableObject {
    var proxy: ScrollViewProxy?
}

func decodeHTMLEntities(_ string: String) -> String {
    string
        .replacingOccurrences(of: "&amp;", with: "&")
        .replacingOccurrences(of: "&lt;", with: "<")
        .replacingOccurrences(of: "&gt;", with: ">")
        .replacingOccurrences(of: "&quot;", with: "\"")
        .replacingOccurrences(of: "&#39;", with: "'")
        .replacingOccurrences(of: "&#233;", with: "é")
        .replacingOccurrences(of: "&#224;", with: "à")
        .replacingOccurrences(of: "&#176;", with: "°")
        .replacingOccurrences(of: "&#116;", with: "t")
        .replacingOccurrences(of: "&160#;", with: " ") // non-breaking space
        .replacingOccurrences(of: "&#201;", with: "É") // NEW: capital É
}

func decodeHTMLEntitiesAsync(_ htmlString: String, completion: @escaping (String?) -> Void) {
    DispatchQueue.global(qos: .background).async {
        guard let data = htmlString.data(using: .utf8) else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
            .documentType: NSAttributedString.DocumentType.html,
            .characterEncoding: String.Encoding.utf8.rawValue
        ]
        let decodedString = try? NSAttributedString(data: data, options: options, documentAttributes: nil).string
        DispatchQueue.main.async {
            completion(decodedString)
        }
    }
}

func formattedOrderDate(_ orderDate: String, orderStatus: Int) -> String {
    let df = DateFormatter()
    df.timeZone = TimeZone(identifier: "Europe/London")
    let formats = ["MM/dd/yyyy hh:mm:ss a", "MM/dd/yyyy h:mm:ss a", "dd-MM-yyyy HH:mm", "yyyy-MM-dd HH:mm"]
    var parsedDate: Date?
    for f in formats {
        df.dateFormat = f
        if let d = df.date(from: orderDate) {
            parsedDate = d
            break
        }
    }
    guard let validDate = parsedDate else { return orderDate }

    let cal = Calendar.current
    let now = Date()
    let diff = validDate.timeIntervalSince(now) / 60

    if diff > 10 && diff < 60 {
        let minRange = Int(diff / 10) * 10
        let maxRange = minRange + 10
        return "Within \(minRange)-\(maxRange) min"
    } else if diff < 10 && diff >= -30 && orderStatus < 5 {
        return "Arriving soon"
    }

    let displayFormatter = DateFormatter()
    displayFormatter.timeZone = TimeZone(identifier: "Europe/London")
    if cal.isDateInToday(validDate) {
        displayFormatter.dateFormat = "'Today' HH:mm"
        return "\(orderStatus < 5 ? "ETA " : "")\(displayFormatter.string(from: validDate))"
    } else if cal.isDateInTomorrow(validDate) {
        displayFormatter.dateFormat = "'Tomorrow' HH:mm"
        return displayFormatter.string(from: validDate)
    } else {
        displayFormatter.dateFormat = "E dd/MM HH:mm"
        return displayFormatter.string(from: validDate)
    }
}

func getStatusText(for s: String) -> String {
    switch s {
    case "1": return "Order placed"
    case "2": return "Allocated"
    case "3": return "Picked up"
    case "4": return "En route"
    case "5": return "Delivered"
    default: return "Order placed"
    }
}

struct ProductPositionPreferenceKey: PreferenceKey {
    static var defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

func parseDateAndTime(from displayText: String) -> (Date, Date) {
    let cal = Calendar.current
    let now = Date()
    if displayText.contains("Today at ") || displayText.contains("Tomorrow at ") {
        let timeString = displayText
            .replacingOccurrences(of: "Today at ", with: "")
            .replacingOccurrences(of: "Tomorrow at ", with: "")
        
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        guard let timeOnly = df.date(from: timeString) else {
            return (now, now)
        }
        
        let baseDate = displayText.contains("Tomorrow")
            ? cal.date(byAdding: .day, value: 1, to: now)!
            : now
        
        let startOfDay = cal.startOfDay(for: baseDate)
        let hour = cal.component(.hour, from: timeOnly)
        let minute = cal.component(.minute, from: timeOnly)
        let combinedDate = cal.date(bySettingHour: hour, minute: minute, second: 0, of: startOfDay) ?? now
        
        return (startOfDay, combinedDate)
    }
    
    let df = DateFormatter()
    if displayText.contains(" at ") {
        df.dateFormat = "E dd/MM 'at' HH:mm"
    } else {
        df.dateFormat = "E dd/MM HH:mm"
    }
    
    guard let partialDate = df.date(from: displayText) else {
        return (now, now)
    }
    
    var comps = cal.dateComponents([.month, .day, .hour, .minute], from: partialDate)
    comps.year = cal.component(.year, from: now)
    guard let candidate = cal.date(from: comps) else {
        return (now, now)
    }
    
    var finalDate = candidate
    if finalDate < now {
        finalDate = cal.date(byAdding: .year, value: 1, to: finalDate)!
    }
    
    let startOfDay = cal.startOfDay(for: finalDate)
    return (startOfDay, finalDate)
}

func formattedDateDelivery(_ date: Date, time: Date) -> String {
    let df = DateFormatter()
    df.dateFormat = "yyyy-MM-dd HH:mm"
    let cal = Calendar.current
    guard let dateTime = cal.date(bySettingHour: cal.component(.hour, from: time),
                                  minute: cal.component(.minute, from: time),
                                  second: cal.component(.second, from: time),
                                  of: date) else {
        return df.string(from: date)
    }
    return df.string(from: dateTime)
}

struct InputView: View {
    var label: String
    @Binding var text: String
    var focused: FocusState<Field?>.Binding
    var equals: Field
    var showError: Binding<Bool>?

    @Environment(\.colorScheme) var colorScheme

    private var isFocused: Bool {
        focused.wrappedValue == equals
    }
    
    private var shouldFloat: Bool {
        isFocused || !text.isEmpty
    }
    
    var body: some View {
        ZStack(alignment: .leading) {
            TextField("", text: $text)
                .focused(focused, equals: equals)
                .foregroundColor(getColor(forKey: "textColor", defaultColor: .black))
                .onTapGesture {
                    focused.wrappedValue = equals
                }
                .padding(.leading, 0)
                .padding(.top, 5)
            Text(label)
                .foregroundColor(
                    showError?.wrappedValue == true
                    ? .red
                    : shouldFloat
                        ? getColor(forKey: "textColor", defaultColor: .black)
                        : .gray
                )
                .scaleEffect(shouldFloat ? 0.8 : 1.0, anchor: .leading)
                .offset(y: shouldFloat ? -22 : 5)
                .animation(.easeInOut(duration: 0.2), value: shouldFloat)
                .onTapGesture {
                    focused.wrappedValue = equals
                }
            if !text.isEmpty && isFocused {
                HStack {
                    Spacer()
                    ClearButton { text = "" }
                }
            }
        }
        .padding(.top, shouldFloat ? 10 : 0)
        .frame(height: 60)
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(
                    showError?.wrappedValue == true
                    ? .red
                    : isFocused
                        ? getColor(forKey: "textColor", defaultColor: .black)
                        : .gray
                ),
            alignment: .bottom
        )
        .background(Color.clear)
    }
}

struct ClearButton: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .foregroundColor(.gray)
                .frame(width: 20, height: 20)
        }
    }
}

struct NavigationStackManager: UIViewControllerRepresentable {
    let configure: (UINavigationController) -> Void
    
    func makeUIViewController(context: Context) -> UIViewController {
        let vc = UIViewController()
        DispatchQueue.main.async {
            if let nav = vc.navigationController {
                self.configure(nav)
            }
        }
        return vc
    }
    
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}

func orderAgain(lastOrderId: String, completion: @escaping () -> Void) {
    let urlString = "https://minitel.co.uk/https/request?command=orderAgain&id=\(lastOrderId)&shop=\(shopId)&cid=\(userId)"
    guard let url = URL(string: urlString) else { return }
    
    URLSession.shared.dataTask(with: url) { data, _, _ in
        guard let data = data, let resp = String(data: data, encoding: .utf8) else { return }
        let c = resp.split(separator: "|")
        if c.count > 1 {
            let oid = String(c[1])
            UserDefaults.standard.set(oid, forKey: "oid")
            DispatchQueue.main.async {
                UserDefaults.standard.set("yes", forKey: "showBasketOnce")
                completion()
            }
        }
    }.resume()
}

func sendLogMessage(message: String) {
    var combinedMessage = ""
    combinedMessage.append("User #\(userId) ")
    combinedMessage.append("\(userName) ")
    combinedMessage.append("order \(orderId) ")
    combinedMessage.append(message)
    
    guard let encodedMessage = combinedMessage.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
          let url = URL(string: "https://dosmas.online/tools/whatsapp/log.aspx?group=native&message=\(encodedMessage)") else { return }
    
    print(url)
    URLSession.shared.dataTask(with: url) { data, response, error in
        if let error = error {
            print("Error sending log: \(error.localizedDescription)")
            return
        }
        if let data = data, let responseStr = String(data: data, encoding: .utf8) {
            print("Response: \(responseStr)")
        }
    }.resume()
}

extension View {
    func snapshot(maxSize: CGSize, afterScreenUpdates: Bool = true) -> UIImage? {
        let controller = UIHostingController(rootView: self)
        let sizeThatFits = controller.sizeThatFits(in: maxSize)
        let snapshotSize = CGSize(
            width: max(1, sizeThatFits.width),
            height: max(1, sizeThatFits.height + 50)
        )
        controller.view.frame = CGRect(origin: .zero, size: snapshotSize)
        let renderer = UIGraphicsImageRenderer(size: snapshotSize)
        return renderer.image { _ in
            controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: afterScreenUpdates)
        }
    }
}

extension Color {
    var hexString: String {
        UIColor(self).toHexString()
    }
}

extension UIColor {
    func toHexString() -> String {
        guard let components = cgColor.components, components.count >= 3 else { return "#000000" }

        let r = Int(components[0] * 255)
        let g = Int(components[1] * 255)
        let b = Int(components[2] * 255)

        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

func updateCustomizationKey(_ key: String, value: String) {
    var shopId = UserDefaults.standard.integer(forKey: "shopId")
    shopId = 65
    let baseUrl = "https://studionative.io/tools/requests.aspx?command=updateCustomization"

    guard let url = URL(string: baseUrl) else { return }

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

    // Properly encode each field using URLComponents-style escaping
    let encodedKey = key.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? key
    let encodedValue = value.addingPercentEncoding(withAllowedCharacters: .urlQueryValueAllowed) ?? value

    let formBody = "shopId=\(shopId)&key=\(encodedKey)&value=\(encodedValue)"
    request.httpBody = formBody.data(using: .utf8)

    URLSession.shared.dataTask(with: request) { _, _, error in
        if let error = error {
            print("❌ Error saving \(key): \(error.localizedDescription)")
        } else {
            print("✅ Saved “\(key)”")
        }
    }.resume()
}


extension CharacterSet {
    static let urlQueryValueAllowed: CharacterSet = {
        var set = CharacterSet.urlQueryAllowed
        set.remove(charactersIn: "&=?+/") // critical for form values
        return set
    }()
}

extension Font.TextStyle {
    func toUIFontTextStyle() -> UIFont.TextStyle {
        switch self {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .callout: return .callout
        case .caption: return .caption1
        case .caption2: return .caption2
        case .footnote: return .footnote
        default: return .body
        }
    }
}
extension View {
    @ViewBuilder
    func `if`<Content: View>(
        _ condition: Bool,
        transform: (Self) -> Content
    ) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}



func saveImageToServer(
    image: UIImage,
    imageName: String,

    completion: @escaping (Result<String, Error>) -> Void
) {
    // 1) Scale down to 400px max
    let resized = image.scaled(toMaxDimension: 400) ?? image
    
    // 2) Convert to JPEG
    guard let imageData = resized.jpegData(compressionQuality: 0.7) else {
        completion(.failure(NSError(domain: "", code: -1)))
        return
    }
    let imageString = imageData.base64EncodedString()
    guard let uploadURL = URL(string: "https://minitel.co.uk/utilities/saveimage.aspx") else {
        completion(.failure(NSError(domain: "", code: -1)))
        return
    }
    
    var request = URLRequest(url: uploadURL)
    request.httpMethod = "POST"
    request.addValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    
    // The server expects something like: "myImageName.pngimage=BASE64DATA"
    let postBody = "\(imageName).pngimage=\(imageString)"
    request.httpBody = postBody.data(using: .utf8)
    request.addValue("\(postBody.count)", forHTTPHeaderField: "Content-Length")
    
    URLSession.shared.dataTask(with: request) { _, response, error in
        if let error = error {
            completion(.failure(error))
            return
        }
        if let httpResp = response as? HTTPURLResponse,
           httpResp.statusCode == 200 {
            completion(.success(imageName))
        } else {
            completion(.failure(NSError(domain: "", code: -1)))
        }
    }.resume()
}

extension UIImage {
    /// Scale the image so its longest side is at most `maxDimension` (e.g. 400px).
    /// Maintains aspect ratio. Returns a new `UIImage`, or `nil` if something went wrong.
    func scaled(toMaxDimension maxDimension: CGFloat) -> UIImage? {
        let width = size.width
        let height = size.height
        
        // If it's already small enough, just return self
        guard max(width, height) > maxDimension else {
            return self
        }
        
        // Calculate new size to maintain aspect ratio
        let aspectRatio = width / height
        var newWidth: CGFloat
        var newHeight: CGFloat
        
        if width > height {
            // Landscape
            newWidth = maxDimension
            newHeight = maxDimension / aspectRatio
        } else {
            // Portrait
            newWidth = maxDimension * aspectRatio
            newHeight = maxDimension
        }
        
        // Create a new context to draw the scaled image
        let newSize = CGSize(width: newWidth, height: newHeight)
        UIGraphicsBeginImageContextWithOptions(newSize, false, 0.0)
        defer { UIGraphicsEndImageContext() }
        
        draw(in: CGRect(origin: .zero, size: newSize))
        
        // Extract the scaled image
        let scaledImage = UIGraphicsGetImageFromCurrentImageContext()
        return scaledImage
    }
}

func calculateDynamicHeight(for product: Product) -> CGFloat {
    let optionsCount = product.options.filter { $0.type == .option }.count
    let additionsCount = product.options.filter { $0.type == .addition }.count

    let optionsHeight = optionsCount > 0 ? CGFloat(optionsCount) * 30 + 20 : 0
    let additionsHeight = additionsCount > 0 ? CGFloat(additionsCount) * 30 + 20 : 0

    let nameHeight = product.name.heightForWidth(UIScreen.main.bounds.width - 30, font: .boldSystemFont(ofSize: 30))
    let descriptionHeight = product.description.heightForWidth(UIScreen.main.bounds.width - 30, font: .systemFont(ofSize: 15))

    let descriptionPadding: CGFloat = (optionsCount == 0 && !product.description.isEmpty) ? 80 : 20
    let staticHeight: CGFloat = product.imageURL.isEmpty ? 200 : 550

    return nameHeight + descriptionHeight + descriptionPadding + optionsHeight + additionsHeight + staticHeight
}
func calculateMiniDynamicHeight(for product: Product) -> CGFloat {
    let optionsCount = product.options.filter { $0.type == .option }.count
    let additionsCount = product.options.filter { $0.type == .addition }.count

    let optionsHeight = optionsCount > 0 ? CGFloat(optionsCount) * 30 + 20 : 0
    let additionsHeight = additionsCount > 0 ? CGFloat(additionsCount) * 30 + 20 : 0

    let nameHeight = product.name.heightForWidth(UIScreen.main.bounds.width - 30, font: .boldSystemFont(ofSize: 30))
    let descriptionHeight = product.description.heightForWidth(UIScreen.main.bounds.width - 30, font: .systemFont(ofSize: 15))

    let descriptionPadding: CGFloat = (optionsCount == 0 && !product.description.isEmpty) ? 80 : 20
    let staticHeight: CGFloat = product.imageURL.isEmpty ? 200 : 450

    let totalHeight = nameHeight + descriptionHeight + descriptionPadding + optionsHeight + additionsHeight + staticHeight
    return max(totalHeight, 700)
}
extension String {
    func heightForWidth(_ width: CGFloat, font: UIFont) -> CGFloat {
        let label = UILabel()
        label.numberOfLines = 0
        label.font = font
        label.text = self
        return label.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
    }
}

extension CategoryStyle {
    func next() -> CategoryStyle {
        switch self {
        case .fill: return .underline
        case .underline: return .dottedUnderline
        case .dottedUnderline: return .fill
        }
    }
}

