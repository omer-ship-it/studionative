import SwiftUI
import Combine
import CoreLocation
#if !APPCLIP
import GoogleMaps
#endif
import Kingfisher
import WebKit

struct Shop: Identifiable, Equatable {
    let id = UUID()
    let name: String
    let coordinate: CLLocationCoordinate2D

    static func ==(lhs: Shop, rhs: Shop) -> Bool {
        lhs.name == rhs.name &&
        lhs.coordinate.latitude == rhs.coordinate.latitude &&
        lhs.coordinate.longitude == rhs.coordinate.longitude
    }
}

final class DeliveryViewModel: ObservableObject {
    @Published var basketItems: [BasketItem] = []
    @Published var deliveryFee: Double = 0.0
    @Published var selectedOrder: Order?
    @Published var deliveryPerson: DeliveryPerson?
    @Published var eta: String = ""
    @Published var progressValue: Double = 0.0
    @Published var hasStartedLiveActivity: Bool = false
    @Published var orderStage: String = "Pending"
    @Published var subtotal: Double = 0.0
    @Published var total: Double = 0.0
    @Published var admin: Int = 0  // <-- 0 if not admin, 1 if admin
    @Published var shops: [Shop] = []
    @Published var isExpanded: Bool = false

    private var cancellables = Set<AnyCancellable>()
    private var pollTimer: AnyCancellable?

    // MARK: - Init Overloads
    init(orderId: String) {
        fetchBasketItems(orderId: orderId)
        selectedOrder?.orderId = orderId
        getOrderStatus(orderId: orderId)
        startPollingOrderStatus()

        // Check if "admin" key exists and is non-empty in UserDefaults
        if let adminValue = UserDefaults.standard.string(forKey: "admin"), !adminValue.isEmpty {
            admin = 1
        } else {
            admin = 0
        }
    }

    init(order: Order) {
        selectedOrder = order
        fetchBasketItems(orderId: order.orderId)
        getOrderStatus(orderId: order.orderId)
        startPollingOrderStatus()
    }

    // MARK: - Delivery Time
    var deliveryDate: Date? {
        parseDate(from: selectedOrder?.deliveryTime ?? "")
    }

    var deliveryDateText: String {
        guard let d = deliveryDate else { return "" }
        let df = DateFormatter()
        df.dateFormat = "E dd/MM HH:mm"
        df.timeZone = TimeZone(identifier: "Europe/London")
        return df.string(from: d)
    }

    // MARK: - Networking

