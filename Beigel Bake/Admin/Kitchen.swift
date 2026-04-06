import SwiftUI
import Combine
import CoreLocation
import Kingfisher
import UIKit
import AVFoundation

struct Kitchen: View {
    // MARK: - Enums
    enum OrderStatus: String, CaseIterable {
        case active = "Active"
        case inTransit = "In transit"
        case future = "Future"
        case completed = "Completed"
        case ready = "Ready"
    }
    
    // MARK: - Models
    struct OrderItem: Identifiable, Hashable {
        let id = UUID()
        let quantity: Int
        let productName: String
        let priceEach: Double
    }
    
    struct KitchenOrder: Identifiable, Hashable {
        let id: Int
        var customerName: String
        var status: OrderStatus
        var items: [OrderItem]
        var deliveryTime: String?
        var pickup: Bool?
        var rawStatus: Int
        var comment: String
        var pickupTime: String?
        var phone: String
        var shopIconURL: String?
        
        var shopLatitude: Double?
        var shopLongitude: Double?
        var deliveryLatitude: Double?
        var deliveryLongitude: Double?
        var eta: String?
        var address: String?
    }
    
    private var performanceToday: Int {
        // 1) Grab only .completed orders that are from “today”
        let todaysCompleted = orders.filter { o in
            o.status == .completed && isOrderToday(o)
        }
        
        // 2) If no completed orders, define performance as 100% (or 0%, your call)
        guard !todaysCompleted.isEmpty else {
            return 100
        }
        
        // 3) Among those completed orders, count how many are "not delayed."
        //    "Not delayed" means either:
        //       - It's a pickup (ignore big difference), OR
        //       - It's a delivery with difference < 20 minutes (including negative),
        //         i.e. we only consider it "delayed" if diff >= 20
        let notDelayedCount = todaysCompleted.filter { order in
            // If pickup => automatically “not delayed”
            if order.pickup == true {
                return true
            }
            
            // Otherwise, for a delivery, check the difference
            if let diff = order.differenceInMinutesBetweenDeliveryAndEta {
                // If `diff` is 20 or greater, that means `deliveryTime` is 20+ minutes later than `eta` (delayed).
                // So "not delayed" is diff < 20
                return diff < 20
            }
            
            // If we can't parse times, treat as not delayed or delayed?
            // Let’s treat unparseable as not delayed:
            return true
        }.count
        
        // 4) Convert to a percentage from 0..100
        let ratio = Double(notDelayedCount) / Double(todaysCompleted.count)
        let percentage = ratio * 100.0
        
        // 5) Return as an integer
        return Int(percentage.rounded())
    }

    
    // MARK: - Properties
    @State private var selectedStatus: OrderStatus = .active
    @State private var orders: [KitchenOrder] = []
    @State private var searchText: String = ""
    @FocusState private var searchFieldFocused: Bool
    @State private var showDebugImage = false
    @State private var debugImage: UIImage? = nil
    @State private var showInvoiceSheet = false
    @State private var invoiceOrder: KitchenOrder? = nil
    @State private var previouslyFetchedOrderIDs = Set<Int>()
    @State private var audioPlayer: AVAudioPlayer?
    @State private var shopId: String = ""
    @Environment(\.horizontalSizeClass) private var hSizeClass
    @State private var didInitialLoad = false
    @State private var lastStatusForOrder: [Int : OrderStatus] = [:]
    @State private var skipNextParse = false
    @State private var selectedKitchenOrder: KitchenOrder?
    @EnvironmentObject var appState: AppState
    @State private var showingOrderDetail = false
    @State private var showProductSheet = false
    @State private var products: [Product] = []
    
    // For the refresh timer
    let refreshTimer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()
    @State private var showRestaurantClosedScreen = false
    @State private var closedMessage: String = "We ran out of dough. We'll be back tomorrow.\nStay fabulous x"
    // The new property to present your settings sheet
    @State private var showSettingsSheet = false
    
    // MARK: - Computed
    private var isPhone: Bool { hSizeClass == .compact }
    private var isSearching: Bool {
        !searchText.isEmpty || searchFieldFocused
    }
    private var orderCountsByStatus: [OrderStatus: Int] {
        Dictionary(grouping: orders, by: { $0.status }).mapValues { $0.count }
    }
    
    // The "invoice view" used for printing
    private var invoiceCard: AnyView {
        if let order = invoiceOrder {
            return AnyView(InvoiceViewKitchen(order: order))
        } else {
            return AnyView(EmptyView())
        }
    }

