import SwiftUI
import Kingfisher

struct HistoryView: View {
    // MARK: - Properties
    @State private var orders: [Kitchen.KitchenOrder] = []
    @State private var isLoading = false
    @State private var hasMoreData = true  // assume we have more data until proven otherwise
    @State private var selectedOrder: Kitchen.KitchenOrder?

    // For pagination
    @State private var startIndex = 0
    let pageSize = 20

    // Which shop ID to load
    let shopId: Int
    
    // Computed property: group the orders by day (descending)
    private var groupedOrders: [(date: Date, dayOrders: [Kitchen.KitchenOrder])] {
        groupOrdersByDay(orders)
    }

    var body: some View {
        NavigationStack {
            List {
                // 1) For each date group, create a Section
                ForEach(groupedOrders, id: \.date) { (day, dayOrders) in
                    Section(
                        // 1) A custom header “Text” with desired style
                        header: Text(dayHeaderString(for: day))
                            .font(.headline)           // bigger text
                            .foregroundColor(.white)
                            .textCase(nil)          // prevent default UPPERCASE
                            .padding()
                            .background(Color.black) // black background behind header
                    ) {
                        // 2) Then the orders in that day
                        ForEach(dayOrders, id: \.self) { order in
                            DarkOrderRowView(order: order) {
                                selectedOrder = order
                            }
                        }
                    }
                }
                
                // 3) The "load more" row, only if we still expect more data
                if hasMoreData {
                    HStack {
                        Spacer()
                        ProgressView("Loading…")
                        Spacer()
                    }
                    // Trigger next page load on appear
                    .onAppear {
                        loadNextBatch()
                    }
                    .sheet(item: $selectedOrder) { theOrder in
                        // Provide your usual order detail view
                        // with callbacks if needed:
                        Kitchen.OrderDetailView(
                            order: theOrder,
                            onReady: {
                                // Mark order as ready
                            },
                            onComplete: {
                                // Mark order as complete
                            }
                        )
                    }
                }
            
                
            }
            .navigationTitle("Purchases")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(.black, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .onAppear {
                // Initial load if empty
                if orders.isEmpty {
                    loadNextBatch()
                }
            }
        }
    }

    // MARK: - Load Next Page
    private func loadNextBatch() {
        guard !isLoading && hasMoreData else { return }
        isLoading = true

        // e.g. …&shop=1&start=0&count=20
        let urlString =
            "https://minitel.co.uk/https/request?command=getOrdersHistoryWithItems" +
            "&shop=\(shopId)" +
            "&start=\(startIndex)" +
            "&count=\(pageSize)"
        
        guard let url = URL(string: urlString) else {
            print("Invalid URL: \(urlString)")
            isLoading = false
            return
        }
        
        // Fire request
        URLSession.shared.dataTask(with: url) { data, response, error in
            defer { isLoading = false }
            if let error = error {
                print("Error loading history:", error)
                return
            }
            guard let data = data,
                  let responseString = String(data: data, encoding: .utf8)
            else {
                print("No data or decoding error.")
                return
            }
            
            // Parse the response into [KitchenOrder]
            let newOrders = parseHistoryResponse(responseString)
            
            DispatchQueue.main.async {
                if newOrders.isEmpty {
                    // no more data
                    hasMoreData = false
                } else {
                    // append new data
                    orders += newOrders
                    // increment the start index by how many we got
                    startIndex += newOrders.count
                }
            }
        }
        .resume()
    }
    
    // MARK: - Parse Function
    private func parseHistoryResponse(_ response: String) -> [Kitchen.KitchenOrder] {
        // The server returns lines delimited by `$`
        // with fields separated by `|`, matching your .NET code.
        // Example row:
        //   orderId|name|status|basketDetails|deliveryTime|pickup|comment|pickupTime|phone|icon|addressLat|addressLng|orderLat|orderLng|eta$

        var results: [Kitchen.KitchenOrder] = []
        let rows = response.split(separator: "$", omittingEmptySubsequences: true)

        for row in rows {
            let parts = row.split(separator: "|", omittingEmptySubsequences: false)
            if parts.count < 9 { continue }

            // Match the same indexes you produce in your C# code
            let idString       = String(parts[0])  // orderId
            let nameString     = String(parts[1])  // name
            let statusString   = String(parts[2])  // status int
            let itemsString    = String(parts[3])  // basketDetails
            let deliveryTime   = String(parts[4])  // "04-05-2025 12:06"
            let pickupFlag     = String(parts[5])  // "1" or "0"
            let commentString  = String(parts[6])
            let pickupTime     = String(parts[7])
            let phone          = String(parts[8])
            let icon           = parts.count > 9  ? String(parts[9])  : ""
            
            // parse lat/lng if they exist
            var shopLat = 0.0
            var shopLng = 0.0
            var delLat  = 0.0
            var delLng  = 0.0
            var etaStr  = ""

            if parts.count > 10 {
                shopLat = Double(parts[10]) ?? 0
            }
            if parts.count > 11 {
                shopLng = Double(parts[11]) ?? 0
            }
            if parts.count > 12 {
                delLat = Double(parts[12]) ?? 0
            }
            if parts.count > 13 {
                delLng = Double(parts[13]) ?? 0
            }
            if parts.count > 14 {
                etaStr = String(parts[14])
            }

            let orderId     = Int(idString) ?? 0
            let statusInt   = Int(statusString) ?? 0
            let determinedStatus = computeStatusRaw(statusInt)
            let parsedItems = parseBasketDetails(itemsString)
            
            let order = Kitchen.KitchenOrder(
                id: orderId,
                customerName: nameString,
                status: determinedStatus,
                items: parsedItems,
                deliveryTime: deliveryTime.isEmpty ? nil : deliveryTime,
                pickup: (pickupFlag == "1"),
                rawStatus: statusInt,
                comment: commentString,
                pickupTime: pickupTime,
                phone: phone,
                shopIconURL: icon,
                shopLatitude: shopLat,
                shopLongitude: shopLng,
                deliveryLatitude: delLat,
                deliveryLongitude: delLng,
                eta: etaStr
            )
            results.append(order)
        }
        return results
    }
    
    // Example to parse basketDetails "3#Pizza #9.99--2#Chips #3.50"
    private func parseBasketDetails(_ raw: String) -> [Kitchen.OrderItem] {
        // each item chunk delimited by "--"
        var items: [Kitchen.OrderItem] = []
        let itemChunks = raw.components(separatedBy: "--")
        for chunk in itemChunks {
            let parts = chunk.split(separator: "#", omittingEmptySubsequences: false)
            if parts.count < 3 { continue }

            let qtyString   = String(parts[0]).trimmingCharacters(in: .whitespaces)
            let nameString  = String(parts[1]).trimmingCharacters(in: .whitespaces)
            let priceString = String(parts[2]).trimmingCharacters(in: .whitespaces)

            let quantity = Int(qtyString) ?? 0
            let priceEach = Double(priceString) ?? 0.0

            items.append(Kitchen.OrderItem(
                quantity: quantity,
                productName: nameString,
                priceEach: priceEach
            ))
        }
        return items
    }
    
    // Convert an int → one of your KitchenOrder.OrderStatus
    private func computeStatusRaw(_ statusInt: Int) -> Kitchen.OrderStatus {
        switch statusInt {
            case 3:       return .ready
            case 4:       return .inTransit
            case 5, 7:    return .completed
            case 1, 2:    return .active
            default:      return .active
        }
    }

    // MARK: - GROUPING LOGIC
    
    /// Group the orders by "day" of their deliveryTime, descending.
    private func groupOrdersByDay(_ all: [Kitchen.KitchenOrder])
        -> [(date: Date, dayOrders: [Kitchen.KitchenOrder])]
    {
        // 1) Filter out any with no date
        //    Return a tuple with "date" and "order" if parse succeeded
        let dated = all.compactMap { o -> (date: Date, order: Kitchen.KitchenOrder)? in
            guard let d = o.parseDateString(o.deliveryTime) else { return nil }
            return (date: d, order: o)
        }
        
        // 2) Sort descending by date
        let sorted = dated.sorted { $0.date > $1.date }

        // 3) Bucket them by "day" (00:00 that day)
        var results: [(date: Date, dayOrders: [Kitchen.KitchenOrder])] = []
        var currentDay: Date?
        var currentArray: [Kitchen.KitchenOrder] = []

        let cal = Calendar.current

        for (exactDate, order) in sorted {
            let day = cal.startOfDay(for: exactDate)
            
            if day != currentDay {
                // new day => push old group if it exists
                if let cday = currentDay, !currentArray.isEmpty {
                    results.append((date: cday, dayOrders: currentArray))
                }
                // reset
                currentDay = day
                currentArray = [order]
            } else {
                // same day => just append
                currentArray.append(order)
            }
        }
        
        // push the final group if any
        if let cday = currentDay, !currentArray.isEmpty {
            results.append((date: cday, dayOrders: currentArray))
        }
        
        return results
    }
    /// Return "Today" / "Yesterday" / or "dd-MM-yyyy"
    private func dayHeaderString(for day: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day) {
            return "Today"
        } else if cal.isDateInYesterday(day) {
            return "Yesterday"
        } else {
            let df = DateFormatter()
            df.dateFormat = "dd-MM-yyyy"
            return df.string(from: day)
        }
    }
}