    /// Fetch the items in the basket for a given order
    func fetchBasketItems(orderId: String) {
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=getItems&id=\(orderId)")
        else { return }

        URLSession.shared.dataTaskPublisher(for: url)
            .map(\.data)
            .map { String(data: $0, encoding: .utf8) ?? "" }
            .map { resp -> ([BasketItem], Double, Double) in
                let parts = resp.split(separator: "*")
                // 1) Extract each item
                let items = parts.compactMap { p -> BasketItem? in
                    let c = p.split(separator: "$")
                    guard c.count >= 3, let price = Double(c[2]) else { return nil }
                    return BasketItem(amount: Int(c[0]) ?? 0, name: String(c[1]), price: price)
                }
                // 2) Extract the single 'deliveryFee'
                let fee = parts.compactMap { p -> Double? in
                    let c = p.split(separator: "$")
                    return (c.count == 2 && c[0] == "deliveryFee") ? Double(c[1]) : nil
                }.first ?? 0.0

                // 3) Extract the single 'discount'
                let discountVal = parts.compactMap { p -> Double? in
                    let c = p.split(separator: "$")
                    return (c.count == 2 && c[0] == "discount") ? Double(c[1]) : nil
                }.first ?? 0.0

                return (items, fee, discountVal)
            }
            .replaceError(with: ([], 0.0, 0.0))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] (items, fee, discount) in
                guard let self = self else { return }
                self.basketItems = items
                self.deliveryFee = fee
                if let existingOrder = self.selectedOrder {
                    var newOrder = existingOrder
                    newOrder.discount = discount
                    self.selectedOrder = newOrder
                } else {
                    self.selectedOrder = Order(orderId: orderId,
                                               deliveryTime: "",
                                               status: 0,
                                               pod: "",
                                               discount: discount,
                                               shopLatitude: 0.0,
                                               shopLongitude: 0.0,
                                               deliveryLatitude: 0.0,
                                               deliveryLongitude: 0.0)
                }
                self.updateSummary()
            }
            .store(in: &cancellables)
    }

    /// Retrieve status for the given order ID
    func getOrderStatus(orderId: String) {
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=getOrderStatus&orderId=\(orderId)")
        else { return }

        URLSession.shared.dataTaskPublisher(for: url)
            .map(\.data)
            .map { String(data: $0, encoding: .utf8) ?? "" }
            .receive(on: DispatchQueue.main)
            .sink { _ in
                // optionally handle completion
            } receiveValue: { [weak self] results in
                guard let self = self else { return }
                let comp = results.split(separator: "|", omittingEmptySubsequences: false).map { String($0) }
                guard comp.count > 10 else { return }

                // If there's no selectedOrder, create a minimal one
                if self.selectedOrder == nil {
                    self.selectedOrder = Order(orderId: orderId, deliveryTime: "", status: 0, pod: "",
                                               discount: 0.0, shopLatitude: 0.0, shopLongitude: 0.0,
                                               deliveryLatitude: 0.0, deliveryLongitude: 0.0)
                }

                // Parse data
                self.selectedOrder?.status = Int(comp[1]) ?? 0
                self.selectedOrder?.deliveryTime = comp[2]
                self.selectedOrder?.pod = comp[3]
                
                let dName = comp[5]
                let dPhone = comp[6]
                self.deliveryPerson = DeliveryPerson(name: dName, phone: dPhone)

                if let sLat = Double(comp[7]), let sLng = Double(comp[8]) {
                    self.selectedOrder?.shopLatitude = sLat
                    self.selectedOrder?.shopLongitude = sLng
                }
                let maybeALat = Double(comp[9])
                let maybeALng = Double(comp[10])

                // If we can't parse A lat/lng, set them to 0
                if maybeALat == nil || maybeALng == nil {
                    self.selectedOrder?.deliveryLatitude = 0.0
                    self.selectedOrder?.deliveryLongitude = 0.0
                } else {
                    self.selectedOrder?.deliveryLatitude = maybeALat!
                    self.selectedOrder?.deliveryLongitude = maybeALng!
                }

                var lastModifiedDate: Date? = nil
                if comp.count > 11 {
                    lastModifiedDate = self.parseDate(from: comp[11])
                }

                // Delivery date
                let deliveryDate = self.parseDate(from: comp[2])
                if let dDate = deliveryDate {
                    self.updateETA(with: dDate, lastModified: lastModifiedDate)
                }
                self.updateOrderStage()

                // Build the shops array for the map
                if let sLat = self.selectedOrder?.shopLatitude,
                   let sLng = self.selectedOrder?.shopLongitude
                {
                    let shopMarker = Shop(name: "Shop Location",
                                          coordinate: CLLocationCoordinate2D(latitude: sLat, longitude: sLng))
                    if let aLat = maybeALat, let aLng = maybeALng, !(aLat == 0.0 && aLng == 0.0) {
                        let deliveryMarker = Shop(name: "Delivery Location",
                                                  coordinate: CLLocationCoordinate2D(latitude: aLat, longitude: aLng))
                        self.shops = [shopMarker, deliveryMarker]
                    } else {
                        self.shops = [shopMarker]
                    }
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Polling Timer
    private func startPollingOrderStatus() {
        pollTimer = Timer.publish(every: 20, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self = self, let orderId = self.selectedOrder?.orderId else { return }
                if let status = self.selectedOrder?.status, (status == 5 || status == 7) {
                    self.stopPollingOrderStatus()
                    return
                }
                self.getOrderStatus(orderId: orderId)
            }
    }

    private func stopPollingOrderStatus() {
        pollTimer?.cancel()
        pollTimer = nil
    }

    deinit {
        pollTimer?.cancel()
    }

    // MARK: - Summary
    func updateSummary() {
        let sum = basketItems.reduce(0.0) {
            $0 + (Double($1.amount) * $1.price * getPricePercentage())
        }
        subtotal = sum
        let discountVal = selectedOrder?.discount ?? 0.0
        total = sum + deliveryFee - discountVal
    }

    // MARK: - Date
    func parseDate(from s: String) -> Date? {
        let possibleFormats = [
            "dd-MM-yyyy HH:mm",
            "MM/dd/yyyy hh:mm:ss a",
            "M/d/yyyy h:mm:ss a",
            "dd/MM/yyyy HH:mm"
        ]
        for format in possibleFormats {
            let df = DateFormatter()
            df.dateFormat = format
            df.timeZone = TimeZone(identifier: "Europe/London")
            if let date = df.date(from: s) {
                return date
            }
        }
        return nil
    }

    // MARK: - ETA
    private func updateETA(with d: Date, lastModified: Date?) {
        guard let status = selectedOrder?.status else { return }
        let isPickup = (selectedOrder?.pickup == "1")
        let actionOngoing = isPickup ? "Collection" : "Delivery"
        let actionPast = isPickup ? "Collection" : "Delivered"
        let actionCanceled = "Canceled"

        let tz = TimeZone(identifier: "Europe/London")!
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz

        let now = Date()
        // If the scheduled time is more than 5 min in the past, show "delivered" or "canceled"
        if d < now.addingTimeInterval(-5 * 60) {
            let df = DateFormatter()
            df.dateFormat = "E dd/MM HH:mm"
            df.timeZone = tz
            if status == 7 {
                eta = "\(actionCanceled) at \(df.string(from: d))"
            } else {
                eta = "\(actionPast) at \(df.string(from: d))"
            }
            return
        }

        // If status==4 => "Within XX min" or "Arriving soon"
        if status == 4 && d > now {
            let minutesRemaining = Int(d.timeIntervalSince(now) / 60)
            if minutesRemaining > 1 {
                eta = "\(actionOngoing) within \(minutesRemaining + 5) min"
            } else {
                eta = "Arriving soon"
            }
            return
        }

        // Otherwise, show "Delivery today at HH:mm" or "Delivery tomorrow at HH:mm"
        let tf = DateFormatter()
        tf.dateFormat = "HH:mm"
        tf.timeZone = tz
        let sameDay = cal.isDate(d, inSameDayAs: now)
        if sameDay {
            eta = "\(actionOngoing) today at \(tf.string(from: d))"
        } else {
            let df = DateFormatter()
            df.dateFormat = "E dd/MM HH:mm"
            df.timeZone = tz
            eta = "\(actionOngoing) at \(df.string(from: d))"
        }

        // Update progress bar if we have lastModified
        if let lm = lastModified {
            let total = d.timeIntervalSince(lm)
            let elapsed = now.timeIntervalSince(lm)
            progressValue = max(0, min(elapsed / total, 1))
        } else {
            progressValue = 0.0
        }
    }

    private func updateOrderStage() {
        switch selectedOrder?.status {
        case 0: orderStage = "New"
        case 1: orderStage = "Processing"
        case 2: orderStage = "Prepared"
        case 3: orderStage = "Driver Assigned"
        case 4: orderStage = "Out for Delivery"
        case 5: orderStage = "Completed"
        default: orderStage = "Unknown"
        }
    }

    // MARK: - Live Activity stubs
    func startDeliveryLiveActivity(orderId: String, eta: String, orderStage: String, progress: Double,
                                   lastModified: Date, deliveryTime: Date, driver: String) {}

    func updateDeliveryLiveActivity(eta: String, orderStage: String, progress: Double,
                                    lastModified: Date, deliveryTime: Date, driver: String) {}

    func endAllLiveActivities() {}
}

#if !APPCLIP
struct GoogleMapView: UIViewRepresentable {
    let shops: [Shop]

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> GMSMapView {
        let mapView = GMSMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.setMinZoom(12, maxZoom: 20)
        context.coordinator.mapView = mapView
        return mapView
    }

    func updateUIView(_ uiView: GMSMapView, context: Context) {
        guard !shops.isEmpty else { return }

        let shopsChanged = shops != context.coordinator.lastShops
        if shopsChanged {
            uiView.clear()
            var bounds = GMSCoordinateBounds()
            for shop in shops {
                let marker = GMSMarker(position: shop.coordinate)
                marker.title = shop.name
                // If it's the shop location, attempt to load brand icon
                if shop.name == "Shop Location" {
                    if let url = URL(string: getBrandIcon()) {
                        let processor = ResizingImageProcessor(
                            referenceSize: CGSize(width: 30, height: 30),
                            mode: .aspectFit
                        )
                        KingfisherManager.shared.retrieveImage(
                            with: url,
                            options: [.processor(processor),
                                      .scaleFactor(UIScreen.main.scale),
                                      .cacheOriginalImage]
                        ) { result in
                            switch result {
                            case .success(let value):
                                marker.icon = value.image
                            case .failure:
                                break
                            }
                        }
                    }
                } else {
                    marker.icon = createUberStyleMarkerIcon()
                }
                marker.map = uiView
                bounds = bounds.includingCoordinate(shop.coordinate)
            }
            context.coordinator.lastShops = shops
            fitBounds(uiView, bounds: bounds)
        }

        if let lastPos = context.coordinator.lastCameraPosition {
            uiView.camera = lastPos
        }
        context.coordinator.lastCameraPosition = uiView.camera
    }

    private func fitBounds(_ mapView: GMSMapView, bounds: GMSCoordinateBounds) {
        let isDegenerate = (bounds.southWest.latitude == bounds.northEast.latitude &&
                            bounds.southWest.longitude == bounds.northEast.longitude)
        if isDegenerate {
            let firstShop = shops.first!
            let camera = GMSCameraPosition(target: firstShop.coordinate, zoom: 15)
            mapView.camera = camera
        } else {
            let insets = UIEdgeInsets(top: 50, left: 50, bottom: 50, right: 50)
            let update = GMSCameraUpdate.fit(bounds, with: insets)
            mapView.moveCamera(update)
        }
    }

    class Coordinator: NSObject, GMSMapViewDelegate {
        var parent: GoogleMapView
        var mapView: GMSMapView?
        var lastShops: [Shop] = []
        var lastCameraPosition: GMSCameraPosition?
        var hasUserInteracted = false

        init(_ parent: GoogleMapView) {
            self.parent = parent
        }

        func mapView(_ mapView: GMSMapView, didChange position: GMSCameraPosition) {
            hasUserInteracted = true
        }

        func mapView(_ mapView: GMSMapView, idleAt position: GMSCameraPosition) {
            lastCameraPosition = position
        }
    }
}
#endif

func createUberStyleMarkerIcon() -> UIImage {
    let size = CGSize(width: 24, height: 24)
    let renderer = UIGraphicsImageRenderer(size: size)
    return renderer.image { context in
        let cgContext = context.cgContext
        let rect = CGRect(origin: .zero, size: size)
        cgContext.setFillColor(UIColor.black.cgColor)
        cgContext.fillEllipse(in: rect)

        let dotDiameter: CGFloat = 8
        let dotOrigin = CGPoint(
            x: (size.width - dotDiameter) / 2,
            y: (size.height - dotDiameter) / 2
        )
        cgContext.setFillColor(UIColor.white.cgColor)
        cgContext.fillEllipse(
            in: CGRect(origin: dotOrigin, size: CGSize(width: dotDiameter, height: dotDiameter))
        )
    }
}

struct TrackerView: View {
    @StateObject private var viewModel: DeliveryViewModel
    @StateObject private var webContainer = WebViewContainer()

    @State private var sheetHeight: CGFloat = UIScreen.main.bounds.height * 0.8
    private let minSheetHeight = UIScreen.main.bounds.height * 0.5
    private let maxSheetHeight = UIScreen.main.bounds.height * 0.8

    @Environment(\.dismiss) private var dismiss

    private var isDelivered: Bool {
            viewModel.selectedOrder?.status == 5        // 5 == Completed
        }

    init(order: Order) {
        _viewModel = StateObject(wrappedValue: DeliveryViewModel(order: order))
    }

    var body: some View {
        GeometryReader { geo in
            if isDelivered {
                BottomSheetView(
                    viewModel: viewModel,
                    sheetHeight: .constant(geo.size.height),   // ignore drag
                    basketItems: viewModel.basketItems,
                    deliveryFee: viewModel.deliveryFee,
                    discount: viewModel.selectedOrder?.discount ?? 0,
                    subtotal: viewModel.subtotal,
                    total: viewModel.total,
                    driverName: viewModel.deliveryPerson?.name ?? "Driver",
                    driverPhone: viewModel.deliveryPerson?.phone ?? "",
                    driverRating: "4.90",
                    orderStage: viewModel.orderStage,
                    etaText: viewModel.eta,
                    orderStatus: viewModel.selectedOrder?.status ?? 0,
                    deliveryDate: viewModel.deliveryDate,
                    orderId: viewModel.selectedOrder?.orderId ?? ""
                )
                .frame(height: geo.size.height)
                .edgesIgnoringSafeArea(.all)
            }
            // ─────────────── NORMAL MAP + SHEET WHILE IN‑PROGRESS ───────────────
            else {
                VStack(spacing: 0) {
                    ZStack(alignment: .topLeading) {
                        if !viewModel.shops.isEmpty {
#if !APPCLIP
                            GoogleMapView(shops: viewModel.shops)
                                .frame(height: geo.size.height - sheetHeight)
                                .clipped()
#else
                            // A lightweight fallback, e.g. Apple MapKit snapshot or a static image
                            Color.gray.frame(height: geo.size.height - sheetHeight)
#endif
                        }
                        Button(action: { dismiss() }) {
                            Image(systemName: "arrow.left")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 18, height: 18)
                                .padding(13)
                                .background(Color.white)
                                .clipShape(Circle())
                                .shadow(
                                    color: Color.black.opacity(0.2),
                                    radius: 4,
                                    x: 0,
                                    y: 2
                                )
                        }
                        .padding(.leading, 12)
                        .padding(.top, 50)
                    }
                    
                    BottomSheetView(
                        viewModel: viewModel,
                        sheetHeight: $sheetHeight,
                        basketItems: viewModel.basketItems,
                        deliveryFee: viewModel.deliveryFee,
                        discount: viewModel.selectedOrder?.discount ?? 0.0,
                        subtotal: viewModel.subtotal,
                        total: viewModel.total,
                        driverName: viewModel.deliveryPerson?.name ?? "Driver",
                        driverPhone: viewModel.deliveryPerson?.phone ?? "",
                        driverRating: "4.90",
                        orderStage: viewModel.orderStage,
                        etaText: viewModel.eta,
                        orderStatus: viewModel.selectedOrder?.status ?? 0,
                        deliveryDate: viewModel.deliveryDate,
                        orderId: viewModel.selectedOrder?.orderId ?? ""
                    )
                    .frame(height: sheetHeight)
                }
            }
            }
        .navigationBarHidden(!isDelivered)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)          // keeps centred title
        .toolbar {
            // centred title with custom font
            ToolbarItem(placement: .principal) {
                Text("Delivered at \(viewModel.deliveryDateText)")
                    .appFont(size: 18, weight: .bold)     // ← your custom font
            }
            // single chevron back button
            ToolbarItem(placement: .navigationBarLeading) {
                Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                }
            }
        }
        .edgesIgnoringSafeArea(.top)
        
    }
}