    // MARK: - BODY
    var body: some View {
        GeometryReader { geometry in
            NavigationStack {
                if isPhone {
                    // ----------------------------------
                    // MARK: - iPhone Layout
                    // ----------------------------------
                    phoneLayout
                        // Force dark mode
                        .preferredColorScheme(.dark)
                    
                } else {
                    // ----------------------------------
                    // MARK: - iPad Layout
                    // ----------------------------------
                    iPadLayout(geometry: geometry)
                    // Ensure we have a .navigationTitle and .toolbar
                        .navigationTitle(navigationBarTitleText)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            // Leading button
                            ToolbarItem(placement: .navigationBarLeading) {
                                Button {
                                    fetchProducts(shopId: shopId, userId: userId)
                                    showProductSheet = true
                                } label: {
                                    Image(systemName: "storefront")
                                        .font(.subheadline)
                                        .foregroundColor(.black)
                                }
                            }
                            
                            // Principal title
                            ToolbarItem(placement: .principal) {
                                Text(navigationBarTitleText)
                                    .font(.headline)
                                    .foregroundColor(.black)
                            }
                            
                            // Trailing button (e.g. clock icon)
                            ToolbarItem(placement: .navigationBarTrailing) {
                                Button {
                                    showSettingsSheet = true
                                } label: {
                                    Image(systemName: "clock")
                                        .font(.subheadline)
                                        .foregroundColor(.black)
                                }
                            }
                        }
                }
            }
        }
        .navigationViewStyle(.stack)  // you can use this if you want to avoid sidebars on iPad
        // Show debug snapshot if needed
        .sheet(isPresented: $showDebugImage) {
            if let debugImage = debugImage {
                VStack {
                    Text("Snapshot Debug")
                        .foregroundColor(getBrandColor())
                        .font(.headline)
                        .padding()
                    Image(uiImage: debugImage)
                        .resizable()
                        .scaledToFit()
                        .padding()
                }
            }
        }
        // Show invoice sheet if needed
        .sheet(isPresented: $showInvoiceSheet) {
            if let order = invoiceOrder {
                InvoiceViewKitchen(order: order)
            }
        }
        .fullScreenCover(isPresented: $showRestaurantClosedScreen) {
            RestaurantClosedView(
                closedMessage: $closedMessage
            )
        }
        // Hidden invoice view (for snapshot printing)
        .overlay(
            invoiceCard
                .frame(width: 400)
                .hidden()
        )
        // Present your new settings sheet
        .sheet(isPresented: $showSettingsSheet) {
            ShopSettingsView()
        }
        // The .sheet for showing the detail of a tapped order
        .sheet(item: $selectedKitchenOrder) { kitchenOrder in
            OrderDetailView(
                order: kitchenOrder,
                onReady: {
                    invoiceOrder = kitchenOrder
                    prefetchImagesThenCaptureSnapshot(order: kitchenOrder)
                    // 1) Skip re-parse next cycle
                    skipNextParse = true

                    // 2) Update remote status to 3
                    updateOrderStatus(orderId: kitchenOrder.id, status: 3)

                    // 3) Immediately update local array
                    if let idx = orders.firstIndex(where: { $0.id == kitchenOrder.id }) {
                        orders[idx].rawStatus = 3
                        orders[idx].status = .ready
                    }
                },
                onComplete: {
                    // 1) Skip re-parse next cycle
                    skipNextParse = true

                    // 2) Update remote status to 5
                    updateOrderStatus(orderId: kitchenOrder.id, status: 5)

                    // 3) Immediately update local array
                    if let idx = orders.firstIndex(where: { $0.id == kitchenOrder.id }) {
                        orders[idx].rawStatus = 5
                        orders[idx].status = .completed
                    }

                    // 4) Optionally switch the status tab to .completed
                    selectedStatus = .completed
                }
            )
        }
        .sheet(isPresented: $showProductSheet) {
            NavigationView {
                List(products) { product in
                    ProductRowView(product: product) {
                        toggleProductStatus(product)
                    }
                }
                .navigationTitle("Products")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") {
                            showProductSheet = false
                        }
                    }
                }
            }
        }
        .onAppear {
            print(getIconInvoice())
            print(UserDefaults.standard.string(forKey: "iconInvoice") ?? "")
            fetchOrders() }
        .onReceive(refreshTimer) { _ in fetchOrders() }
    }
    
    
    private func toggleProductStatus(_ product: Product) {
        let newStatus = product.status == 0 ? 1 : 0
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=updateProductField&field=status&value=\(newStatus)&productId=\(product.id)&shop=\(shopId)") else {
            return
        }

        URLSession.shared.dataTask(with: url) { _, _, _ in
            DispatchQueue.main.async {
                withAnimation {
                    product.status = newStatus
                }
            }
        }.resume()
    }
    
    struct ProductRowView: View {
        @ObservedObject var product: Product
        var onToggle: () -> Void

        var body: some View {
            HStack {
                KFImage(URL(string: product.imageURL))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 50, height: 50)
                    .cornerRadius(8)

                VStack(alignment: .leading) {
                    Text(product.name)
                        .font(.headline)
                    Text("£\(product.price, specifier: "%.2f")")
                        .font(.subheadline)
                    Text(product.status == 0 ? "Frozen" : "Active")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }
            .padding(.vertical, 4)
            .opacity(product.status == 0 ? 0.4 : 1.0)
            .swipeActions {
                Button {
                    onToggle()
                } label: {
                    Text(product.status == 0 ? "Unfreeze" : "Freeze")
                }
                .tint(product.status == 0 ? .green : .red)
            }
        }
    }
    
    private func fetchProducts(shopId: String, userId: String) {
        let urlString = "https://minitel.co.uk/https/request?command=getProductsShop&orderid=&shop=\(shopId)&userid=\(userId)&minitel=0"

        guard let url = URL(string: urlString) else { return }

        URLSession.shared.dataTask(with: url) { data, _, error in
            guard let data = data,
                  let responseString = String(data: data, encoding: .utf8) else { return }

            let productStrings = responseString.split(separator: "$").map(String.init)
            var products: [Product] = []

            for row in productStrings {
                let parts = row.split(separator: "|", omittingEmptySubsequences: false).map(String.init)

                if parts.count >= 8 {
                    let id = Int(parts[0]) ?? 0
                    let name = parts[1]
                    let price = Double(parts[2]) ?? 0.0
                    let imageURL = parts[3]
                    let category = parts[4]
                    let description = parts[5]
                    let optionsRaw = parts[6]
                    let status = Int(parts[7]) ?? 1

                    let product = Product(
                        id: id,
                        name: name,
                        description: description,
                        price: price,
                        imageURL: imageURL,
                        status: status,
                        category: category,
                        options: [], // You can parse optionsRaw if needed
                        amount: 1,
                        popular: "",
                        diet: "",
                        maxAmount: nil,
                        oneTime: nil,
                        deliveryDiscount: nil
                    )

                    products.append(product)
                }
            }

            DispatchQueue.main.async {
                self.products = products
            }
        }.resume()
    }
    // MARK: - PHONE LAYOUT
    private var phoneLayout: some View {
        ZStack {
            // Black background
            Color.black.ignoresSafeArea()
            
            List {
                // --------------------------------
                // 1) SHOW "PERFORMANCE" HEADER IF
                //    searchText IS EMPTY
                // --------------------------------
                if searchText.isEmpty {
                    Section {
                        // This can be empty if you just want a header
                    } header: {
                        VStack(spacing: 3) {
                            Text("Today")
                                .font(.subheadline)
                                .padding(.top, -20)
                                .foregroundColor(.black)
                            
                            Text(headerTitleText)
                                .font(.system(size: 40, weight: .bold))
                                .foregroundColor(.black)
                            
                             // e.g. "2(£19.99)"
                            Text("\(performanceToday)%")
                                .font(.headline)
                                .foregroundColor(.black)
                            
                            NavigationLink {
                                HistoryView(shopId: 1)
                                    
                            } label: {
                                Text("Purchases")
                                    .font(.subheadline)
                                    .bold()
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 30)
                                            .fill(Color(.systemGray4).opacity(1.0))
                                    )
                            }
                            .padding(.top, 10)
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, 30)
                            .background(Color.black)
                        }
                        .background(Color.black)
                    }
                    // Hide row separators or row backgrounds on this section if desired:
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listSectionSeparator(.hidden, edges: .all)
                    .background(.black)
                }
                
                // --------------------------------
                // 2) SHOW ORDER SECTIONS
                //    (filter by searchText on ID)
                // --------------------------------
                ForEach(OrderStatus.allCases, id: \.self) { st in
                    let filtered = orders.filter { order in
                        order.status == st &&
                        (searchText.isEmpty ||
                         String(order.id).contains(searchText))
                    }
                    
                    if !filtered.isEmpty {
                        Section(header: Text("\(st.rawValue) (\(filtered.count))")
                            .font(.title3)
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .padding(.leading, -10)
                            .padding(.top, 20)
                        ) {
                            ForEach(filtered) { order in
                                VStack(alignment: .leading, spacing: 0) {
                                    DarkOrderRowView(order: order) {
                                        selectedKitchenOrder = order
                                    }
                                }
                                .padding()
                                .background(Color(hex: "#161618"))
                                .cornerRadius(15)
                                .padding(.vertical, 5)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 0,
                                                          leading: 0,
                                                          bottom: 0,
                                                          trailing: 0))
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .listStyle(.plain)
            .padding(.horizontal, 10)
            
            .toolbarBackground(.black, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            
            .toolbar {
                // iPhone → search bar in the .principal slot
                ToolbarItem(placement: .principal) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.gray)
                        
                        TextField("Search ID", text: $searchText)
                            .focused($searchFieldFocused)
                            .textFieldStyle(PlainTextFieldStyle())
                            .foregroundColor(.black)
                            .frame(minWidth: 100, maxWidth: 200)
                        
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                                searchFieldFocused = false
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray5).opacity(1.0))
                    .cornerRadius(30)
                }
                
                // Leading button
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        appState.rootView = .home
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color(.systemGray5).opacity(1.0))
                                .frame(width: 36, height: 36)
                            Image(systemName: "storefront")
                                .font(.subheadline)
                                .foregroundColor(.black)
                        }
                    }
                }
                
                // Trailing → Single NavigationLink to Analytics
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink(destination: AnalyticsView()) {
                        ZStack {
                            Circle()
                                .fill(Color(.systemGray5).opacity(1.0))
                                .frame(width: 36, height: 36)
                            Image(systemName: "chart.bar.xaxis")
                                .font(.subheadline)
                                .foregroundColor(.black)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - iPad LAYOUT
    @ViewBuilder
    private func iPadLayout(geometry: GeometryProxy) -> some View {
        VStack(spacing: 0) {
            // -- SEARCH BAR --
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.gray)
                TextField("Search", text: $searchText)
                    .focused($searchFieldFocused)
                    .textFieldStyle(PlainTextFieldStyle())
                
                
                if isSearching {
                    Button("Cancel") {
                        searchText = ""
                        searchFieldFocused = false
                    }
                    .foregroundColor(.black)
                }
            }
            .padding(8)
            .background(Color.white)
            .cornerRadius(8)
            .frame(minWidth: 450)
            .shadow(radius: 2)
            .padding(.horizontal)
            .padding(.top, 8)
            
            // -- SEGMENTED CONTROL --
            statusTabs
            
            // -- MAIN CONTENT (Orders) --
            if searchText.isEmpty {
                let filteredOrders: [KitchenOrder] = {
                    var temp = orders.filter { $0.status == selectedStatus }
                    if selectedStatus == .active {
                        // Sort so rawStatus=2 (e.g. Uber) appear first
                        temp.sort { $0.rawStatus > $1.rawStatus }
                    }
                    return temp
                }()
                
                VStack {
                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(alignment: .top, spacing: 16) {
                            ForEach(filteredOrders) { order in
                                orderCardView(order: order)
                                    .contentShape(Rectangle()) // entire card clickable
                                    .onTapGesture {
                                        selectedKitchenOrder = order
                                    }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
                    }
                    .frame(maxWidth: .infinity, maxHeight: geometry.size.height - 250)
                    .scrollIndicators(.hidden)
                    
                    Spacer()
                    
                    // Show "ready" row at the bottom if needed
                    let readyOrders = orders.filter { $0.status == .ready }
                    if !readyOrders.isEmpty {
                        ReadyOrdersView(orders: readyOrders) { tappedOrder in
                            selectedKitchenOrder = tappedOrder
                        }
                        .transition(.move(edge: .bottom))
                    }
                }
                .animation(.easeInOut, value: orders)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(UIColor.systemGroupedBackground))
                
            } else {
                // Searching across all statuses
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(OrderStatus.allCases, id: \.self) { st in
                            let matching = orders.filter {
                                $0.status == st &&
                                ($0.customerName.localizedCaseInsensitiveContains(searchText) ||
                                 String($0.id).contains(searchText))
                            }
                            if !matching.isEmpty {
                                Text(st.rawValue)
                                    .font(.title3)
                                    .padding(.leading, 16)
                                
                                HStack(alignment: .top, spacing: 16) {
                                    ForEach(matching) { order in
                                        orderCardView(order: order)
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                    }
                    .padding(.top, 16)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(UIColor.systemGroupedBackground))
    }
    
    // MARK: - SEGMENTED CONTROL FOR iPAD
    @ViewBuilder
    private var statusTabs: some View {
        Picker("Order Status", selection: $selectedStatus) {
            ForEach(OrderStatus.allCases.filter { $0 != .ready }, id: \.self) { st in
                let count = orderCountsByStatus[st] ?? 0
                Text(count > 0 ? "\(st.rawValue) (\(count))" : st.rawValue)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .tag(st)
            }
        }
        .pickerStyle(SegmentedPickerStyle())
        .controlSize(.mini)
        .padding(.horizontal)
        .padding(.top, 8)
        .onAppear {
            let normalAttrs: [NSAttributedString.Key: Any] = [
                .font : UIFont.systemFont(ofSize: 10, weight: .regular)
            ]
            UISegmentedControl.appearance()
                .setTitleTextAttributes(normalAttrs, for: .normal)
            
            let selectedAttrs: [NSAttributedString.Key: Any] = [
                .font : UIFont.systemFont(ofSize: 11, weight: .bold)
            ]
            UISegmentedControl.appearance()
                .setTitleTextAttributes(selectedAttrs, for: .selected)
        }
    }

    // MARK: - DARK ORDER ROW (for iPhone List)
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
                        .frame(width: 60, height: 60)
                    }
                    .foregroundColor(.black)
                    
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

    private func orderCardView(order: KitchenOrder) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            
            // -- TOP ROW --
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("#\(String(order.id))")
                            .font(.headline)
                            .fontWeight(.bold)
                            .padding(8)
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(5)
                        
                        Text(formatCustomerName(name: order.customerName))
                            .fontWeight(.semibold)
                        
                        Spacer()
                        
                        let diffMinutes = minutesDiffBetween(
                            deliveryTime: order.deliveryTime,
                            eta: order.eta
                        )
                        let bigDifference = (diffMinutes ?? 0) > 20

                        CircularProgressView(
                            pickupTime: order.pickupTime,
                            deliveryTime: order.deliveryTime,
                            eta: order.eta,
                            pickup: order.pickup ?? false,
                            bigDifference: bigDifference
                        )
                        .frame(width: 60, height: 60)
                        
                    }
                    if !order.phone.isEmpty{
                        Text(order.phone)
                            .font(.subheadline)
                            .foregroundColor(.black)
                    }
                    if !order.comment.isEmpty{
                        Text(order.comment)
                            // Use your custom IndieFlower font at size 24
                            .font(.custom("IndieFlower", size: 20))
                            .foregroundColor(.black)
                           // .padding()
                            // Background color + optional corner radius
                           // .background(Color(hex: "#ffeed1"))
                            .cornerRadius(2)
                            
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            // -- ITEM LIST --
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(order.items) { item in
                        HStack(alignment: .top) {
                            Text("\(item.quantity) x")
                                .fontWeight(.semibold)
                                .padding(5)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(5)
                            
                            Text(item.productName)
                                .fontWeight(.semibold)
                                .lineLimit(2)
                                .padding(5)
                                .cornerRadius(5)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            
            Spacer(minLength: 0)
            
            // -- BOTTOM BUTTON --
            if order.status == .ready || order.status == .inTransit {
                // If order is already .ready or .inTransit => show "Complete"
                Button("Complete") {
                    invoiceOrder = order
                    prefetchImagesThenCaptureSnapshot(order: order)
                    skipNextParse = true
                    updateOrderStatus(orderId: order.id, status: 5)
                    if let idx = orders.firstIndex(where: { $0.id == order.id }) {
                        orders[idx].rawStatus = 5
                        orders[idx].status = .completed
                    }
                }
                .foregroundColor(.white)
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color.black)
                .cornerRadius(8)
                .contentShape(Rectangle())
            } else {
                // Otherwise => "Ready for Delivery/Collection"
                Button("Ready for \(order.pickup == true ? "Collection" : "Delivery")") {
                    invoiceOrder = order
                    prefetchImagesThenCaptureSnapshot(order: order)
                    skipNextParse = true
                    if shopId == "23" && order.status == .active{
                        sendUberOrder(orderId: order.id)
                    }
                    updateOrderStatus(orderId: order.id, status: 3)
                    if let idx = orders.firstIndex(where: { $0.id == order.id }) {
                        orders[idx].rawStatus = 3
                        orders[idx].status = .ready
                    }
                }
                .foregroundColor(.white)
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color.black)
                .cornerRadius(8)
                .contentShape(Rectangle())
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(8)
        .frame(width: 300)
        .shadow(radius: 2)
        .fixedSize(horizontal: true, vertical: true)
    }

    
    
    private func prefetchImagesThenCaptureSnapshot(order: KitchenOrder) {
        let imageURLs = [
            
            URL(string: getIconInvoice()),
            URL(string: getDoodle())
        ].compactMap { $0 }
        
        let prefetcher = ImagePrefetcher(urls: imageURLs) { _, _, _ in
            DispatchQueue.main.async {
                self.captureSnapshot(order: order)
            }
        }
        prefetcher.start()
    }
    
    private func captureSnapshot(order: KitchenOrder) {
        self.invoiceOrder = order
        
        DispatchQueue.main.async {
            let maxWidth: CGFloat = 400
            let maxHeight: CGFloat = .greatestFiniteMagnitude
            
            if let image = self.invoiceCard.snapshot(maxSize: CGSize(width: maxWidth, height: maxHeight)) {
                self.debugImage = image
               // self.showDebugImage = true
                
                let printerManager = PrinterManager()
                printerManager.printImage(image: image)
            } else {
                print("Snapshot failed or returned nil.")
            }
        }
    }
    
    // MARK: - SUBVIEW: ORDER DETAIL
    struct OrderDetailView: View {
        let order: KitchenOrder
        let onReady: () -> Void
        let onComplete: () -> Void
        @State private var showFullMap = false
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            VStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        orderHeader
                        buttonsSection
                      //  mapSection
                        itemsList
                        totalView
                    }
                    .padding()
                }
                .navigationTitle("Order Details")
                .navigationBarTitleDisplayMode(.large)

                // The bottom button, changes text and action based on status
                actionButtons
                    .padding()
            }
            .edgesIgnoringSafeArea(.bottom)
        }

        private var orderHeader: some View {
            HStack(alignment: .top, spacing: 12) {
                // LEFT SIDE: ID, name, phone, comment
                VStack(alignment: .leading, spacing: 5) {
                    VStack(alignment: .leading, spacing: 0) {
                        
                        Image(systemName: order.pickup ?? false ? "bag" : "motorcycle")
                            .foregroundColor(.white)
                            .font(.title3)
                        
                        Text("#\(String(order.id))")
                            .font(.title2)
                            .fontWeight(.bold)
                         //   .padding(8)
                         //   .background(Color.gray.opacity(0.1))
                          //  .cornerRadius(5)

                        Text(formatCustomerName(name: order.customerName))
                            .font(.title2)
                            .fontWeight(.bold)
                            .padding(.leading, 0)
                    }

                    if !order.phone.isEmpty {
                        Text(order.phone)
                            .font(.subheadline)
                            .padding(.top, 5)
                            //.foregroundColor(.blue)
                    }

                    if !order.comment.isEmpty {
                        Text(order.comment)
                            .font(.custom("IndieFlower", size: 24))
                            .foregroundColor(.black)
                            .padding(.top, 8)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                let diffMinutes = minutesDiffBetween(
                    deliveryTime: order.deliveryTime,
                    eta: order.eta
                )
                // e.g.
                let bigDifference = (diffMinutes ?? 0) > 20
                
                VStack(spacing: 10) {
                    if 1==1{
                        CircularProgressView(
                            pickupTime: order.pickupTime,
                            deliveryTime: order.deliveryTime,
                            pickup: order.pickup ?? false,
                            bigDifference: bigDifference
                        )
                        .frame(width: 50, height: 50)
                        
                    }
                    /*
                    VStack{
                        ZStack {
                            Circle()
                                .fill(Color.gray.opacity(1.0))
                                .frame(width: 40, height: 40)
                            
                            Image(systemName: (order.pickup ?? false) ? "bag" : "motorcycle")
                                .foregroundColor(.black)
                        }
                        
                        Text((order.pickup ?? false) ? "Collection" : "Delivery")
                            .font(.caption)
                            .foregroundColor(.black)
                    }
                    .padding(.top, 50)
                     */
                }
            }
            .padding()
        }

        private var buttonsSection: some View{
            HStack{
                Button(action: {
                           // Handle button tap here
                       }) {
                           Text("Rebook")
                               .font(.subheadline)
                               .bold()
                               .foregroundColor(.white)
                               .padding(.horizontal, 20)
                               .padding(.vertical, 10)
                               // Rounded rectangle background
                               .background(
                                   RoundedRectangle(cornerRadius: 30)
                                     .fill(Color(.systemGray4).opacity(1.0))
                               )
                       }
                Button(action: {
                           // Handle button tap here
                       }) {
                           Text("Cancel")
                               .font(.subheadline)
                               .bold()
                               .foregroundColor(.white)
                               .padding(.horizontal, 20)
                               .padding(.vertical, 10)
                               // Rounded rectangle background
                               .background(
                                   RoundedRectangle(cornerRadius: 30)
                                     .fill(Color(.systemGray4).opacity(1.0))
                               )
                       }
                Button(action: {
                           // Handle button tap here
                       }) {
                           Text("Refund")
                               .font(.subheadline)
                               .bold()
                               .foregroundColor(.white)
                               .padding(.horizontal, 20)
                               .padding(.vertical, 10)
                               // Rounded rectangle background
                               .background(
                                   RoundedRectangle(cornerRadius: 30)
                                     .fill(Color(.systemGray4).opacity(1.0))
                               )
                       }
            }
        }
        
        @ViewBuilder
        private var mapSection: some View {
            let markers = buildMarkers()
            
            if markers.isEmpty {
                // e.g. fallback or nothing
                EmptyView()
            } else {
                #if !APPCLIP
                // A smaller map for inline display
                ZStack {
                    // 1) The map (with hit testing disabled)
                    GoogleMapView(shops: markers)
                        .frame(height: 200)
                        .disabled(true)          // or .allowsHitTesting(false)
                    
                    // 2) An overlay capturing taps
                    Rectangle()
                        .fill(Color.clear)
                        .frame(height: 200)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            showFullMap = true
                        }
                }
                .fullScreenCover(isPresented: $showFullMap) {
                    FullScreenMapView(markers: markers, showFullMap: $showFullMap)
                }
                #else
                Text("Map not available.")
                    .frame(height: 200)
                    .background(Color.gray)
                    .cornerRadius(10)
                #endif
            }
        }
        
        struct FullScreenMapView: View {
            let markers: [Shop]
            @Binding var showFullMap: Bool

            var body: some View {
                ZStack(alignment: .topTrailing) {
                    // The full-screen Google map (ignoring safe area)
                    GoogleMapView(shops: markers)
                        .ignoresSafeArea()

                    // A close button in the top-right corner
                    Button {
                        showFullMap = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .resizable()
                            .foregroundColor(.gray)
                            .frame(width: 30, height: 30)
                            .padding()
                    }
                }
            }
        }

        // A separate function that returns [Shop]
        private func buildMarkers() -> [Shop] {
            var array: [Shop] = []
            
            // e.g. if let lat = order.shopLatitude, let lng = order.shopLongitude { ... }
            if let sLat = order.shopLatitude,
               let sLng = order.shopLongitude
            {
                let shopMarker = Shop(name: "Shop Location",
                                      coordinate: CLLocationCoordinate2D(latitude: sLat, longitude: sLng))
                array.append(shopMarker)
            }
            if let dLat = order.deliveryLatitude,
               let dLng = order.deliveryLongitude,
               dLat > 0
               
            {
                let deliveryMarker = Shop(name: "Delivery Location",
                                          coordinate: CLLocationCoordinate2D(latitude: dLat, longitude: dLng))
                array.append(deliveryMarker)
            }
            
            return array
        }
        private var itemsList: some View {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(order.items) { item in
                    HStack {
                        Text("\(item.quantity) x ")
                            .fontWeight(.semibold)
                            .padding(8)
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(5)
                        Text(item.productName)
                            .fontWeight(.semibold)
                    }
                    .padding()
                    .cornerRadius(5)
                }
            }
        }
        func formatCustomerName(name: String) -> String {
           let names = name.split(separator: " ").map(String.init)
           guard let firstName = names.first else { return name }
           let lastNameInitial = names.count > 1 ? "\(names.last!.first!)." : ""
           return "\(firstName) \(lastNameInitial)"
       }
        private var totalView: some View {
            HStack {
                Text("£\(order.items.reduce(0) { $0 + ($1.priceEach * Double($1.quantity)) }, specifier: "%.2f")")
                    .fontWeight(.regular)
                    .font(.headline)
            }
            .padding([.top, .leading, .bottom])
        }

        private var actionButtons: some View {
            Group {
                if order.status == .ready || order.status == .inTransit {
                    Button(action: {
                        onComplete()
                        dismiss()
                    }) {
                        Text("Complete")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.black)
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    
                } else {
                    Button(action: {
                        
                        onReady()
                        dismiss()
                    }) {
                        Text("Ready for \(order.pickup == true ? "Collection" : "Delivery")")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.black)
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - NAV BAR TITLE
    private var navigationBarTitleText: String {
        let (count, value) = todayCountAndTotal()
        return "Today \(count)(£\(String(format: "%.2f", value)))"
    }
    
    private var headerTitleText: String {
        let (count, value) = todayCountAndTotal()
        return "\(count)(£\(String(format: "%.2f", value)))"
    }
    
    // Helper to format customer name to First Name + Last Initial
     func formatCustomerName(name: String) -> String {
        let names = name.split(separator: " ").map(String.init)
        guard let firstName = names.first else { return name }
        let lastNameInitial = names.count > 1 ? "\(names.last!.first!)." : ""
        return "\(firstName) \(lastNameInitial)"
    }

    // MARK: - NETWORKING & PARSING
    private func updateOrderStatus(orderId: Int, status: Int) {
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=updateOrderStatus&orderId=\(orderId)&status=\(status)") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        URLSession.shared.dataTask(with: request).resume()
    }
    
    private func fetchOrders() {
        shopId = Bundle.main.object(forInfoDictionaryKey: "SHOP_ID") as? String ?? "0"
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=getOrdersWithItems&shop=\(shopId)") else { return }
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        
        URLSession.shared.dataTask(with: request) { data, _, error in
            if error != nil { return }
            guard
                let data = data,
                let responseString = String(data: data, encoding: .utf8)
            else { return }
            
            // Skip parsing if we just triggered a status update
            if skipNextParse {
                DispatchQueue.main.async { skipNextParse = false }
                return
            }
            let parsedOrders = parseOrders(from: responseString)
            
            DispatchQueue.main.async {
                let newOrderIDs = Set(parsedOrders.map(\.id))
                let newlyArrived = newOrderIDs.subtracting(previouslyFetchedOrderIDs)
                
                if !didInitialLoad {
                    for o in parsedOrders { lastStatusForOrder[o.id] = o.status }
                    orders = parsedOrders
                    didInitialLoad = true
                    previouslyFetchedOrderIDs = newOrderIDs
                    return
                }
                
                var shouldPlay = false
                
                // Determine if we should ring the bell
                for order in parsedOrders {
                    let prev = lastStatusForOrder[order.id]
                    let cur  = order.status
                    
                    if prev == nil {
                        // brand-new
                        shouldPlay = true
                    } else if cur == .active && prev != .active {
                        shouldPlay = true
                    }
                    
                    // update or insert the cached status
                    lastStatusForOrder[order.id] = cur
                }
                
                orders = parsedOrders
                previouslyFetchedOrderIDs = newOrderIDs
                
                // If any new orders arrived, play sound
                if shouldPlay || !newlyArrived.isEmpty {
                    playAlertSound()
                }
            }
        }
        .resume()
    }
    
    private func parseOrders(from response: String) -> [KitchenOrder] {
        var results: [KitchenOrder] = []
        let rows = response.split(separator: "$", omittingEmptySubsequences: true)
        
        for row in rows {
            let parts = row.split(separator: "|", omittingEmptySubsequences: false)
            if parts.count < 9 { continue }
            
            let idString = String(parts[0])
            let nameString = String(parts[1])
            let statusString = String(parts[2])
            let itemsString = String(parts[3])
            let deliveryTime = String(parts[4])
            let pickupFlag = String(parts[5])
            let commentString = String(parts[6])
            let pickupTime = String(parts[7])
            let phone = String(parts[8])
            let icon = String(parts[9])
            
            let shopLat = Double(parts[10]) ?? 0
                   let shopLng = Double(parts[11]) ?? 0
                   let deliverLat = Double(parts[12]) ?? 0
                   let deliverLng = Double(parts[13]) ?? 0
            
            let eta = String(parts[14])
            let address = String(parts[15])

            let orderId = Int(idString) ?? 0
            let statusInt = Int(statusString) ?? 0
            
            let determinedStatus = computeStatus(
                statusInt: statusInt,
                deliveryTimeString: deliveryTime,
                pickup: (pickupFlag == "1")
            )
            let parsedItems = parseItems(itemsString)
            
            results.append(
                KitchenOrder(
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
                    deliveryLatitude: deliverLat,
                    deliveryLongitude: deliverLng,
                    eta: eta,
                    address: address
                )
            )
        }
        return results
    }
    
    private func parseItems(_ itemsString: String) -> [OrderItem] {
        var items: [OrderItem] = []
        let itemChunks = itemsString.components(separatedBy: "--")
        for chunk in itemChunks {
            let parts = chunk.split(separator: "#", omittingEmptySubsequences: false)
            if parts.count < 3 { continue }
            
            let qtyString = parts[0].trimmingCharacters(in: .whitespaces)
            let nameString = parts[1].trimmingCharacters(in: .whitespaces)
            let priceString = parts[2].trimmingCharacters(in: .whitespaces)
            
            var quantity = Int(qtyString) ?? 0
            if qtyString.isEmpty { quantity = 1 }
            let priceEach = Double(priceString) ?? 0.0
            items.append(OrderItem(quantity: quantity, productName: nameString, priceEach: priceEach))
        }
        return items
    }
    
    private func computeStatus(
        statusInt: Int,
        deliveryTimeString: String,
        pickup: Bool
    ) -> OrderStatus {
        switch statusInt {
        case 3:
            return .ready
        case 4:
            return .inTransit
        case 5, 7:
            return .completed
        case 1, 2:
            if let dt = parseDeliveryDate(deliveryTimeString) {
                let now = Date()
                let cutoff = now.addingTimeInterval(pickup ? 20 * 60 : 60 * 60)
                return (dt <= cutoff) ? .active : .future
            } else {
                return .active
            }
        default:
            return .active
        }
    }
    
    private func parseDeliveryDate(_ dateString: String) -> Date? {
        let df = DateFormatter()
        df.dateFormat = "dd-MM-yyyy HH:mm"
        df.timeZone = TimeZone(identifier: "Europe/London")
        return df.date(from: dateString)
    }
    
    private func todayCountAndTotal() -> (Int, Double) {
        let todayOrders = orders.filter { isOrderToday($0) }
        let count = todayOrders.count
        let total = todayOrders.reduce(0.0) { $0 + sumOfOrder($1) }
        return (count, total)
    }
    
    private func isOrderToday(_ order: KitchenOrder) -> Bool {
        guard
            let dtString = order.deliveryTime,
            let dtDate = parseDeliveryDate(dtString)
        else {
            return false
        }
        let calendar = Calendar.current
        return calendar.isDate(dtDate, inSameDayAs: Date())
    }
    
    private func sumOfOrder(_ order: KitchenOrder) -> Double {
        order.items.reduce(0) { $0 + Double($1.quantity) * $1.priceEach }
    }
    
    private func playAlertSound() {
        configureAudioSessionIfNeeded()
        guard let url = Bundle.main.url(forResource: "bell", withExtension: "mp4") else { return }
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.play()
        } catch {
            // handle error if needed
        }
    }
    
    private func configureAudioSessionIfNeeded() {
        do {
            let session = AVAudioSession.sharedInstance()
            if session.category != .playback {
                try session.setCategory(.playback, mode: .default, options: [])
                try session.setActive(true, options: [])
            }
        } catch {
            // handle error if needed
        }
    }
}

// MARK: - READY ORDERS VIEW (iPad only)
struct ReadyOrdersView: View {
    var orders: [Kitchen.KitchenOrder]
    var onTap: (Kitchen.KitchenOrder) -> Void  // callback

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("Ready")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding([.leading, .top, .bottom], 10)

                Text("\(orders.count)")
                    .font(.headline)
                    .foregroundColor(.white)
                    .bold()

                Spacer()
            }
            .background(Color.black)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(orders) { order in
                        Button {
                            onTap(order)  // call back to parent
                        } label: {
                            ReadyOrderCard(order: order)
                                .frame(width: 300, height: 180)
                                .background(Color.gray.opacity(0.3))
                                .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
            }
        }
        .background(Color.black)
    }
}

