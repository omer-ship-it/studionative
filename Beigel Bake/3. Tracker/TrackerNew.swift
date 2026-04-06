import SwiftUI
import MapKit
import Combine
import CoreLocation

// MARK: - Data Model
struct AnnotationLocation: Identifiable, Equatable {
    let id = UUID()
    var name: String
    var coordinate: CLLocationCoordinate2D
    var iconURL: String?
    
    static func == (lhs: AnnotationLocation, rhs: AnnotationLocation) -> Bool {
        lhs.id == rhs.id &&
        lhs.name == rhs.name &&
        lhs.coordinate.latitude == rhs.coordinate.latitude &&
        lhs.coordinate.longitude == rhs.coordinate.longitude &&
        lhs.iconURL == rhs.iconURL
    }
}



// Example response struct for decoding JSON of order details
// Adjust fields/types to match your API's actual response
struct OrderDetailsResponse: Decodable {
    struct Item: Decodable {
        let name: String
        let price: String        // or Double if your server sends numeric
        let quantity: Int
    }
    
    let items: [Item]
    let shippingCost: String    // or Double if your server sends numeric
    let discount: String        // or Double
    let finalTotal: String      // or Double
}

class trackerNewModel: ObservableObject {
    @Published var annotations: [AnnotationLocation] = []
    @Published var eta: String = ""       // e.g. "5 minutes"
    @Published var pickup: String = ""
    @Published var status: Int = 0        // e.g. 1,2,4,5
    
    // NEW: Published properties for invoice details
    @Published var items: [OrderItem] = []
    @Published var shippingCost: Double = 0.0
    @Published var discountAmount: Double = 0.0
    @Published var finalTotal: Double = 0.0
    private var order: Order

    
    private var cancellables = Set<AnyCancellable>()
    
    init(order: Order) {
           self.order = order
           // Optionally do something with `order` inside here
           // e.g. parse or store IDs, etc.
       }
    
    // MARK: - Existing fetch for Annotations & Status
    func fetchAnnotationsAndStatus() {
        guard let url = URL(string: "https://circuspizza.co.uk/tools/requests?command=getOrderStatus&orderId=\(order.orderId)") else {
            print("Invalid URL for orderId: \(orderId)")
            return
        }
        
        URLSession.shared.dataTaskPublisher(for: url)
            .map(\.data)
            .map { String(data: $0, encoding: .utf8) ?? "" }
            .receive(on: DispatchQueue.main)
            .sink { completion in
                switch completion {
                case .failure(let error):
                    print("Request failed with error: \(error)")
                case .finished:
                    break
                }
            } receiveValue: { [weak self] responseString in
                guard let self = self else { return }
                
                let components = responseString
                    .split(separator: "|", omittingEmptySubsequences: false)
                    .map { String($0) }
                
                guard components.count >= 11 else { return }
                
                // status
                if let parsedStatus = Int(components[1]) {
                    self.status = parsedStatus
                }
                
                // ETA + pickup time
                self.eta = components[2]
                self.pickup = components[3]
                
                var parsed: [AnnotationLocation] = []
                
                // Shop annotation
                if let shopLat = Double(components[7]),
                   let shopLng = Double(components[8]) {
                    parsed.append(
                        AnnotationLocation(
                            name: "Shop Location",
                            coordinate: CLLocationCoordinate2D(latitude: shopLat, longitude: shopLng),
                            iconURL: getBrandIcon()  // your remote icon
                        )
                    )
                }
                
                // Delivery annotation
                if let deliveryLat = Double(components[9]),
                   let deliveryLng = Double(components[10]) {
                    parsed.append(
                        AnnotationLocation(
                            name: "Delivery Location",
                            coordinate: CLLocationCoordinate2D(latitude: deliveryLat, longitude: deliveryLng),
                            iconURL: nil
                        )
                    )
                }
                
                self.annotations = parsed
            }
            .store(in: &cancellables)
    }
    
