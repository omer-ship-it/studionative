import SwiftUI
import Kingfisher

struct OrdersView: View {
    @StateObject var viewModel = AdminModel()
    @State private var timer: Timer?
    @State private var showLoginView = false
    @State private var navigateToChatsView = false
    @State private var navigateToOrderView = false
    @State private var date: String?
    @Environment(\.colorScheme) var colorScheme
    @EnvironmentObject var appState: AppState
    @State private var showEmptyOrdersText = false
    init(date: String? = nil) {
        _date = State(initialValue: date)
    }

    var body: some View {
        ZStack {
            if viewModel.filteredOrders.isEmpty {
                Text("Your orders will appear here")
                    .font(.headline)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding()
                    .padding(.top, -100)
                    .opacity(showEmptyOrdersText ? 1 : 0)
                    .animation(.easeIn(duration: 1), value: showEmptyOrdersText)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            showEmptyOrdersText = true
                        }
                    }
            } else {
                List {
                    let selfCollectionOrders = viewModel.filteredOrders.filter { $0.pickup == "1" }
                    if !selfCollectionOrders.isEmpty {
                        Section(header: Text("SELF COLLECTION").font(.subheadline)
                            .foregroundColor(colorScheme == .dark ? .white : .black)
                            .padding(.vertical, 5)) {
                            ForEach(selfCollectionOrders, id: \.id) { order in
                                OrderRow(order: order, viewModel: viewModel)
                                    .onTapGesture {
                                        viewModel.selectedOrder = order
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                            navigateToOrderView = true
                                        }
                                    }
                            }
                        }
                    }
                    ForEach(groupOrdersByStatus(), id: \.status) { statusGroup in
                        Section(header: sectionHeader(forStatus: statusGroup.status)) {
                            ForEach(statusGroup.orders.filter { $0.pickup != "1" }, id: \.id) { order in
                                OrderRow(order: order, viewModel: viewModel)
                                    .onTapGesture {
                                        viewModel.selectedOrder = order
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                            navigateToOrderView = true
                                        }
                                    }
                            }
                        }
                    }
                }
                .listStyle(PlainListStyle())
                .scrollIndicators(.hidden)
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        UIScrollView.appearance().showsVerticalScrollIndicator = false
                    }
                }
                .onDisappear {
                    UIScrollView.appearance().showsVerticalScrollIndicator = true
                }
            }
        }
        .onAppear {
            adminUser = true
            checkIfLoggedIn()
        }
        .navigationTitle(
            date == nil ?
                (viewModel.todayOrders.isEmpty ?
                    "Today" :
                    "Today(\(viewModel.todayOrders.count)) £\(String(format: "%.2f", viewModel.todayTotalPrice))"
                ) :
                (viewModel.todayOrders.isEmpty ?
                    formattedDate() :
                    "\(formattedDate()) (\(viewModel.todayOrders.count)) £\(String(format: "%.2f", viewModel.todayTotalPrice))"
                )
        )
        .toolbarBackground(Color.white, for: .navigationBar)
        .navigationBarTitleDisplayMode(date == nil ? .large : .inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if viewModel.currentAdminType == .admin {
                    Button(action: { navigateToChatsView = true }) {
                        Image(systemName: "message").font(.subheadline)
                    }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button(action: { appState.rootView = .user }) {
                        Label("Shop", systemImage: "circle.grid.2x2.fill")
                    }
                    Button(action: { appState.rootView = .reports }) {
                        Label("Reports", systemImage: "list.bullet")
                    }
                    Button(action: {
                        if let appDomain = Bundle.main.bundleIdentifier {
                            UserDefaults.standard.removePersistentDomain(forName: appDomain)
                        }
                        UserDefaults.standard.synchronize()
                        
                        appState.fetchAndSaveAssets() { hasDynamicSplash in
                       
                            DispatchQueue.main.async {
                                appState.rootView = .user
                            }
                        }
                    }) {
                        Label("Logout", systemImage: "person.crop.circle.badge.xmark")
                    }
                } label: {
                    let userEmail = UserDefaults.standard.string(forKey: "uEmail") ?? ""
                    let initials = userEmail.components(separatedBy: "@").first?.prefix(2).uppercased() ?? "??"
                    Text(initials)
                        .appFont(size: 13)
                        .foregroundColor(.primary)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color(UIColor.secondarySystemBackground)))
                        .clipShape(Circle())
                }
            }
        }
        .searchable(text: $viewModel.searchText)
        .background(
            NavigationLink(
                destination: TrackerDestinationView(),
                isActive: $navigateToOrderView
            ) {
                EmptyView()
            }
        )
        .background(colorScheme == .dark ? Color.black : Color.white)
    }

    @ViewBuilder
    private func TrackerDestinationView() -> some View {
        if let order = viewModel.selectedOrder {
            TrackerView(order: order)
        } else {
            EmptyView()
        }
    }

    private func formattedDate() -> String {
        guard let date = date else { return "" }
        let df = DateFormatter()
        df.dateFormat = "dd/MM/yyyy"
        if let d = df.date(from: date) {
            df.dateFormat = "E dd/MM"
            return df.string(from: d)
        }
        return date
    }

    private func groupOrdersByStatus() -> [(status: Int, orders: [Order])] {
        let groupedOrders = Dictionary(grouping: viewModel.filteredOrders) { $0.status }
        var sections = groupedOrders.map { (status: $0.key, orders: $0.value) }

        if viewModel.currentAdminType == .shop {
            sections.sort {
                if ($0.status == 2 || $0.status == 3), $1.status == 1 { return true }
                else if $0.status == 1, ($1.status == 2 || $1.status == 3) { return false }
                return $0.status < $1.status
            }
        } else {
            sections.sort { $0.status < $1.status }
        }

        return sections
    }

    private func sectionHeader(forStatus status: Int) -> some View {
        let statusText: String
        switch status {
        case 1: statusText = "NEW "
        case 2, 3: statusText = "ALLOCATED "
        case 4: statusText = "ON THE WAY "
        case 5: statusText = "DELIVERED "
        case 7: statusText = "CANCELLED "
        default: statusText = "Unknown status"
        }

        return Text(statusText)
            .appFont(size: 16, weight: .bold)
            .foregroundColor(colorScheme == .dark ? .white : .black)
            .padding(.vertical, 5)
    }

    private func checkIfLoggedIn() {
       
        viewModel.currentAdminType = .shop
            startTimer()
        
    }

    private func startTimer() {
        let selectedDate = convertToAPIDateFormat(date ?? getCurrentDateString())
        viewModel.fetchOrders(forDate: selectedDate) { _ in }

        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in
            let selectedDate = self.convertToAPIDateFormat(self.date ?? self.getCurrentDateString())
            self.viewModel.fetchOrders(forDate: selectedDate) { _ in }
        }
    }

    private func convertToAPIDateFormat(_ dateString: String) -> String {
        let df = DateFormatter()
        df.dateFormat = "dd/MM/yyyy"
        guard let d = df.date(from: dateString) else {
            return dateString
        }
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: d)
    }

    private func getCurrentDateString() -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return df.string(from: Date())
    }

    struct OrderRow: View {
        var order: Order
        @ObservedObject var viewModel: AdminModel
        @Environment(\.colorScheme) var colorScheme

        private func formattedDeliveryTime() -> String {
            guard let d = parseDate(from: order.deliveryTime) else {
                return "Unknown time"
            }
            let tz = TimeZone(identifier: "Europe/London")!
            let now = Date()
            var cal = Calendar.current
            cal.timeZone = tz
            let ukNow = cal.date(byAdding: .second, value: tz.secondsFromGMT(for: now) - TimeZone.current.secondsFromGMT(for: now), to: now)!
            let diff = d.timeIntervalSince(ukNow)/60
            if diff > 0 && diff < 120 {
                return "\(Int(diff)) min"
            } else {
                let f = DateFormatter()
                f.dateFormat = "HH:mm"
                f.timeZone = tz
                return f.string(from: d)
            }
        }

        private func parseDate(from s: String?) -> Date? {
            guard let s = s else { return nil }
            let f = DateFormatter()
            f.dateFormat = "dd-MM-yyyy HH:mm"
            f.timeZone = TimeZone(identifier: "Europe/London")
            return f.date(from: s)
        }

        private func shouldTimeBeRed() -> Bool {
            guard let d = parseDate(from: order.deliveryTime) else {
                return false
            }
            let tz = TimeZone(identifier: "Europe/London")!
            let now = Date()
            var cal = Calendar.current
            cal.timeZone = tz
            let ukNow = cal.date(byAdding: .second, value: tz.secondsFromGMT(for: now) - TimeZone.current.secondsFromGMT(for: now), to: now)!
            let diff = d.timeIntervalSince(ukNow)/60

            switch order.status {
            case 1: return diff > 0 && diff < 40
            case 2, 3: return diff > 0 && diff < 30
            case 4: return diff > 0 && diff < 15
            default: return false
            }
        }

        private func shouldTextBeBlue() -> Bool {
            order.status == 2 && order.isPrint != "1"
        }

        var statusText: String {
            switch order.status {
            case 1: return "Order placed "
            case 2, 3: return "Allocated "
            case 4: return "On the way "
            case 5: return "Delivered "
            case 7: return "Cancelled "
            default: return "Unknown status "
            }
        }

        var body: some View {
            Button(action: {
                viewModel.selectedOrder = order
            }) {
                HStack {
                    if viewModel.currentAdminType == .admin || viewModel.currentAdminType == .driverAdmin || viewModel.currentAdminType == .driver {
                        KFImage(URL(string: order.icon))
                            .resizable()
                            .scaledToFit()
                            .frame(width: 50, height: 50)
                            .clipShape(Circle())
                            .padding(.trailing, 5)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("#\(order.id) | \(formattedDeliveryTime())")
                                .appFont(size:17, weight:.semibold)
                                .foregroundColor(shouldTextBeBlue() ? .blue : (shouldTimeBeRed() ? .red : (colorScheme == .dark ? .white : .black)))
                            Spacer()
                            Text("£\(order.total, specifier: "%.2f")")
                                .appFont(size:15)
                                .foregroundColor(shouldTextBeBlue() ? .blue : (colorScheme == .dark ? .gray : .black))
                        }
                        if order.pickup == "1" && order.customerName.isEmpty {
                            Text("Collection by customer").font(.subheadline).padding(.top,10)
                        } else {
                            Text(order.customerName)
                                .appFont(size:15)
                                .foregroundColor(colorScheme == .dark ? .white : .black)
                            Text("\(order.postcode) \(order.address)")
                                .appFont(size:15)
                                .foregroundColor(.gray)
                            Text(statusText)
                                .appFont(size:15)
                                .foregroundColor(.gray)
                        }
                    }
                }
                .foregroundColor(colorScheme == .dark ? .white : .black)
                .padding(.vertical,10)
                .contentShape(Rectangle())
            }
        }
    }
}

class Coordinator: NSObject, UISearchBarDelegate, UITextFieldDelegate {
    @Binding var text: String
    init(text: Binding<String>) { _text = text }
    func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) { text = searchText }
    func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
        let tf = searchBar.searchTextField
        tf.keyboardType = .numberPad
        tf.delegate = self
        tf.reloadInputViews()
    }
    func textField(_ tf: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        CharacterSet.decimalDigits.isSuperset(of: CharacterSet(charactersIn: string))
    }
    @objc func dismissKeyboard(_ sender: UIBarButtonItem) {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to:nil, from:nil, for:nil)
    }
}