struct ReadyOrderCard: View {
    var order: Kitchen.KitchenOrder

    var body: some View {
        VStack(alignment: .center, spacing: 5) {
            Text("#\(String(order.id))")
                .font(.title3)
                .bold()
                .foregroundColor(.white)

            Text(formatName(name: order.customerName))
                .foregroundColor(.white)
            
            Image(systemName: order.pickup ?? false ? "bag" : "motorcycle")
                .foregroundColor(.white)
                .font(.title3)
            
            if let pickupTime = order.pickupTime,
               !pickupTime.isEmpty {
                HStack {
                    Text(order.pickup == true ? "Pickup in" : "Collection in")
                        .font(.caption)
                        .foregroundColor(.white)
                }
                
                let remainingMins = timeRemainingMinutes(pickupTime)
                if remainingMins < 0 {
                    Text("Started")
                        .bold()
                        .foregroundColor(.white)
                } else if remainingMins < 2 {
                    Text("Soon")
                        .bold()
                        .foregroundColor(.green)
                } else {
                    Text("\(remainingMins) min")
                        .bold()
                        .foregroundColor(.white)
                }
            } else {
                Text("No time set")
                    .foregroundColor(.yellow)
                    .bold()
            }
        }
        .padding()
        .cornerRadius(10)
    }
    
