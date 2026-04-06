import SwiftUI

struct AccountView: View {
    @State private var showLoyaltyStampSheet = false
    @State private var showCardSheet = false
    @State private var showAddressSheet = false
    @State private var showLogoutAlert = false
    // 1) State for displaying "Delete Account" alert
    @State private var showDeleteAlert = false
    
    @State private var userEmail: String? = nil
    
    @ObservedObject var appState: AppState
    @StateObject private var viewModel: CheckoutViewModel
    
    @Environment(\.dismiss) private var dismiss
    
    private let minitel: Bool
    private let oldStandardAppearance: UINavigationBarAppearance
    private let oldScrollEdgeAppearance: UINavigationBarAppearance
    
    // Example: your logic to check if the user is Gold
    // Adjust this to match your actual logic or data source.
    private var isGoldUser: Bool {
        // Could be something like:
        // return UserDefaults.standard.bool(forKey: "isGoldMember")
        return false // For demo, always true
    }
    
    init(minitel: Bool = false, appState: AppState) {
        self.minitel = minitel
        self.appState = appState
        
        oldStandardAppearance = UINavigationBar.appearance().standardAppearance
        oldScrollEdgeAppearance = UINavigationBar.appearance().scrollEdgeAppearance ?? UINavigationBarAppearance()
        
        let shopModel = ShopModel()
        let adminModel = AdminModel()
        _viewModel = StateObject(wrappedValue: CheckoutViewModel(shopModel: shopModel,
                                                                 adminModel: adminModel))
      //  viewModel.fetchCheckoutData(for: userId)
        
        // Once stored properties (including appState) are set, apply appearance
        setGroupedNavAppearance()
    }
    
    var body: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
            
            List {
                // ─────────────────────────────────────────────────────────────
                // NEW: Beigel Bake Gold Section
                // ─────────────────────────────────────────────────────────────
                if isGoldUser {
                    Section {
                        // Title row
                        HStack(spacing: 8) {
                            Image(systemName: "crown.fill")
                                .foregroundColor(.yellow) // or your custom color
                            Text("Beigel Bake Gold")
                                .appFont(size: 18, weight: .semibold)
                        }
                        
                        Text("Enjoy 10% off every order and free delivery on orders over £20 🛵")
                            .appFont(size: 14, weight: .regular)
                            .padding(.top, 2)
                    }
                    .listRowSeparator(.hidden)
                }
                // ─────────────────────────────────────────────────────────────
                
                if let adminStatus = UserDefaults.standard.string(forKey: "admin"),
                   !adminStatus.isEmpty {
                    Section {
                        Button {
                            appState.rootView = .admin
                            dismiss()
                        } label: {
                            Label("Admin", systemImage: "storefront")
                                .padding(.vertical, 8)
                        }
                    }
                    .listRowSeparator(.hidden)
                }
                
                Section {
                    NavigationLink {
                        MyOrders()
                    } label: {
                        Label("My Orders", systemImage: "bag")
                            .padding(.vertical, 8)
                    }
                    
                    Button {
                        showLoyaltyStampSheet = true
                    } label: {
                        Label("Loyalty Stamps", systemImage: "seal")
                            .padding(.vertical, 8)
                    }
                }
                .listRowSeparator(.hidden)
                
                Section {
                    Button {
                        showCardSheet = true
                    } label: {
                        Label("Payment Methods", systemImage: "creditcard")
                            .padding(.vertical, 8)
                    }
                    .padding(.top, 5)
                    
                    Button {
                        showAddressSheet = true
                    } label: {
                        Label("Addresses", systemImage: "house")
                            .padding(.vertical, 8)
                    }
                }
                .listRowSeparator(.hidden)
                
                Section {
                    Button {
                        openWhatsAppChat()
                    } label: {
                        Label("Chat with Support", systemImage: "questionmark.circle")
                            .padding(.vertical, 8)
                    }
                    
                    // Existing Logout button
                    Button {
                        showLogoutAlert = true
                    } label: {
                        Label("Log out", systemImage: "power")
                            .padding(.vertical, 8)
                    }
                    
                    // 2) NEW: "Delete/Close Account" button
                    Button {
                        showDeleteAlert = true
                    } label: {
                        Label("Delete Account", systemImage: "trash")
                            .padding(.vertical, 8)
                    }
                }
                .listRowSeparator(.hidden)
            }
            .appFont(size: 15, weight: .regular)
            .foregroundColor(shopId == "23" ? getColor(forKey: "textColor", defaultColor: .black) : .primary)
            .listStyle(.insetGrouped)
            .listRowInsets(EdgeInsets())
            //.listSectionSpacing(15)
            .scrollContentBackground(.hidden)
            .safeAreaInset(edge: .top) {
                Color.clear.frame(height: 10)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(userEmail?.isEmpty == false && userEmail!.count < 24 ? userEmail! : "Account")
                    .appFont(size: 18, weight: .semibold)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.clear, for: .navigationBar)
        
        // Loyalty stamps sheet
        .sheet(isPresented: $showLoyaltyStampSheet) {
            LoyaltyStampsView()
                .applyDynamicDetents(.customHeight(390))
        }
        