struct DarkOrderRowView: View {
    let order: Kitchen.KitchenOrder
    let onTap: () -> Void
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // -- 1) Circular shop icon
            KFImage(URL(string: order.shopIconURL ?? ""))
                .placeholder {
                    Image(systemName: "photo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 30, height: 30)
                }
                .resizable()
                .scaledToFit()
                .frame(width: 36, height: 36)
                .clipShape(Circle())
                .background(Color.white)
                .cornerRadius(30)
                .padding(.top, 5)
            
            // -- 2) Main VStack: ID, Customer, Items, etc.
            VStack(alignment: .leading, spacing: 6) {
                // Top row: #ID + customer name
                HStack {
                    Image(systemName: (order.pickup ?? false) ? "bag" : "motorcycle")
                        .foregroundColor(.white)
                        .font(.subheadline)
                    Text("#\(String(order.id))")
                        .font(.headline)
                    
                    Text(formatName(order.customerName))
                        .fontWeight(.semibold)
                    
                    Spacer()
                    let diffMinutes = minutesDiffBetween(
                        deliveryTime: order.deliveryTime,
                        eta: order.eta
                    )
                    // e.g.
                    let bigDifference = (diffMinutes ?? 0) > 20
                    // If you still have your progress circle:
                    CircularProgressView(
                        pickupTime: order.pickupTime,
                        deliveryTime: order.deliveryTime,
                        eta: order.eta,
                        pickup: order.pickup ?? false,
                        bigDifference: bigDifference
                        
                    )
                    .frame(width: 50, height: 30)
                }
                .foregroundColor(.white)
                
                // ----------------------------------------------------
                // DELIVERY & ETA ROW:
                // ----------------------------------------------------
                if let shortDT = order.shortDeliveryTime {
                    
                    // 1) Figure out difference
                    let diffMinutes = order.differenceInMinutesBetweenDeliveryAndEta ?? 0
                    let bigDifference = (diffMinutes ?? 0) > 20
                    // ^ if absolute difference is needed:
                    // let bigDifference = abs(diffMinutes) > 15
                    
                   
                }
                
                // Items list
                ForEach(order.items) { item in
                    HStack {
                        Text("\(item.quantity)x")
                            .fontWeight(.bold)
                        Text(item.productName)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white.opacity(0.8))
                    .font(.subheadline)
                    .padding(.trailing, 60)
                }
            }
        }
        .frame(minHeight: 70)
        .padding(.vertical, 0)
        .background(Color(hex: "#161618"))
        .cornerRadius(8)
        .contentShape(Rectangle())
        .onTapGesture {
            onTap()
        }
    }
    
    private func formatName(_ name: String) -> String {
        let parts = name.split(separator: " ")
        guard let first = parts.first else { return name }
        if parts.count > 1, let lastInitial = parts.last?.first {
            return "\(first) \(lastInitial)."
        }
        return String(first)
    }
}