    private func formatName(name: String) -> String {
        let parts = name.split(separator: " ")
        guard let first = parts.first else { return name }
        if parts.count > 1, let lastInitial = parts.last?.first {
            return "\(first) \(lastInitial)."
        } else {
            return String(first)
        }
    }

    private func timeRemainingMinutes(_ pickupTime: String) -> Int {
        let df = DateFormatter()
        df.dateFormat = "dd-MM-yyyy HH:mm"
        df.timeZone = TimeZone(identifier: "Europe/London")
        
        guard let pickupDate = df.date(from: pickupTime) else {
            return 0
        }
        let now = Date()
        let diffSeconds = pickupDate.timeIntervalSince(now)
        let diffMinutes = Int(diffSeconds / 60)
        return diffMinutes
    }
}

// MARK: - InvoiceView
struct InvoiceViewKitchen: View {
    let order: Kitchen.KitchenOrder
    
    var body: some View {
        VStack(spacing: 20) {
            KFImage(URL(string: getIconInvoice()))
                .resizable()
                .scaledToFit()
                .frame(width: 300)
            
            Text("#\(String(order.id))")
                .foregroundColor(getBrandColor())
                .invoiceFont(size: 22, weight: .bold)
            
            Divider()
            
            Text(order.customerName)
                .foregroundColor(getBrandColor())
                .invoiceFont(size: 18, weight: .regular)
            
            Text(order.address ?? "")
                .foregroundColor(getBrandColor())
                .invoiceFont(size: 18, weight: .regular)
            if let dt = order.deliveryTime, !dt.isEmpty {
                let label = order.pickup == true ? "Collection" : "Delivery"
                Text("\(label): \(dt)")
                    .foregroundColor(getBrandColor())
                    .invoiceFont(size: 18, weight: .regular)
            }
            
            Divider()
            
            ForEach(order.items) { item in
                HStack {
                    Text("\(item.quantity) × \(item.productName)")
                        .invoiceFont(size: 18, weight: .regular)
                    Spacer()
                }
                .foregroundColor(getBrandColor())
            }
            
            Spacer()
            if shopId == "23"{
                Text("Thank you!".uppercased())
                    .foregroundColor(getBrandColor())
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .offset(x: 0, y: -40)
                    .rotationEffect(.degrees(-30), anchor: .topTrailing)
            }
            else{
                Text("We love you too\(firstNameOrBlank)!")
                    .font(.custom("Kalam-Regular", size: 22))
                    .foregroundColor(.black)
                    .padding(.top, -100)
            }
            
            if !getDoodle().isEmpty {
                KFImage(URL(string: getDoodle()))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 300)
            }
        }
        .padding()
        .frame(maxWidth: 400)
        .background(Color.white)
    }
    private var firstNameOrBlank: String {
        // Example only—update to match your data model
      
        let fullName = order.customerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = fullName.split(separator: " ")
        if let first = parts.first, !first.isEmpty, first != "Hello" {
            return " \(first)"  // e.g., " John"
        }
        return ""
    }
}