        // Payment methods sheet
        .sheet(isPresented: $showCardSheet) {
            CardSheet(
                cards: $viewModel.cards,
                onAddNewCard: {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        viewModel.showingCard = true
                    }
                },
                onCardSelected: viewModel.setDefaultCard,
                viewModel: viewModel
            )
            .onDisappear { viewModel.saveCards() }
            .applyDynamicDetents(.customHeight(viewModel.dynamicCardSheetHeight))
        }
        
        // Addresses sheet
        .sheet(isPresented: $showAddressSheet) {
            AddressSheet(
                addresses: $viewModel.addresses,
                onAddNewAddress: {},
                onAddressSelected: viewModel.setDefaultAddress,
                presentDeliveryAddressSheet: {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        viewModel.showingDeliveryAddressFullScreen = true
                    }
                }
            )
            .applyDynamicDetents(.customHeight(viewModel.dynamicSheetHeight))
        }
        
        // Add address full screen
        .fullScreenCover(isPresented: $viewModel.showingDeliveryAddressFullScreen) {
            if minitel {
                AddressDetails(viewModel: AddressViewModel(onSave: { address in
                    viewModel.addresses.indices.forEach { index in
                        viewModel.addresses[index].isDefault = false
                    }
                    var newAddress = address
                    newAddress.isDefault = true
                    viewModel.defaultAddress = newAddress
                    viewModel.addresses.append(newAddress)
                    viewModel.checkDeliveryRangeForDefaultAddress()
                    viewModel.saveAddresses()
                }))
                .onAppear { revertToOldNavAppearance()
                  
                }
                .onDisappear {
                    setGroupedNavAppearance()
                    viewModel.showingDeliveryAddressFullScreen = false
                }
            } else {
                AddressView(viewModel: AddressViewModel(onSave: { address in
                    viewModel.addresses.indices.forEach { index in
                        viewModel.addresses[index].isDefault = false
                    }
                    var newAddress = address
                    newAddress.isDefault = true
                    viewModel.defaultAddress = newAddress
                    viewModel.addresses.append(newAddress)
                    viewModel.checkDeliveryRangeForDefaultAddress()
                    viewModel.saveAddresses()
                    viewModel.showingDeliveryAddressFullScreen = false
                }))
                .onAppear { revertToOldNavAppearance() }
                .onDisappear { setGroupedNavAppearance() }
            }
        }
        

        .fullScreenCover(isPresented: $viewModel.showingCard) {
            CardView(onSave: { newCard in
                viewModel.cards.append(newCard)
                viewModel.setDefaultCard(newCard)
                viewModel.showingCard = false
                viewModel.saveCards()
            })
            .onAppear { revertToOldNavAppearance() }
            .onDisappear { setGroupedNavAppearance() }
        }
     
        
        // Logout confirmation
        .alert("Are you sure you want to log out?", isPresented: $showLogoutAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Log Out", role: .destructive) {
                logout()
                dismiss()
            }
        }
        
        // 3) Delete Account confirmation
        .alert("Delete Account", isPresented: $showDeleteAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                closeAccount()
                dismiss()
            }
        } message: {
            Text("Are you sure you want to delete your account? This action cannot be undone.")
        }
        
        .onAppear {
            viewModel.fetchCheckoutData(for: userId)
            userEmail = UserDefaults.standard.string(forKey: "uEmail")
            setGroupedNavAppearance()
        }
        .onDisappear {
            revertToOldNavAppearance()
        }
    }
    
    // MARK: - Navigation Bar Appearance
    
    private func setGroupedNavAppearance() {
        let navBarAppearance = UINavigationBarAppearance()
        navBarAppearance.configureWithOpaqueBackground()
        navBarAppearance.backgroundColor = UIColor.systemGroupedBackground
        navBarAppearance.shadowColor = .clear
        navBarAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.label]
        navBarAppearance.titleTextAttributes = [.foregroundColor: UIColor.label]
        UINavigationBar.appearance().standardAppearance = navBarAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navBarAppearance
    }
    
    private func revertToOldNavAppearance() {
        UINavigationBar.appearance().standardAppearance = oldStandardAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = oldScrollEdgeAppearance
    }
    
    // MARK: - Actions
    
    private func openWhatsAppChat() {
        let phoneNumber = "447522552608"
        let message = ""
        let urlString = "whatsapp://send?phone=\(phoneNumber)&text=\(message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"
        guard let url = URL(string: urlString), UIApplication.shared.canOpenURL(url) else { return }
        UIApplication.shared.open(url)
    }
    
    /// Logs the user out by clearing credentials and resetting user defaults
    private func logout() {
        userId = ""
        orderId = ""
        let keysToRemove = ["uEmail","cid","oid","adminId","admin","placeId","userId", "plus"]
        keysToRemove.forEach { UserDefaults.standard.removeObject(forKey: $0) }
        UserDefaults.standard.synchronize()
    }
    
    /// Deletes the user’s account data and logs them out
    private func closeAccount() {
        // 1) Optionally call your server's account-deletion API
        // 2) After successful deletion, clear local data:
        logout()
    }
}