    // MARK: - New fetch for Order Items (example URL & JSON)
    func fetchOrderItems() {
        // Replace with your actual endpoint for item details
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=getItems&id=\(order.orderId)") else {
            print("Invalid URL for orderId: \(orderId)")
            return
        }
        print(url)
        URLSession.shared.dataTaskPublisher(for: url)
                   .map(\.data)
                   .map { String(data: $0, encoding: .utf8) ?? "" } // convert Data -> String
                   .receive(on: DispatchQueue.main)
                   .sink { completion in
                       switch completion {
                       case .failure(let error):
                           print("Failed to fetch order items: \(error)")
                       case .finished:
                           break
                       }
                   } receiveValue: { [weak self] responseString in
                       guard let self = self else { return }
                       // Example response:
                       // *1$Pizza Pepperoni - cheese$12.00$10.00$*2$Double Cheese$14.00$12.00$*deliveryFee$3.50*discount$2.00*|
                       
                       // 1) Split by '|'
                       let parts = responseString.split(separator: "|", omittingEmptySubsequences: false)
                       guard !parts.isEmpty else {
                           print("No data before '|' delimiter")
                           return
                       }
                       
                       let itemsPart = parts[0] // Everything before the '|'
                       // e.g. "*1$Pizza Pepperoni - cheese$12.00$10.00$*2$Double Cheese$14.00$12.00$*deliveryFee$3.50*discount$2.00*"
                       
                       // 2) Split by '*'
                       let segments = itemsPart.split(separator: "*", omittingEmptySubsequences: true)
                       // e.g. ["1$Pizza Pepperoni - cheese$12.00$10.00$", "2$Double Cheese$14.00$12.00$", "deliveryFee$3.50", "discount$2.00"]
                       
                       var parsedItems: [OrderItem] = []
                       var shipping: Double = 0.0
                       var discount: Double = 0.0
                       // finalTotal can be derived or set if your server includes it...
                       
                       for seg in segments {
                           // 3) Split each segment by '$'
                           // - item seg example: "1$Pizza Pepperoni - cheese$12.00$10.00$"
                           //   fields = ["1", "Pizza Pepperoni - cheese", "12.00", "10.00"]
                           // - shipping seg example: "deliveryFee$3.50"
                           //   fields = ["deliveryFee", "3.50"]
                           // - discount seg example: "discount$2.00"
                           //   fields = ["discount", "2.00"]
                           let fields = seg.split(separator: "$", omittingEmptySubsequences: true)
                           
                           // We can decide how many fields define an "item"
                           if fields.count >= 4,
                              let amountString = fields[safe: 0],
                              let nameString = fields[safe: 1],
                              let finalPriceString = fields[safe: 2],
                              let unitPriceString = fields[safe: 3],
                              let quantity = Int(amountString),
                              let finalPrice = Double(finalPriceString),
                              let unitPrice = Double(unitPriceString) {
                               
                               // This is presumably an item row
                               // 'quantity' = fields[0]
                               // 'name' = fields[1]  (which may have 'choices' appended)
                               // 'finalPrice' = fields[2]
                               // 'price' = fields[3]
                               // If you only want to store finalPrice or price, that’s your choice
                               
                               // Example: store finalPrice (which might be the actual cost
                               // after modifications?), or store unitPrice.
                               // We'll assume finalPrice is "price x quantity" or something.
                               
                               let orderItem = OrderItem(
                                   name: String(nameString),
                                   price: finalPrice,
                                   quantity: quantity
                               )
                               parsedItems.append(orderItem)
                               
                           } else if fields.count == 2 {
                               // Possibly "deliveryFee$3.50" or "discount$2.00"
                               let key = String(fields[0])
                               let value = String(fields[1])
                               
                               switch key {
                               case "deliveryFee":
                                   shipping = Double(value) ?? 0.0
                               case "discount":
                                   discount = Double(value) ?? 0.0
                               default:
                                   break
                               }
                           }
                       }
                       
                       // Update published vars
                       self.items = parsedItems
                       self.shippingCost = shipping
                       self.discountAmount = discount
                       
                       // If your server doesn't provide "finalTotal",
                       // you might calculate it: sum of items + shipping - discount
                       let itemsTotal = parsedItems.reduce(0.0) { partial, item in
                           partial + (item.price * Double(item.quantity))
                       }
                       let grandTotal = itemsTotal + shipping - discount
                       self.items = parsedItems
                       self.shippingCost = shipping
                       self.discountAmount = discount
                       self.finalTotal = grandTotal
                   }
                   .store(in: &self.cancellables)
           }
       }