// MARK: - Uber Helper
private func sendUberOrder(orderId: Int) {
    guard let url = URL(string: "https://minitel.co.uk/https/request?command=sendUberOrder&id=\(orderId)") else { return }
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    URLSession.shared.dataTask(with: request).resume()
}

// Convert KitchenOrder → some “Order” struct for TrackerView
extension Kitchen.KitchenOrder {
    func toOrder() -> Order {
        Order(
            orderId: String(id),
            customerName: customerName,
            postcode: "",
            address: "",
            pickupTime: "",
            deliveryTime: deliveryTime ?? "",
            status: rawStatus,
            packed: 0,
            phone: "",
            total: 0,
            icon: "",
            pickupImageUrl: "",
            deliveryImageUrl: "",
            allocatedTime: "",
            pickupETA: "",
            courierId: "",
            courierName: "",
            courierPhone: "",
            lifecycle: "",
            images: nil,
            pickup: pickup == true ? "1" : "0"
        )
    }
}

import SwiftUI

import SwiftUI

import SwiftUI

struct ShopSettingsView: View {
    @State private var days: [DayHours] = []
    
    // Adjust for your real server info:
    let shopId = Bundle.main.object(forInfoDictionaryKey: "SHOP_ID") as? String ?? "0"
    let apiBaseUrl = "https://studionative.io"
    
