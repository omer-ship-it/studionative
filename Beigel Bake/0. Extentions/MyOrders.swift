import SwiftUI

struct MyOrders: View {
    @StateObject private var viewModel = MyOrdersViewModel()
    @StateObject private var adminModel = AdminModel()
    @State private var selectedOrder: Order?
    @State private var showOrderView = false
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemGroupedBackground)
                    .ignoresSafeArea()

                VStack {
                    if viewModel.loading {
                        ProgressView("Loading...")
                            .appFont(size: 16, weight: .regular)
                            .foregroundColor(.gray)
                    } else if viewModel.orders.isEmpty {
                        Text("Your orders will appear here")
                            .appFont(size: 16, weight: .regular)
                            .foregroundColor(.gray)
                            .padding()
                    } else {
                        List(viewModel.orders) { order in
                            VStack(spacing: 0) {
                                OrderStatusView(
                                    orderStatus: order.pickup == "1" ? "Collection" : getStatusText(for: String(order.status)),
                                    orderDate: order.deliveryTime,
                                    productImages: order.images?.split(separator: "*").map(String.init) ?? [],
                                    orderAgainAction: {
                                        // ...
                                    },
                                    detailsAction: {
                                        adminModel.selectedOrder = order
                                        self.showOrderView = true
                                    },
                                    pickup: order.pickup ?? "0",
                                    selectedOrder: Binding(get: { self.selectedOrder }, set: { self.selectedOrder = $0 }),
                                    showOrderView: $showOrderView,
                                    pastOrder: order
                                )
                                Divider().padding(.leading)
                            }
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets())
                        }
                        .listStyle(.insetGrouped)
                    }
                }

                NavigationLink(
                    destination: TrackerDestinationView()
                        .id(adminModel.selectedOrder?.orderId ?? UUID().uuidString),
                    isActive: $showOrderView
                ) {
                    EmptyView()
                }
            }
            .toolbarBackground(.clear, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Order history")
                        .foregroundColor(getColor(forKey: "textColor", defaultColor: .black))
                        .appFont(size: 18, weight: .semibold)
                }
            }
            .onAppear {
                viewModel.fetchOrders()
            }
        }
    }

    @ViewBuilder
    private func TrackerDestinationView() -> some View {
        if let order = adminModel.selectedOrder {
            TrackerView(order: order)
        } else {
            EmptyView()
        }
    }

    private func getStatusText(for statusCode: String) -> String {
        switch statusCode {
        case "1": return "Order placed"
        case "2": return "Allocated"
        case "3": return "Picked up"
        case "4": return "En route"
        case "5": return "Delivered"
        case "7": return "Cancelled"
        default: return "Unknown status"
        }
    }
}

class MyOrdersViewModel: ObservableObject {
    @Published var orders: [Order] = []
    @Published var loading = true
    
    func fetchOrders() {
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=getLastOrders&cid=\(userId)&shop=\(shopId)") else {
            print("Invalid URL")
            return
        }
        URLSession.shared.dataTask(with: url) { data, _, error in
            DispatchQueue.main.async {
                self.loading = false
                if let data = data {
                    let responseString = String(data: data, encoding: .utf8)
                    self.orders = self.parseOrders(responseString ?? "")
                } else if let error = error {
                    print("HTTP Request failed: \(error)")
                }
            }
        }.resume()
    }
    
    func parseOrders(_ response: String) -> [Order] {
        response.split(separator: "$").compactMap { orderString in
            let orderDetails = orderString.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            if orderDetails.count >= 12 {
                return Order(
                    orderId: orderDetails[3],
                    customerName: "",
                    postcode: orderDetails[6],
                    address: orderDetails[5],
                    pickupTime: "",
                    deliveryTime: convertDateString(orderDetails[4]) ?? "Invalid Date",
                    status: Int(orderDetails[1]) ?? 0,
                    packed: 0,
                    phone: "",
                    total: Double(orderDetails[0]) ?? 0.0,
                    icon: "",
                    pickupImageUrl: orderDetails[10],
                    deliveryImageUrl: orderDetails[11],
                    allocatedTime: "",
                    pickupETA: "",
                    courierId: "",
                    courierName: orderDetails[7],
                    courierPhone: orderDetails[8],
                    lifecycle: orderDetails[9],
                    images: orderDetails[2],
                    pickup: orderDetails[12]
                )
            }
            return nil
        }
    }

    private func getStatusText(for statusCode: String) -> String {
        switch statusCode {
        case "1": return "Order placed"
        case "2": return "Allocated"
        case "3": return "Picked up"
        case "4": return "En route"
        case "5": return "Delivered"
        case "7": return "Cancelled"
        default: return "Unknown status"
        }
    }
    
    private func convertDateString(_ inputDateString: String) -> String? {
        let inputFormatter = DateFormatter()
        inputFormatter.dateFormat = "M/dd/yyyy h:mm:ss a"
        inputFormatter.locale = Locale(identifier: "en_US_POSIX")

        if let date = inputFormatter.date(from: inputDateString) {
            let outputFormatter = DateFormatter()
            outputFormatter.dateFormat = "E dd/MM HH:mm"
            return outputFormatter.string(from: date)
        }
        return nil
    }
}