// MARK: - AppleMapsView
struct AppleMapsView: View {
    @ObservedObject var tracker: trackerNewModel
    @State private var region: MKCoordinateRegion = MKCoordinateRegion()
    
    var body: some View {
        Map(coordinateRegion: $region, annotationItems: tracker.annotations) { location in
            MapAnnotation(coordinate: location.coordinate) {
                annotationView(for: location)
            }
        }
        .onAppear {
            if !tracker.annotations.isEmpty {
                region = boundingRegion(for: tracker.annotations.map { $0.coordinate })
            }
        }
        .onChange(of: tracker.annotations) { newAnnotations in
            region = boundingRegion(for: newAnnotations.map { $0.coordinate })
        }
    }
    
    @ViewBuilder
    private func annotationView(for location: AnnotationLocation) -> some View {
        if let iconURL = location.iconURL, let url = URL(string: iconURL) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .empty:
                    ProgressView()
                        .frame(width: 30, height: 30)
                case .success(let image):
                    image.resizable()
                        .scaledToFill()
                        .frame(width: 30, height: 30)
                        .clipShape(Circle())
                        .shadow(radius: 3)
                case .failure:
                    Circle()
                        .fill(Color.gray)
                        .frame(width: 30, height: 30)
                @unknown default:
                    EmptyView()
                }
            }
        } else {
            Circle()
                .fill(getColor(forKey: "buttonColor", defaultColor: .black))
                .frame(width: 20, height: 20)
                .overlay(Circle().stroke(Color.white, lineWidth: 2))
                .shadow(radius: 2)
        }
    }
}

struct TrackingView: View {
    @StateObject private var tracker: trackerNewModel
    @State private var showInvoiceSheet = false
    @State var currentOrder: Order? = nil
    @State private var fetchTimer: Timer?

    @Environment(\.presentationMode) var presentationMode
    // If you're using NavigationStack, you'd use @Environment(\.dismiss) var dismiss
    init(order: Order) {
            // Here we create our tracker instance with the order
            _tracker = StateObject(wrappedValue: trackerNewModel(order: order))
        }
 
    // Convert status to progress
    private var progress: CGFloat {
        switch tracker.status {
        case 1:
            return 0.25
        case 2, 3:
            return 0.5
        case 4:
            return calculateDynamicProgress()
        case 5:
            return 1.0
        default:
            return 0.0
        }
    }
    
    private func calculateDynamicProgress() -> CGFloat {
        guard
            let pickupTime = parseDate(from: tracker.pickup),
            let deliveryTime = parseDate(from: tracker.eta)
        else {
            return 0.5
        }
        
        let totalInterval = deliveryTime.timeIntervalSince(pickupTime)
        let elapsedInterval = Date().timeIntervalSince(pickupTime)
        
        let dynamicProgress = min(max(elapsedInterval / totalInterval, 0), 1)
        
        // map 0–1 to 0.5–1.0
        return 0.5 + dynamicProgress * 0.5
    }
    
    // Convert status to display text
    private var statusText: String {
        switch tracker.status {
        case 1:
            return "Order’s in – something tasty’s heading your way!"
        case 2:
            return "Super! Courier assigned"
        case 4:
            return "Done! Your order is ready and being delivered now"
        case 5:
            return "Done! Your order’s been delivered"
        default:
            return ""
        }
    }
    