    struct DayHours: Identifiable, Codable {
        let id = UUID()
        let dayOfWeek: Int
        let dayName: String
        var active: Bool
        var openTime: String
        var closeTime: String
    }
    
    var body: some View {
        NavigationStack {
            List {
                ForEach($days) { $day in
                    HStack(spacing: 16) {
                        
                        // Day name
                        Text(day.dayName)
                            .frame(width: 80, alignment: .leading)
                        
                        // Toggle active
                        Toggle("", isOn: $day.active)
                            .labelsHidden()
                            .onChange(of: day.active) { _ in
                                // Only save/update server when toggled
                                saveHours()
                            }
                        
                        // Open Time
                        TextField(
                            "Open",
                            text: $day.openTime,
                            onEditingChanged: { isEditing in
                                // isEditing == false => focus lost
                                if !isEditing {
                                    saveHours()
                                }
                            },
                            onCommit: {
                                // user pressed Return
                                saveHours()
                            }
                        )
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                        .disabled(!day.active)
                        
                        // Close Time
                        TextField(
                            "Close",
                            text: $day.closeTime,
                            onEditingChanged: { isEditing in
                                if !isEditing {
                                    saveHours()
                                }
                            },
                            onCommit: {
                                saveHours()
                            }
                        )
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                        .disabled(!day.active)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Shop Hours")
            .onAppear {
             
                loadHours()  // only loads local data, does NOT call saveHours()
            }
        }
    }
    
    // MARK: - LOAD from UserDefaults
    private func loadHours() {
        let userDefaults = UserDefaults.standard
        
        // If previously stored as an array of dictionaries:
        if let array = userDefaults.array(forKey: "openHours") as? [[String: Any]] {
            let convertedDays = array.map { dict -> DayHours in
                let dayOfWeek = dict["day"] as? Int ?? 0
                let isActive = dict["active"] as? Bool ?? false
                let openTime = dict["openHour"] as? String ?? "14:00"
                let closeTime = dict["closeHour"] as? String ?? "19:00"
                return DayHours(
                    dayOfWeek: dayOfWeek,
                    dayName: dayNameFrom(dayOfWeek),
                    active: isActive,
                    openTime: openTime,
                    closeTime: closeTime
                )
            }
            days = convertedDays
            
            // No call to saveHours() here, so no server update on load
            return
        }
        
        // Otherwise, try JSON
        guard let jsonString = userDefaults.string(forKey: "openHours"),
              let data = jsonString.data(using: .utf8) else {
            days = defaultDays()
            return
        }
        
        do {
            let decoder = JSONDecoder()
            let decoded = try decoder.decode([DayHours].self, from: data)
            days = decoded
        } catch {
            print("Error decoding JSON from 'openHours':", error)
            days = defaultDays()
        }
    }

    // MARK: - SAVE to UserDefaults & SERVER
    private func saveHours() {
        // 1) Save locally as JSON
        do {
            let data = try JSONEncoder().encode(days)
            let jsonString = String(data: data, encoding: .utf8)
            UserDefaults.standard.set(jsonString, forKey: "openHours")
        } catch {
            print("Error encoding 'openHours':", error)
        }
        
        // 2) Update the server
        updateShopHoursOnServer()
    }
    
    // MARK: - UPDATE SERVER
    private func updateShopHoursOnServer() {
        // 1) Convert Swift array -> structure your JS code expects
        let hoursData = days.map { day -> [String: Any] in
            [
                "day": day.dayOfWeek,
                "openHour": day.openTime,
                "closeHour": day.closeTime,
                "active": day.active
            ]
        }
        
        // 2) Convert to JSON string
        guard let jsonData = try? JSONSerialization.data(withJSONObject: hoursData, options: []),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            print("Failed to encode days to JSON for server update.")
            return
        }
        
        // 3) URL-encode the JSON
        guard let encodedHours = jsonString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            print("Failed to URL-encode JSON string.")
            return
        }
        
        // 4) Build GET request URL
        let urlString = "\(apiBaseUrl)/tools/requests?command=updateShopHours&shopid=\(shopId)&openhours=\(encodedHours)"
        guard let url = URL(string: urlString) else {
            print("Invalid URL: \(urlString)")
            return
        }
        
        // 5) Fire the GET request
        URLSession.shared.dataTask(with: url) { data, response, error in
            if let error = error {
                print("Error updating shop hours on server:", error)
                return
            }
            if let data = data,
               let responseStr = String(data: data, encoding: .utf8) {
                print("Server response:", responseStr)
            }
        }.resume()
    }
    
    // MARK: - Helpers
    private func dayNameFrom(_ day: Int) -> String {
        let dayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
        if day >= 1 && day <= 7 {
            return dayNames[day - 1]
        }
        return "Unknown"
    }
    
    private func defaultDays() -> [DayHours] {
        let dayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
        return dayNames.enumerated().map { (i, name) in
            DayHours(dayOfWeek: i+1,
                     dayName: name,
                     active: false,
                     openTime: "14:00",
                     closeTime: "19:00")
        }
    }
}


struct CircularProgressView: View {
    var pickupTime: String?
    var deliveryTime: String?
    var eta: String?
    var pickup: Bool
    var bigDifference: Bool
    