struct BottomSheetView: View {
    @ObservedObject var viewModel: DeliveryViewModel
    @Binding var sheetHeight: CGFloat

    let basketItems: [BasketItem]
    let deliveryFee: Double
    let discount: Double
    let subtotal: Double
    let total: Double
    let driverName: String
    let driverPhone: String
    let driverRating: String
    let orderStage: String
    let etaText: String
    let orderStatus: Int
    let deliveryDate: Date?
    let orderId: String

    @State private var showInvoiceSheet = false
    @State private var isPrintButtonLoading = false
    @State private var isPrintButtonDisabled = false
    @State private var debugImage: UIImage? = nil
    @State private var showDebugImage = false

    private let minHeight = UIScreen.main.bounds.height * 0.5
    private let maxHeight = UIScreen.main.bounds.height * 0.8

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 16).fill(Color.white)
            VStack(spacing: 0) {
                Capsule()
                    .fill(Color(red: 243/255, green: 243/255, blue: 243/255))
                    .frame(width: 40, height: 4)
                    .padding(.top, 8)

                Text(etaText.isEmpty ? "Delivery Time" : etaText)
                    .foregroundColor(getColor(forKey: "textColor"))
                    .invoiceFont(size: 18, weight: .bold)
                    .padding(.top, 15)
                    .padding(.bottom, 18)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        itemsCard
                        helpCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 50)
                }
                .scrollDisabled(sheetHeight < maxHeight)

                // Only show if user is admin
              
                    printButton
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                
            }
        }
        .frame(height: sheetHeight)
        .cornerRadius(16, corners: [.topLeft, .topRight])
        .gesture(
            DragGesture()
                .onChanged { value in
                    let newHeight = sheetHeight - value.translation.height
                    if newHeight >= minHeight && newHeight <= maxHeight {
                        sheetHeight = newHeight
                    }
                }
                .onEnded { _ in
                    let midPoint = (minHeight + maxHeight) / 2
                    withAnimation(.easeInOut) {
                        sheetHeight = (sheetHeight < midPoint) ? minHeight : maxHeight
                    }
                }
        )
        .sheet(isPresented: $showDebugImage) {
            if let debugImage = debugImage {
                VStack {
                    Text("Snapshot Debug View")
                        .foregroundColor(getColor(forKey: "textColor"))
                        .font(.headline)
                        .padding()
                    Image(uiImage: debugImage)
                        .resizable()
                        .scaledToFit()
                        .padding()
                }
            }
        }
        .sheet(isPresented: $showInvoiceSheet) {
            if let order = viewModel.selectedOrder {
                InvoiceView(
                    order: order,
                    basketItems: viewModel.basketItems,
                    deliveredAt: viewModel.deliveryDateText
                )
            } else {
                Text("No order found.")
                    .foregroundColor(getColor(forKey: "textColor"))
            }
        }
    }

    // MARK: - Print Button
    private var printButton: some View {
        VStack {
            Divider().padding(.bottom, 5)
            Button(action: {
                if viewModel.selectedOrder?.pickup == "1" {
                    // If pickup => mark status=5 (collected)
                    if let orderId = viewModel.selectedOrder?.orderId {
                        let shopValue = "23"
                        let urlString =
                          "https://minitel.co.uk/https/request?command=updateOrderStatus&orderId=\(orderId)&status=5&shop=\(shopValue)"

                        guard let url = URL(string: urlString) else { return }
                        URLSession.shared.dataTask(with: url) { data, response, error in
                            if let error = error {
                                print("Error updating order status: \(error.localizedDescription)")
                                return
                            }
                            guard let data = data,
                                  let responseString = String(data: data, encoding: .utf8)
                            else {
                                print("No response data or unable to decode as string.")
                                return
                            }
                            print("Order status updated: \(responseString)")
                        }.resume()
                    }
                } else {
                    // Normal "Print" flow
                     prefetchImagesThenCaptureSnapshot()
                }
            }) {
                if isPrintButtonLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(Color.blue)
                        .cornerRadius(10)
                } else {
                    Text(viewModel.selectedOrder?.pickup == "1" ? "Collected" : "Print")
                        .foregroundColor(.white)
                        .font(.headline)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(getColor(forKey: "textColor"))
                        .cornerRadius(10)
                }
            }
            .disabled(isPrintButtonDisabled)
        }
    }
    
    func prefetchImagesThenCaptureSnapshot() {
        let imageURLs = [
            URL(string: getIconInvoice()),
            URL(string: getDoodle())
        ].compactMap { $0 }

        let prefetcher = ImagePrefetcher(urls: imageURLs) { _, _, _ in
            DispatchQueue.main.async {
                self.captureSnapshot()
            }
        }
        prefetcher.start()
    }

    private func captureSnapshot() {
        isPrintButtonDisabled = true
        isPrintButtonLoading = true
        let maxWidth: CGFloat = 400
        let maxHeight: CGFloat = .greatestFiniteMagnitude
        if let image = itemsCard.snapshot(maxSize: CGSize(width: maxWidth, height: maxHeight)) {
            self.debugImage = image
          //  self.showDebugImage = true
            #if !APPCLIP
            let printerManager = PrinterManager()
            printerManager.printImage(image: image)
            #endif
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.isPrintButtonLoading = false
            self.isPrintButtonDisabled = false
        }
    }

    // MARK: - Items Card
    var itemsCard: some View {
        ScrollView {
            VStack(spacing: 20) {
                KFImage(URL(string: getIconInvoice()))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 200)
                    .padding(.top, 20)

                Text("#\(orderId)")
                    .foregroundColor(getColor(forKey: "textColor"))
                    .invoiceFont(size: 18, weight: .bold)

                dividerView
                    .padding(.horizontal)
                    .foregroundColor(getColor(forKey: "textColor"))

                VStack(alignment: .center, spacing: 4) {
                    Text(viewModel.selectedOrder?.customerName ?? "")
                        .foregroundColor(getColor(forKey: "textColor"))
                        .invoiceFont(size: 16, weight: .regular)
                        .padding(.top, -10)

                    Text(viewModel.selectedOrder?.address ?? "")
                        .foregroundColor(getColor(forKey: "textColor"))
                        .invoiceFont(size: 16, weight: .regular)
                        .padding(.top, -10)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(basketItems) { item in
                        HStack(alignment: .top) {
                            Text("\(item.amount) x")
                                .foregroundColor(getColor(forKey: "textColor"))
                                .invoiceFont(size: 16, weight: .regular)

                            Text(item.name)
                                .foregroundColor(getColor(forKey: "textColor"))
                                .invoiceFont(size: 16, weight: .regular)

                            Spacer()
                            if item.price == 0 {
                                Text("Reward")
                                    .foregroundColor(getColor(forKey: "textColor"))
                                    .invoiceFont(size: 16, weight: .regular)
                            } else {
                                Text("£\(String(format: "%.2f", item.price * Double(item.amount)))")
                                    .foregroundColor(getColor(forKey: "textColor"))
                                    .invoiceFont(size: 16, weight: .regular)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                dividerView
                    .padding(.horizontal)
                    .padding(.top, 10)

                VStack(alignment: .leading, spacing: 8) {
                   
                    rowLabelValue(label: "Subtotal", value: "£\(String(format: "%.2f", subtotal))")
                    
                    // Hide if pickup == "1"
                    if viewModel.selectedOrder?.pickup != "1" {
                        rowLabelValue(label: "Delivery", value: "£\(String(format: "%.2f", deliveryFee))")
                    }
                       
                    if discount > 0 {
                        rowLabelValue(label: "Discount", value: "-£\(String(format: "%.2f", discount))")
                    }

                    HStack {
                        Text("Total")
                            .foregroundColor(getColor(forKey: "textColor"))
                            .invoiceFont(size: 16, weight: .bold)
                        Spacer()
                        Text("£\(String(format: "%.2f", total))")
                            .foregroundColor(getColor(forKey: "textColor"))
                            .invoiceFont(size: 16, weight: .bold)
                    }
                    
                }
                .padding(.horizontal, 16)
                if shopId == "1" {
                    Text("We love you too\(firstNameOrBlank)!")
                        .font(.custom("Kalam-Regular", size: 22))
                        .foregroundColor(.black)
                        .padding(.top, 0)
                }
                if getDoodle().count > 10 {
                    KFImage(URL(string: getDoodle()))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 250)
                }
            }
            .padding(.bottom, 120)
            .frame(maxWidth: .infinity)
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: Color.black.opacity(0.1), radius: 5, x: 0, y: 3)
        }
    }
    private var firstNameOrBlank: String {
        // Example only—update to match your data model
      let name = viewModel.selectedOrder?.customerName ?? ""
        let fullName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = fullName.split(separator: " ")
        if let first = parts.first, !first.isEmpty, first != "Hello" {
            return " \(first)"  // e.g., " John"
        }
        return ""
    }

    

    private var dividerView: some View {
        Rectangle()
            .frame(height: 1)
            .foregroundColor(getColor(forKey: "textColor"))
    }

    private func rowLabelValue(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundColor(getColor(forKey: "textColor"))
                .invoiceFont(size: 16, weight: .regular)
            Spacer()
            Text(value)
                .foregroundColor(getColor(forKey: "textColor"))
                .invoiceFont(size: 16, weight: .regular)
        }
    }

    // MARK: - Help & Support Card
    private var helpCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Help & Support")
                .foregroundColor(getColor(forKey: "textColor"))
                .invoiceFont(size: 16, weight: .bold)
                .lineSpacing(6)
            VStack(spacing: 0) {
                HStack {
                    Text("Chat with support")
                        .foregroundColor(getColor(forKey: "textColor"))
                        .invoiceFont(size: 16, weight: .regular)
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .frame(height: 50)
                .contentShape(Rectangle())
                .onTapGesture {
                    openWhatsAppChat(orderId: orderId)
                }
                Divider()
                HStack {
                    Text("View invoice")
                        .foregroundColor(getColor(forKey: "textColor"))
                        .invoiceFont(size: 16, weight: .regular)
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .frame(height: 50)
                .contentShape(Rectangle())
                .onTapGesture {
                    showInvoiceSheet = true
                }
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.05), radius: 3, x: 0, y: 2)
        )
    }
}