    // MARK: - Body
    var body: some View {
        GeometryReader { geometry in
            // ZStack so we can layer the map, progress circle, etc.
            ZStack {
                
                // 1) Main VStack: top Map, bottom panel
                VStack(spacing: 0) {
                    // TOP: Map
                    AppleMapsView(tracker: tracker)
                        .frame(height: geometry.size.height * 0.5 + 100)
                        .edgesIgnoringSafeArea(.top)
                    
                    // BOTTOM: White panel
                    VStack {
                        Text(statusText)
                            .appFont(size: 16, weight: .regular)
                            .multilineTextAlignment(.center)
                    }
                    .frame(width: geometry.size.width, height: geometry.size.height * 0.5)
                    .background(Color.white)
                }
                
                // 2) The large circle with progress ring
                Circle()
                    .fill(Color.white)
                    .frame(width: 250, height: 250)
                    .overlay(
                        ZStack {
                            // Gray ring
                            Circle()
                                .trim(from: 0.02, to: 0.98)
                                .stroke(
                                    Color.gray.opacity(0.2),
                                    style: StrokeStyle(lineWidth: 20, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .padding(20)
                            
                            // Green progress ring
                            Circle()
                                .trim(from: 0.02, to: 0.02 + progress * 0.96)
                                .stroke(
                                    Color.green,
                                    style: StrokeStyle(lineWidth: 20, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .padding(20)
                            
                            // Center text
                            VStack(spacing: 0) {
                                // Center text
                                VStack(spacing: 0) {
                                    if tracker.status == 5 {
                                        // Status = 5 → "Delivered"
                                        Text("Delivered")
                                            .font(.system(size: 30, weight: .bold))
                                    }
                                    else if let etaDate = parseDate(from: tracker.eta) {
                                        let now = Date()
                                        let minutes = Int(etaDate.timeIntervalSince(now) / 60)
                                        
                                        // If status < 4, show a dynamic range like "40–50 Minutes"
                                        if tracker.status < 4 {
                                            if minutes <= 0 {
                                                // Already overdue
                                                Text("Soon")
                                                    .font(.system(size: 40, weight: .bold))
                                                Text("Arriving shortly")
                                                    .appFont(size: 14, weight: .regular)
                                                
                                            } else if minutes < 60 {
                                                // 1-hour or less → show "lower–upper" minutes range
                                                let lowerBound = Int(ceil(Double(minutes) / 10.0) * 10.0)
                                                let upperBound = lowerBound + 10
                                                Text("\(lowerBound)–\(upperBound)")
                                                    .font(.system(size: 40, weight: .bold))
                                                Text("Minutes")
                                                    .appFont(size: 14, weight: .regular)
                                                Text("until delivery")
                                                    .appFont(size: 14, weight: .regular)
                                                
                                            } else {
                                                // Over 60 minutes → 2 lines: e.g. "Today" / "at 19:30"
                                                let (dayStr, timeStr) = dayAndTime(for: etaDate)
                                                Text(dayStr)
                                                    .font(.system(size: 32, weight: .bold))
                                                Text("at \(timeStr)")
                                                    .appFont(size: 14, weight: .regular)
                                            }
                                            
                                        } else {
                                            // status >= 4:
                                            // - If minutes <= 30 → show e.g. "27 Minutes"
                                            // - If minutes > 30 → might show day/time if >60 min
                                            // - If minutes < 0 → "Soon"
                                            if minutes < 0 {
                                                Text("Soon")
                                                    .font(.system(size: 40, weight: .bold))
                                                Text("Arriving shortly")
                                                    .appFont(size: 14, weight: .regular)
                                                
                                            } else if minutes <= 30 {
                                                Text("\(minutes)")
                                                    .font(.system(size: 40, weight: .bold))
                                                Text("Minutes")
                                                    .appFont(size: 14, weight: .regular)
                                                Text("until delivery")
                                                    .appFont(size: 14, weight: .regular)
                                                
                                            } else if minutes > 60 {
                                                // Over an hour → 2 lines: "Today" / "at 19:30"
                                                let (dayStr, timeStr) = dayAndTime(for: etaDate)
                                                Text(dayStr)
                                                    .font(.system(size: 32, weight: .bold))
                                                Text("at \(timeStr)")
                                                    .appFont(size: 14, weight: .regular)
                                                
                                            } else {
                                                // e.g. 31–60 minutes → just HH:mm
                                                Text(formattedHourMinute(from: etaDate))
                                                    .font(.system(size: 40, weight: .bold))
                                                Text("Delivery")
                                                    .appFont(size: 14, weight: .regular)
                                            }
                                        }
                                    }
                                    else {
                                        // No valid date at all
                                        Text("No ETA")
                                            .font(.system(size: 30, weight: .bold))
                                    }
                                }
                            }
                        }
                    )
                    .position(
                        x: geometry.size.width / 2,
                        y: geometry.size.height * 0.5 + 100
                    )
                
                // 3) Two icons (Chat & Invoice) below the circle
                HStack {
                    // Left - chat
                    Button {
                        openWhatsApp()
                    } label: {
                        Image(systemName: "message.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.black)
                            .padding()
                            .background(Circle().fill(Color.gray.opacity(0.2)))
                    }

                    Spacer()

                    // Right - invoice
                    Button {
                        showInvoiceSheet.toggle()
                    } label: {
                        Image(systemName: "doc.text.fill")
                            .font(.system(size: 18))
                            .foregroundColor(.black)
                            .padding()
                            .background(Circle().fill(Color.gray.opacity(0.2)))
                    }
                }
                .padding(.horizontal, 15)
                // Position them below the circle
                .position(
                    x: geometry.size.width / 2,
                    y: (geometry.size.height * 0.5 + 100) + 130
                )
                
                // 4) Back button in top-left corner
                VStack {
                    HStack {
                        Button {
                            // Dismiss or pop
                            // If using NavigationView + presentationMode:
                            self.presentationMode.wrappedValue.dismiss()
                            // If using NavigationStack:
                            // dismiss()
                        } label: {
                            Image(systemName: "chevron.left")
                                .foregroundColor(.black)
                                .padding(10)
                                .background(Circle().fill(Color.gray.opacity(0.4)))
                        }
                        Spacer()
                    }
                    Spacer()
                }
                .padding(.top, 50)
                .padding(.leading, 10)
                
            } // End of ZStack
            .edgesIgnoringSafeArea(.top)
        }
        .onAppear(){
            // Example: fetch items
            tracker.fetchOrderItems()
        }
        .sheet(isPresented: $showInvoiceSheet) {
            // Example InvoiceSheetView, passing the data from tracker
            InvoiceSheetView(
                orderId: orderId,
                deliveryDate: Date(),
                deliveryAddress: "EC2A 2P Appold Street",
                phoneNumber: "07522552608",
                orderStatus: "Delivered",
                totalAmount: 23.20,
                items: tracker.items,
                shippingLabel: "Shipping: EC2A 2AP",
                shippingCost: tracker.shippingCost,
                discountAmount: tracker.discountAmount,
                finalTotal: tracker.finalTotal
            )
        }
        .navigationBarHidden(true)
        .onAppear {
                  // Fetch once right away
                  tracker.fetchAnnotationsAndStatus()
                  
                  // Schedule the timer to repeat every 20s
                  fetchTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { _ in
                      tracker.fetchAnnotationsAndStatus()
                  }
              }
              .onDisappear {
                  // Invalidate the timer so it doesn’t keep firing
                  fetchTimer?.invalidate()
                  fetchTimer = nil
              }
    }
    
    private func dayAndTime(for date: Date) -> (String, String) {
        let calendar = Calendar.current

        // 1) Determine "Today", "Tomorrow", or e.g. "Thu 03/06"
        let dayFormatter = DateFormatter()
        if calendar.isDateInToday(date) {
            dayFormatter.dateFormat = "'Today'"
        }
        else if calendar.isDateInTomorrow(date) {
            dayFormatter.dateFormat = "'Tomorrow'"
        }
        else {
            dayFormatter.dateFormat = "EEE dd/MM"  // e.g. "Thu 03/06"
        }
        let dayString = dayFormatter.string(from: date)
        
        // 2) Format time as HH:mm
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"
        let timeString = timeFormatter.string(from: date)

        return (dayString, timeString)  // e.g. ("Today", "19:30")
    }
    
    private func formattedDayTime(for date: Date) -> String {
        let calendar = Calendar.current
        
        // We can use isDateInToday/isDateInTomorrow
        if calendar.isDateInToday(date) {
            // e.g. "Today at 19:20"
            return "Today at \(formattedHourMinute(from: date))"
        }
        else if calendar.isDateInTomorrow(date) {
            // e.g. "Tomorrow at 20:20"
            return "Tomorrow at \(formattedHourMinute(from: date))"
        }
        else {
            // e.g. "Thu 03/06 at 20:20"
            let dayFormatter = DateFormatter()
            dayFormatter.dateFormat = "EEE dd/MM"
            
            return "\(dayFormatter.string(from: date)) at \(formattedHourMinute(from: date))"
        }
    }
    // MARK: - Helper methods
    private func parseDate(from eta: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d/yyyy h:mm:ss a" // match your server format
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        return formatter.date(from: eta)
    }
    
    private func formattedHourMinute(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = TimeZone.current
        return formatter.string(from: date)
    }
    
    private func roundUpToNearestFiveMinutes(_ date: Date) -> Date {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.minute, .hour, .day, .month, .year], from: date)
        guard let minute = components.minute else { return date }
        
        let rounded = Int(ceil(Double(minute) / 5.0) * 5)
        let finalMins = rounded % 60
        
        var newComponents = components
        newComponents.minute = finalMins
        return calendar.date(from: newComponents) ?? date
    }
    
    // MARK: - Open Chat (WhatsApp)
    private func openWhatsApp() {
        let phoneNumber = "447522552608"
        let urlString = "https://wa.me/\(phoneNumber)"
        
        guard let url = URL(string: urlString) else { return }
        UIApplication.shared.open(url)
    }
}


struct OrderItem: Identifiable {
    let id = UUID()
    let name: String
    let price: Double
    let quantity: Int
}

struct InvoiceSheetView: View {
    // MARK: - Inputs
    let orderId: String
    let deliveryDate: Date
    let deliveryAddress: String
    let phoneNumber: String
    let orderStatus: String
    let totalAmount: Double
    let items: [OrderItem]
    
    /// Shipping left label (e.g. "Shipping: EC2A 2AP")
    let shippingLabel: String
    
    /// Shipping price on the right (e.g. 7.20)
    let shippingCost: Double
    
    let discountAmount: Double
    let finalTotal: Double
    
    // MARK: - Body
    var body: some View {
        VStack(spacing: 0) {
            
            // Scrollable content above the button
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    
                    // MARK: - Gray top area (delivery date + order ID)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(formattedDeliveryDate(deliveryDate))
                            .appFont(size: 16, weight: .regular)
                            .foregroundColor(.white)
                        
                        Text("Order \(orderId)")
                            .appFont(size: 20, weight: .semibold)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gray)
                    
                    
                    // MARK: - Delivery section
                    Section {
                        Text("Delivery")
                            .appFont(size: 16, weight: .semibold)
                        
                        // Location row
                        HStack(spacing: 8) {
                            Image(systemName: "mappin.and.ellipse")
                            Text(deliveryAddress)
                        }
                        .appFont(size: 14, weight: .regular)
                        
                        // Phone row
                        HStack(spacing: 8) {
                            Image(systemName: "phone.fill")
                            Text(phoneNumber)
                        }
                        .appFont(size: 14, weight: .regular)
                    }
                    .padding(.horizontal)
                    
                    // MARK: - Order status
                    Section {
                        Text("Order status")
                            .appFont(size: 16, weight: .semibold)
                        
                        HStack(spacing: 8) {
                            Image(systemName: "shippingbox.fill")
                            Text(orderStatus)
                        }
                        .appFont(size: 14, weight: .regular)
                    }
                    .padding(.horizontal)
                    
                    // MARK: - Total in ILS
                    Section {
                        Text("Total in ILS")
                            .appFont(size: 16, weight: .semibold)
                        
                        HStack(spacing: 8) {
                            Image(systemName: "bag.fill")
                            Text("\(finalTotal, specifier: "%.2f")")
                        }
                        .appFont(size: 14, weight: .regular)
                    }
                    .padding(.horizontal)
                    
                    // MARK: - Your order (4-column layout)
                    Section {
                        Text("Your order")
                            .appFont(size: 20, weight: .semibold)
                        
                        // Table rows (Name | Price | Amount | Total)
                        ForEach(items) { item in
                            HStack {
                                // 1) Name - flexible
                                Text(item.name)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                
                                // 2) Price - fixed width, right aligned
                                Text("£\(item.price, specifier: "%.2f")")
                                    .frame(width: 60, alignment: .trailing)
                                
                                // 3) Amount - fixed width, right aligned, with "xN"
                                Text("x\(item.quantity)")
                                    .frame(width: 40, alignment: .trailing)
                                
                                // 4) Total - fixed width, right aligned
                                Text("£\(item.price * Double(item.quantity), specifier: "%.2f")")
                                    .frame(width: 60, alignment: .trailing)
                            }
                            .appFont(size: 14, weight: .regular)
                        }
                        
                        Divider().padding(.vertical, 2)
                        
                        // Shipping row
                        HStack {
                               Text(shippingLabel) // e.g. "Shipping: EC2A 2AP"
                               Spacer()
                               Text("£\(shippingCost, specifier: "%.2f")")
                           }
                           .appFont(size: 14)
                           
                           // Discount row (ONLY if discount != 0)
                           if discountAmount != 0 {
                               HStack {
                                   Text("Discount:")
                                   Spacer()
                                   Text("£\(discountAmount, specifier: "%.2f")")
                               }
                               .appFont(size: 14)
                           }
                           
                           // Final total row
                          
                       }
                       .padding(.horizontal)
                    
                    Spacer(minLength: 40)
                }
            }
            
            // MARK: - Bottom "Contact support" button
            Button("Contact support") {
                openWhatsApp()
            }
            .foregroundColor(.black)
            .padding()
            .frame(maxWidth: .infinity)
            .background(Color.gray.opacity(0.2))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 16)
            .padding(.bottom, 0)
            .appFont(size: 16, weight: .regular)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Helper to format date as "26 May 2025 AT 12:36"
    private func formattedDeliveryDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM yyyy 'AT' HH:mm"
        return formatter.string(from: date)
    }
    