    @State private var currentTime = Date()
    
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geometry in
            let remainingSeconds = computeRemainingSeconds(pickupTime: pickupTime)
            let progress = computeProgress(remainingSeconds: remainingSeconds)
            
            VStack(spacing: 8) {
                // Show the circle only if there's time left.
                if remainingSeconds > 0 {
                    ZStack {
                        Circle()
                            .stroke(lineWidth: 3)
                            .opacity(0.1)
                            .foregroundColor(.gray)
                        
                        Circle()
                            .trim(from: 0.0, to: CGFloat(max(progress, 0)))
                            .stroke(style: StrokeStyle(lineWidth: 3,
                                                       lineCap: .round,
                                                       lineJoin: .round))
                            .foregroundColor(.green)
                            .rotationEffect(.degrees(270))
                        
                        Text(formatTime(seconds: remainingSeconds))
                            .font(.headline)
                            .bold()
                            .frame(width: geometry.size.width,
                                   height: geometry.size.height,
                                   alignment: .center)
                    }
                    .padding(.bottom, 5)
                }
                
                // Always show the time (HH:mm) below
               
                Text(shortTimeString() ?? "--:--")
                    .font(.subheadline)
                    .foregroundColor(bigDifference ? pickup ? .black : .red : .black)
                if bigDifference{
                    Text(shortEtaString() ?? "--:--")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            
        }
        .onReceive(timer) { input in
            // Even though we're triggering every second, we still
            // calculate the difference in UK time, below.
            self.currentTime = input
        }
    }

    // MARK: - Compute Remaining Time (Using London "now")
    private func computeRemainingSeconds(pickupTime: String?) -> Int {
        guard
            let pickupTime = pickupTime,
            let pickupDate = dateFormatter.date(from: pickupTime)
        else {
            return 0
        }

        // Compare pickupDate to the real “now” (in UTC, but that's fine)
        return Int(pickupDate.timeIntervalSinceNow)
    }
    private func computeProgress(remainingSeconds: Int) -> Double {
        let totalDuration: Double = 1800  // 30 minutes in seconds
        return remainingSeconds > 0
            ? 1.0 - (Double(remainingSeconds) / totalDuration)
            : 0
    }

    // MARK: - Format the Countdown Text
    private func formatTime(seconds: Int) -> String {
        if seconds <= 0 {
            return ""
        } else if seconds < 120 {
            return "Soon"
        } else {
            let minutes = seconds / 60
            return "\(minutes)"
        }
    }

    // MARK: - Date Formatters
    private var dateFormatter: DateFormatter {
        // Interprets pickupTime/deliveryTime as "dd-MM-yyyy HH:mm" in London time
        let formatter = DateFormatter()
        formatter.dateFormat = "dd-MM-yyyy HH:mm"
        formatter.timeZone = TimeZone(identifier: "Europe/London")
        return formatter
    }
    
    
    func parseDateString(_ dateString: String) -> Date? {
        let possibleFormats = [
            "dd-MM-yyyy HH:mm",     // e.g. "04-05-2025 12:06"
            "MM/dd/yyyy hh:mm:ss a" // e.g. "5/4/2025 12:06:00 AM"
        ]
        
        for format in possibleFormats {
            let formatter = DateFormatter()
            formatter.dateFormat = format
            formatter.timeZone = TimeZone(identifier: "Europe/London")
            if let date = formatter.date(from: dateString) {
                return date
            }
        }
        
        return nil
    }

    private func shortTimeString() -> String? {
        guard
            let deliveryTime = deliveryTime,
            let deliveryDate = dateFormatter.date(from: deliveryTime)
        else {
            return nil
        }
        
        // Convert the delivery/pickup date back to "HH:mm" in London time
        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "HH:mm"
        outputFormatter.timeZone = TimeZone(identifier: "Europe/London")
        return outputFormatter.string(from: deliveryDate)
    }
    