// MARK: - External Helpers
func openWhatsAppChat(orderId: String) {
    let phoneNumber = "447522552608"
    let message = "Hey, order #\(orderId)?"
    let urlString = "whatsapp://send?phone=\(phoneNumber)&text=\(message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"
    guard let url = URL(string: urlString),
          UIApplication.shared.canOpenURL(url) else { return }
    UIApplication.shared.open(url, options: [:], completionHandler: nil)
}

func callDriverPhone(_ phone: String) {
    let phoneString = "tel://\(phone)"
    if let callURL = URL(string: phoneString), UIApplication.shared.canOpenURL(callURL) {
        UIApplication.shared.open(callURL)
    }
}

func openSMSApp(to phone: String) {
    let smsString = "sms:\(phone)"
    if let smsURL = URL(string: smsString), UIApplication.shared.canOpenURL(smsURL) {
        UIApplication.shared.open(smsURL)
    }
}


class WebViewCoordinator: NSObject, WKNavigationDelegate {
    var onLoaded: (() -> Void)?
    var container: WebViewContainer
    init(container: WebViewContainer) {
        self.container = container
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        onLoaded?()
    }
}

class WebViewContainer: ObservableObject {
    @Published var webView: WKWebView = WKWebView()
}

struct WebView: UIViewRepresentable {
    @ObservedObject var container: WebViewContainer
    let url: URL
    var onLoaded: (() -> Void)?
    func makeCoordinator() -> WebViewCoordinator {
        let coordinator = WebViewCoordinator(container: container)
        coordinator.onLoaded = onLoaded
        return coordinator
    }
    func makeUIView(context: Context) -> WKWebView {
        let webView = container.webView
        webView.navigationDelegate = context.coordinator
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        let cssStyle = """
        var style = document.createElement('style');
        style.innerHTML = 'html, body { zoom: 0.5; overflow: hidden; width: 100%; height: 100%; display: flex; align-items: center; justify-content: center; }';
        document.head.appendChild(style);
        """
        let userScript = WKUserScript(source: cssStyle, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        webView.configuration.userContentController.addUserScript(userScript)
        webView.load(URLRequest(url: url))
        return webView
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat
    var corners: UIRectCorner
    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}