    // MARK: - WhatsApp opener
    private func openWhatsApp() {
        // Adjust phoneNumber if needed (remove '+')
        let phoneNumber = "447522552608"
        let urlString = "https://wa.me/\(phoneNumber)"
        
        guard let url = URL(string: urlString) else { return }
        UIApplication.shared.open(url)
    }
}

// MARK: - Bounding Region Utility
func boundingRegion(
    for coordinates: [CLLocationCoordinate2D],
    paddingMultiplier: Double = 2.2,
    verticalOffsetMeters: CLLocationDistance = 350
) -> MKCoordinateRegion {
    guard !coordinates.isEmpty else {
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 51.5074, longitude: -0.1278),
            span: MKCoordinateSpan(latitudeDelta: 0.15, longitudeDelta: 0.15)
        )
    }
    
    let latitudes = coordinates.map { $0.latitude }
    let longitudes = coordinates.map { $0.longitude }
    
    let maxLat = latitudes.max() ?? 0
    let minLat = latitudes.min() ?? 0
    let maxLon = longitudes.max() ?? 0
    let minLon = longitudes.min() ?? 0
    
    var latDelta = (maxLat - minLat)
    var lonDelta = (maxLon - minLon)
    
    if latDelta == 0 { latDelta = 0.05 }
    if lonDelta == 0 { lonDelta = 0.05 }
    
    latDelta *= paddingMultiplier
    lonDelta *= paddingMultiplier
    
    let center = CLLocationCoordinate2D(
        latitude: (maxLat + minLat) / 2,
        longitude: (maxLon + minLon) / 2
    )
    
    let region = MKCoordinateRegion(
        center: center,
        span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
    )
    
    // Adjust center downward
    let adjustedCenter = CLLocation(latitude: center.latitude, longitude: center.longitude)
        .coordinateWithOffset(latitudeMeters: -verticalOffsetMeters, longitudeMeters: 0)
    
    return MKCoordinateRegion(center: adjustedCenter, span: region.span)
}

// MARK: - CLLocation offset extension
extension CLLocation {
    func coordinateWithOffset(latitudeMeters: CLLocationDistance,
                              longitudeMeters: CLLocationDistance) -> CLLocationCoordinate2D {
        let region = MKCoordinateRegion(center: coordinate,
                                        latitudinalMeters: abs(latitudeMeters),
                                        longitudinalMeters: abs(longitudeMeters))
        
        let latDelta = latitudeMeters >= 0 ? region.span.latitudeDelta : -region.span.latitudeDelta
        let lonDelta = longitudeMeters >= 0 ? region.span.longitudeDelta : -region.span.longitudeDelta
        
        return CLLocationCoordinate2D(
            latitude: coordinate.latitude + latDelta,
            longitude: coordinate.longitude + lonDelta
        )
    }
}