    private func shortEtaString() -> String? {
        // 1) Ensure `eta` is not nil or empty
        guard let eta = eta, !eta.isEmpty else {
            return nil
        }
        
        // 2) Try parsing `eta` with our helper
        guard let etaDate = parseDateString(eta) else {
            return nil
        }
        
        // 3) Once we have a Date, reformat to "HH:mm" in London time
        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "HH:mm"
        outputFormatter.timeZone = TimeZone(identifier: "Europe/London")
        
        // 4) Return the final string
        return outputFormatter.string(from: etaDate)
    }


    // MARK: - Get the current “now” in London
    private func londonTimeNow() -> Date {
        // 1) Get the absolute “UTC now”
        let nowUTC = Date()
        
        // 2) Calculate offset for London relative to UTC at this moment
        guard let londonZone = TimeZone(identifier: "Europe/London") else {
            return nowUTC // fallback
        }
        
        let offset = TimeInterval(londonZone.secondsFromGMT(for: nowUTC))
        
        // 3) Return a Date that corresponds to “London local time now”
        return Date(timeInterval: offset, since: nowUTC)
    }
}

struct RestaurantClosedView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var closedMessage: String
    
    var body: some View {
        ZStack {
            Color.red.ignoresSafeArea()
            
            VStack(spacing: 20) {
            
                Text("Restaurant closed")
                    .font(.largeTitle)
                    .bold()
                    .foregroundColor(.white)
                    .padding(.bottom, 20)
                
                IndieFlowerTextEditor(text: $closedMessage)
                    // Hide the default iOS 16+ background
                    .scrollContentBackground(.hidden)
                    // Apply your custom IndieFlower font
                    .font(.custom("IndieFlower", size: 24))
                    .foregroundColor(.black)
                    .padding()
                    // Give the editor a rounded rectangle background with red tint
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(1.0))
                    )
                    // Control height and width
                    .frame(height: 120)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 50)

              
                
                // White "Go online" button
                Button(action: {
                    setTodayOpen(true)
                    dismiss() // Closes this full-screen cover
                }) {
                    Text("Go online")
                        .font(.headline)
                        .foregroundColor(.green)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.white)
                        .cornerRadius(10)
                }
                .padding(.horizontal, 50)
                .padding(.bottom, 50)
            }
        }
    }
}

import SwiftUI

struct IndieFlowerTextEditor: UIViewRepresentable {
    @Binding var text: String
    
    // Your custom font name & size
    private let customFont = UIFont(name: "IndieFlower", size: 24) ?? .systemFont(ofSize: 24)
    
    func makeUIView(context: Context) -> UITextView {
        let textView = UITextView()
        
        // Initial style
        textView.font = customFont
        textView.textColor = .black
        textView.backgroundColor = .clear
        
        textView.isEditable = true
        textView.isScrollEnabled = true
        
        // Use the delegate to sync changes
        textView.delegate = context.coordinator
        return textView
    }
    
    func updateUIView(_ uiView: UITextView, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UITextViewDelegate {
        var parent: IndieFlowerTextEditor
        
        init(_ parent: IndieFlowerTextEditor) {
            self.parent = parent
        }
        
        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
        }
    }
}


private func setTodayOpen(_ isOpen: Bool) {
  // 1) Load your hours array
  let key = "openHours"
  var raw = UserDefaults.standard.array(forKey: key) as? [[String: Any]] ?? []
  
  // 2) Find today’s weekday index (1 = Monday in your model)
  let weekday = Calendar.current.component(.weekday, from: Date())
  // If your DayHours used dayOfWeek 1…7 = Mon…Sun
  // but `Calendar.current.component(.weekday)` returns 1…7 = Sun…Sat,
  // you may need to shift. Adjust as you use it.
  let today = weekday == 1 ? 7 : weekday - 1
  
  // 3) Update the “active” field for the matching day
  raw = raw.map { dict in
    var d = dict
    if let dOfW = dict["day"] as? Int, dOfW == today {
      d["active"] = isOpen
    }
    return d
  }
  
  // 4) Persist locally
  UserDefaults.standard.set(raw, forKey: key)
  
  // 5) JSON-encode and percent-escape
  guard
    let data = try? JSONSerialization.data(withJSONObject: raw, options: []),
    let json = String(data: data, encoding: .utf8),
    let esc = json.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
  else { return }
  
  // 6) Fire your GET
  let shopId = Bundle.main.object(forInfoDictionaryKey: "SHOP_ID") as? String ?? "0"
  let urlS = "https://studionative.io/tools/requests?command=updateShopHours&shopid=\(shopId)&openhours=\(esc)"
    print(urlS)
  guard let url = URL(string: urlS) else { return }
  URLSession.shared.dataTask(with: url).resume()
}


extension Kitchen.KitchenOrder {
    /// Try to parse the given dateString (supports multiple formats if needed).
     func parseDateString(_ dateString: String?) -> Date? {
        guard let raw = dateString, !raw.isEmpty else {
            return nil
        }
        // Adjust to whichever formats you need
        let possibleFormats = [
            "dd-MM-yyyy HH:mm",
            "MM/dd/yyyy hh:mm:ss a"
        ]
        
        for format in possibleFormats {
            let formatter = DateFormatter()
            formatter.dateFormat = format
            formatter.timeZone = TimeZone(identifier: "Europe/London")
            if let date = formatter.date(from: raw) {
                return date
            }
        }
        return nil
    }
    
    /// Return a short "HH:mm" for deliveryTime if it can be parsed, else nil
    var shortDeliveryTime: String? {
        guard let date = parseDateString(deliveryTime) else { return nil }
        return formatToShortTime(date)
    }
    
    /// Return a short "HH:mm" for eta if it can be parsed, else nil
    var shortEtaString: String? {
        guard let date = parseDateString(eta) else { return nil }
        return formatToShortTime(date)
    }
    
    /// Compare deliveryTime vs eta in *minutes*; returns nil if can't parse
    /// (Positive if dt > eta, negative if dt < eta)
    var differenceInMinutesBetweenDeliveryAndEta: Double? {
        guard
            let dtDate = parseDateString(deliveryTime),
            let etaDate = parseDateString(eta)
        else {
            return nil
        }
        let diffSeconds = dtDate.timeIntervalSince(etaDate)
        return diffSeconds / 60.0
    }
    
    /// A small helper to produce "HH:mm" in London time from a Date
    private func formatToShortTime(_ date: Date) -> String {
        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "HH:mm"
        outputFormatter.timeZone = TimeZone(identifier: "Europe/London")
        return outputFormatter.string(from: date)
    }
}

// 1) A global list of date formats you might receive
private let possibleFormats = [
    "dd-MM-yyyy HH:mm",     // e.g. "04-05-2025 12:06"
    "MM/dd/yyyy hh:mm:ss a" // e.g. "5/4/2025 12:06:00 AM"
]

// 2) A global function to parse a date string
private func parseDateString(_ raw: String?) -> Date? {
    guard let raw = raw, !raw.isEmpty else {
        return nil
    }
    for fmt in possibleFormats {
        let formatter = DateFormatter()
        formatter.dateFormat = fmt
        formatter.timeZone = TimeZone(identifier: "Europe/London")
        if let date = formatter.date(from: raw) {
            return date
        }
    }
    return nil
}

// 3) A global function to compute difference in minutes
func minutesDiffBetween(deliveryTime: String?, eta: String?) -> Double? {
    guard
        let deliveryDate = parseDateString(deliveryTime),
        let etaDate = parseDateString(eta)
    else {
        return nil
    }
    let diffSeconds = deliveryDate.timeIntervalSince(etaDate) // can be negative
    return diffSeconds / 60.0
}

struct PurchasesView: View {
    var body: some View {
        // Just a placeholder — add real content as you need
        VStack {
            Text("This is the Purchases screen.")
                .font(.title2)
                .padding()
            
            Spacer()
        }
        // Large title:
        .navigationBarTitle("Purchases", displayMode: .large)
        
    }
}

