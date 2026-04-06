import SwiftUI

struct CheckoutView: View {
    @StateObject private var viewModel: CheckoutViewModel
    @StateObject private var adminModel: AdminModel
    @StateObject private var shopModel: ShopModel
    
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.presentationMode) var presentationMode
    
    @ObservedObject var loginManager: LoginManager
    
    @State private var selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
    @State private var showingLoginPrompt = false
    @State private var showingLoginSheet = false
    @State private var showBeigelSheet = false
    @State private var showNameEmailSheet = false
    @State private var tempName = ""
    @State private var tempEmail = ""
    @State private var basketSheetHeight: CGFloat = 300 // an initial default

    
    init(shopModel: ShopModel, loginManager: LoginManager) {
        let adminModel = AdminModel()
        _adminModel = StateObject(wrappedValue: adminModel)
        _shopModel = StateObject(wrappedValue: shopModel)
        _viewModel = StateObject(wrappedValue: CheckoutViewModel(shopModel: shopModel, adminModel: adminModel))
        self.loginManager = loginManager
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(spacing: 10) {
                    // If pickup is allowed:
                    if getPickup() == "1" {
                        DeliveryOptionPicker(selectedOption: $viewModel.selectedOption)
                            .padding(.horizontal)
                            .padding(.top, 0)
                    }

                    DeliverySection(viewModel: viewModel)
                        .padding(.top, 0)
                    PaymentSection(viewModel: viewModel)
                        .padding(.top, -20)

                    SummarySection(viewModel: viewModel)
                        .padding(.bottom, 15)
                }
               // .background(Color.white)
                .padding(.top, 15)
                .padding(.bottom, 100)
                .onAppear {
                    viewModel.isLoading = false
                    viewModel.onAppear()
                    viewModel.prepareApplePayIfNeeded()

                    // ⬇️ Force tomorrow if Dawn Delivery is active
                    if viewModel.isDawnDelivery,
                       Calendar.current.isDateInToday(viewModel.selectedDate) {
                        viewModel.selectedDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
                    }

                    if !viewModel.isLoggedIn {
                        showingLoginPrompt = true
                    }
                }
            }

            // Navigation to tracker:
            if let order = adminModel.selectedOrder {
              
                NavigationLink(
                    destination:
                        TrackerView(order: order)
                        .background(
                            NavigationStackManager { navController in
                                DispatchQueue.main.async {
                                    UserDefaults.standard.set("", forKey: "voucherValue")
                                    UserDefaults.standard.set("", forKey: "oid")
                                    guard navController.viewControllers.count > 1 else { return }
                                    var viewControllers = navController.viewControllers
                                    viewControllers.remove(at: viewControllers.count - 2)
                                    navController.setViewControllers(viewControllers, animated: false)
                                }
                            }
                        ),
                    isActive: $viewModel.showOrderView
                ) {
                    EmptyView()
                }
                
            }

            CheckoutButton(viewModel: viewModel)

            // Loading overlay
            if viewModel.isLoading {
                ZStack {
                    Color.black.opacity(0.7).ignoresSafeArea()
                    
                    if !viewModel.showCheck {
                        // Spinning loader
                        VStack(spacing: 20) {
                            SpinningLoader()
                            Text("Sending order")
                                .foregroundColor(.white)
                                .appFont(size: 17, weight: .semibold)
                        }
                    } else {
                        // Checkmark animation
                        VStack(spacing: 20) {
                            Image(systemName: "checkmark.circle.fill")
                                .resizable()
                                .foregroundColor(.green)
                                .frame(width: 60, height: 60)
                            Text("Order Sent!")
                                .foregroundColor(.white)
                                .appFont(size: 17, weight: .semibold)
                        }
                        .transition(.scale)
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                                withAnimation(.easeInOut(duration: 0.5)) {
                                    viewModel.navigateToOrderView(order: viewModel.currentOrder)
                                }
                            }
                        }
                    }
                }
                .zIndex(1)
                .animation(.easeInOut, value: viewModel.showCheck)
            }
        }
        .background(getBgColor())
        .navigationBarHidden(viewModel.isLoading)
        .sheet(isPresented: $viewModel.showingAddressesSheet, onDismiss: {
            viewModel.checkDeliveryRangeForDefaultAddress()
            viewModel.saveAddresses()
        }) {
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
        .sheet(isPresented: $viewModel.showingCardsSheet) {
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
            .onDisappear {
                viewModel.saveCards()
            }
            .applyDynamicDetents(.customHeight(viewModel.dynamicCardSheetHeight))
        }
        .foregroundColor(shopId == "23" ? getColor(forKey: "buttonColor", defaultColor: .black) : .primary)
        .sheet(
            isPresented: Binding(
                get: { viewModel.showingBasketSheet && viewModel.shopModel.subtotal > 0 },
                set: { viewModel.showingBasketSheet = $0 }
            ),
            onDismiss: {
                viewModel.prepareApplePayIfNeeded()
                if viewModel.shopModel.subtotal == 0 {
                    presentationMode.wrappedValue.dismiss()
                }
            }
        ) {
            BasketSheetView(
                isImageLargeItemViewClicked: $viewModel.isImageLargeItemViewClicked,
                onCheckout: {},
                shopModel: viewModel.shopModel,
                isPresentedFromCheckoutView: true, measuredHeight: $basketSheetHeight
            )
            .applyDynamicDetents(.customHeight(viewModel.dynamicBasketHeight))
        }
        .background(getBgColor())
        .toolbarBackground(.white, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Checkout")
                    .appFont(size: 17, weight: .semibold)
                    .foregroundColor(
                        shopId == "23"
                        ? getColor(forKey: "buttonColor", defaultColor: .black)
                        : .primary
                    )
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack {
                    BasketButton(viewModel: viewModel)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingLoginSheet) {
            LoginSheet(shopModel: shopModel, loginManager: loginManager)
                .applyDynamicDetents(.customHeight(350))
        }
        .sheet(isPresented: $viewModel.showTimeSheet) {
            TimeSheetView(
                isScheduleLaterSelected: $viewModel.isScheduleLaterSelected,
                selectedDate: $viewModel.selectedDate,
                selectedTime: $viewModel.selectedTime,
                selectedHeight: $viewModel.sheetHeight,
                isDawnDelivery: $viewModel.isDawnDelivery,
                isDeliverySelected: Binding(
                       get: { viewModel.selectedOption == .delivery },
                       set: { viewModel.selectedOption = $0 ? .delivery : .pickup }
                   )
            )
            .presentationDetents([.height(400), .large])
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $viewModel.showingVoucher, onDismiss: {
            viewModel.prepareApplePayIfNeeded()
        }) {
            VoucherView { discountValue, isPercentage in
                viewModel.applyVoucherDiscount(value: discountValue, isPercentage: isPercentage)
            }
        }
        
        .fullScreenCover(isPresented: $viewModel.showingCard) {
            CardView(onSave: { newCard in
                viewModel.cards.append(newCard)
                viewModel.setDefaultCard(newCard)
                viewModel.showingCard = false
                viewModel.saveCards()
            })
        }
      
        .fullScreenCover(isPresented: $viewModel.showingDeliveryAddressFullScreen) {
            if minitel {
                AddressDetails(viewModel: AddressViewModel(onSave: { address in
                    viewModel.addresses.indices.forEach { viewModel.addresses[$0].isDefault = false }
                    var newAddress = address
                    newAddress.isDefault = true
                    viewModel.defaultAddress = newAddress
                    viewModel.addresses.append(newAddress)
                    viewModel.checkDeliveryRangeForDefaultAddress()
                    viewModel.saveAddresses()
                }))
                .onDisappear {
                    viewModel.showingDeliveryAddressFullScreen = false
                }
            } else {
                AddressView(viewModel: AddressViewModel(onSave: { address in
                    viewModel.addresses.indices.forEach { viewModel.addresses[$0].isDefault = false }
                    var newAddress = address
                    newAddress.isDefault = true
                    viewModel.defaultAddress = newAddress
                    viewModel.addresses.append(newAddress)
                    viewModel.checkDeliveryRangeForDefaultAddress()
                    viewModel.saveAddresses()
                    viewModel.showingDeliveryAddressFullScreen = false
                }))
            }
        }
    }
}

// MARK: - Helper Subviews

struct DeliveryOptionPicker: View {
    @Binding var selectedOption: DeliveryOption
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        let isDarkTheme = (colorScheme == .dark)
        let selectedBackgroundColor = isDarkTheme ? Color.black : Color.white
        let selectedContentColor = isDarkTheme
            ? Color.white
            : (shopId == "23" ? getColor(forKey: "buttonColor", defaultColor: .black) : Color.primary)
        let backgroundColor = Color.gray.opacity(0.2)
        let unselectedContentColor = isDarkTheme
            ? Color.white
            : (shopId == "23" ? getColor(forKey: "buttonColor", defaultColor: .black) : Color.primary)
        
        let options = DeliveryOption.allCases
        
        ZStack {
            backgroundColor.cornerRadius(30)
            HStack(spacing: 5) {
                ForEach(options, id: \.self) { option in
                    let isSelected = (option == selectedOption)
                    Button {
                        selectedOption = option
                    } label: {
                        Text(option.label)
                            .appFont(size: 13, weight: .semibold)
                            .foregroundColor(isSelected ? selectedContentColor : unselectedContentColor)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                    }
                    .frame(maxHeight: .infinity)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 30)
                                .fill(selectedBackgroundColor)
                        } else {
                            Color.clear
                        }
                    }
                }
            }
            .padding(4)
        }
        .frame(height: 45)
    }
}

struct SpinningLoader: View {
    @State private var isAnimating = false
    
    var body: some View {
        Circle()
            .trim(from: 0.3, to: 1)
            .stroke(style: StrokeStyle(lineWidth: 4, lineCap: .round))
            .foregroundColor(.white)
            .frame(width: 50, height: 50)
            .rotationEffect(Angle(degrees: isAnimating ? 360 : 0))
            .animation(
                .linear(duration: 1.0).repeatForever(autoreverses: false),
                value: isAnimating
            )
            .onAppear { isAnimating = true }
    }
}

struct DeliverySection: View {
    @ObservedObject var viewModel: CheckoutViewModel
    @State private var selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
#if APPCLIP
Text("DINE IN")
#else
                Text(viewModel.selectedOption == .delivery
                     ? ("WHERE & WHEN")
                     : "Collection")
                .appFont(size: 16, weight: .bold)
                .foregroundColor(
                    shopId == "23"
                    ? getColor(forKey: "buttonColor", defaultColor: .black)
                    : .primary
                )
                .frame(maxWidth: .infinity, alignment: .leading)
#endif
                if viewModel.selectedOption == .delivery,
                   (UserDefaults.standard.object(forKey: "room") == nil || getAutoRoom() != "1") {

                    Button(action: {
                        if viewModel.defaultAddress == nil || minitel {
                            viewModel.showingDeliveryAddressFullScreen = true
                        } else {
                            viewModel.showingAddressesSheet = true
                        }
                    }) {
                        HStack {
                            Image(systemName: viewModel.defaultAddress == nil ? "plus" : "location")
                                .padding(.trailing, 5)
                            Text(
                                viewModel.defaultAddress == nil
                                ? (minitel ? "Add room details" : "Add delivery Address ")
                                : (minitel ? "Room \(viewModel.defaultAddress!.building) "
                                           : "\(viewModel.defaultAddress!.street), \(viewModel.defaultAddress!.postcode) ")
                            )
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 14))
                        }
                    }
                    .foregroundColor(
                        viewModel.defaultAddress == nil
                        ? (getDarkMode()
                           ? .blue
                           : shopId == "23"
                             ? getColor(forKey: "buttonColor", defaultColor: .black)
                             : .primary)
                        : shopId == "23"
                          ? getColor(forKey: "buttonColor", defaultColor: .black)
                          : .primary
                    )
                    .appFont(size: 15, weight: .regular)
                    .padding(.vertical)
                }

                Button(action: {
                    #if !APPCLIP
                    // Only allow tapping in the full app
                    viewModel.showTimeSheet = true
                    #endif
                }) {
                    HStack {
                        Image(systemName: "clock")
                            .padding(.trailing, 5)
                        
                        // Left align text, including multiple lines
                        Text(viewModel.trackerText)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        
                        Spacer()
                        
                        // Hide chevron in App Clip
                        #if !APPCLIP
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14))
                        #endif
                    }
                    .padding(.vertical)
                }
                // Disable the button in App Clip
                #if APPCLIP
                .disabled(true)
                #endif
            }
        }
        .appFont(size: 15, weight: .regular)
        .padding()
        .cornerRadius(10)
        .padding(.top, 10)
        .padding(.horizontal, 5)
        .overlay(
            VStack {
                Rectangle()
                    .fill(Color(hex: "#d8d8d8"))
                    .frame(height: getDarkMode() ? 0 : 0)
                Spacer()
                Rectangle()
                    .fill(Color(hex: "#d8d8d8"))
                    .frame(height: getDarkMode() ? 0 : 0)
            }
        )
    }
}

struct PaymentSection: View {
    @ObservedObject var viewModel: CheckoutViewModel
    @State private var selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("PAYMENT")
                    .appFont(size: 16, weight: .bold)
                    .foregroundColor(
                        shopId == "23"
                        ? getColor(forKey: "buttonColor", defaultColor: .black)
                        : .primary
                    )

                Button(action: {
                    viewModel.showingCardsSheet = true
                }) {
                    HStack {
                        if let selectedPaymentMethod = viewModel.selectedPaymentMethod,
                           selectedPaymentMethod.id != "applePay" {
                            Image(systemName: "creditcard.fill")
                                .font(.system(size: 13))
                                .padding(.trailing, 4)
                            Text("\(selectedPaymentMethod.brand) ending in \(selectedPaymentMethod.last4)")
                        } else {
                            Image(systemName: "applelogo")
                                .padding(.trailing, 8)
                            Text("Apple Pay (Tap to change) ")
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14))
                    }
                    .padding(.vertical)
                    .cornerRadius(5)
                    .appFont(size: 15, weight: .regular)
                }
            #if !APPCLIP

                Button(action: {
                    viewModel.showingVoucher = true
                }) {
                    HStack {
                        Image(systemName: "plus")
                            .padding(.trailing, 5)
                        Text("Voucher code")
                            .appFont(size: 15, weight: .regular)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14))
                    }
                    .padding(.vertical)
                    .cornerRadius(5)
                }
                #endif
            }
            .padding()
            .cornerRadius(10)
            .padding(.top, 10)
            .padding(.horizontal, 5)
            .overlay(
                VStack {
                    Rectangle()
                        .fill(Color(hex: "#d8d8d8"))
                        .frame(height: getDarkMode() ? 0 : 0)
                    Spacer()
                    Rectangle()
                        .fill(Color(hex: "#d8d8d8"))
                        .frame(height: getDarkMode() ? 0 : 0)
                }
            )
        }
        .padding(.top, 10)
    }
}

struct SummarySection: View {
    @ObservedObject var viewModel: CheckoutViewModel
    @State private var selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 30) {
                Text("SUMMARY")
                    .appFont(size: 16, weight: .bold)
                    .foregroundColor(
                        shopId == "23"
                        ? getColor(forKey: "buttonColor", defaultColor: .black)
                        : .primary
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack {
                    Text("Items")
                    Spacer()
                    Text("£\(viewModel.shopModel.subtotal, specifier: "%.2f")")
                        .frame(width: 80, alignment: .trailing)
                }

                if viewModel.discount > 0 {
                    HStack {
                        Text(
                            UserDefaults.standard.string(forKey: "plus") == "1"
                            ? "Beigel Bake+ 10% off"
                            : "Voucher"
                        )
                        Spacer()
                        Text("-£\(viewModel.discount, specifier: "%.2f")")
                            .frame(width: 80, alignment: .trailing)
                    }
                }

                if viewModel.selectedOption == .delivery {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(
                                minitel
                                ? ("Service")
                                : (
                                    viewModel.distance == 0
                                    ? "Delivery"
                                    : "Delivery (\(String(format: "%.1f", viewModel.distance * 1.3)) mi)"
                                )
                            )
                            if minitel
                                ? (viewModel.shopModel.subtotal < 25)
                                : (viewModel.deliveryFee > 0 && viewModel.defaultAddress != nil) {
                                let freeThreshold = minitel ? 25.0 : Double(viewModel.freeAbove)
                                /*
                                let remainder = freeThreshold - viewModel.shopModel.subtotal
                                if viewModel.freeDelivery {
                                    if remainder > 0 {
                                        Text("Add £\(remainder, specifier: "%.0f") more for free delivery!")
                                            .appFont(size: 13, weight: .semibold)
                                            .foregroundColor(
                                                shopId == "23"
                                                ? getColor(forKey: "buttonColor", defaultColor: .black)
                                                : .gray
                                            )
                                    } else {
                                        Text("Free delivery unlocked!")
                                            .appFont(size: 13, weight: .semibold)
                                            .foregroundColor(
                                                shopId == "23"
                                                ? getColor(forKey: "buttonColor", defaultColor: .black)
                                                : .gray
                                            )
                                    }
                                }\*/
                            }
                        }
                        Spacer()
                        Text(
                            minitel
                            ? (
                                viewModel.shopModel.subtotal >= 25
                                ? "Free"
                                : "£3.00"
                            )
                            : (
                                viewModel.defaultAddress == nil
                                ? "Add address"
                                : (
                                    viewModel.deliveryFee == 0
                                    ? "Free"
                                    : "£\(viewModel.deliveryFee, specifier: "%.2f")"
                                )
                            )
                        )
                        .frame(width: 150, alignment: .trailing)
                    }
                }

                HStack {
                    Text("Total")
                    Spacer()
                    Text(
                        viewModel.selectedOption != .delivery
                        ? "£\(max(viewModel.shopModel.subtotal - viewModel.discount, 0), specifier: "%.2f")"
                        : (
                            minitel
                            ? (
                                viewModel.shopModel.subtotal >= 25
                                ? "£\(max(viewModel.shopModel.subtotal - viewModel.discount, 0), specifier: "%.2f")"
                                : "£\(max(viewModel.shopModel.subtotal + viewModel.deliveryFee - viewModel.discount, 0), specifier: "%.2f")"
                            )
                            : "£\(max(viewModel.shopModel.subtotal + viewModel.deliveryFee - viewModel.discount, 0), specifier: "%.2f")"
                        )
                    )
                    .bold()
                    .frame(width: 80, alignment: .trailing)
                }
            }
            .padding()
            .appFont(size: 15, weight: .regular)
            .cornerRadius(10)
            .padding(.top, 10)
            .padding(.horizontal, 5)
            .overlay(
                VStack {
                    Rectangle()
                        .fill(Color(hex: "#d8d8d8"))
                        .frame(height: getDarkMode() ? 0 : 0)
                    Spacer()
                    Rectangle()
                        .fill(Color(hex: "#d8d8d8"))
                        .frame(height: getDarkMode() ? 0 : 0)
                }
            )
        }
    }
}

struct CheckoutButton: View {
    @ObservedObject var viewModel: CheckoutViewModel
    @Environment(\.colorScheme) var colorScheme
    
    @State private var showNameEmailSheet = false
    @State private var userName: String  = UserDefaults.standard.string(forKey: "uName")  ?? ""
    @State private var userEmail: String = UserDefaults.standard.string(forKey: "uEmail") ?? ""
    @State private var userPhone: String = UserDefaults.standard.string(forKey: "uPhone") ?? ""

    @State private var tempName = ""
    @State private var tempPhone = ""
    @State private var tempEmail = ""
    @State private var tempComment = ""
    @State private var showAddCollectionDetails = true

    var body: some View {
        VStack {
            if viewModel.selectedOption == .pickup {
                if showAddCollectionDetails {
                    Button(action: {
                        tempName  = userName
                        tempEmail = userEmail
                        tempPhone = userPhone
                        showNameEmailSheet = true
                    }) {
                        Text("Add contact details")
                            .appFont(size: 16, weight: .bold)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(getColor(forKey: "buttonColor", defaultColor: .black))
                            .foregroundColor(
                                colorScheme == .dark
                                ? Color(hex: "#242523")
                                : getColor(forKey: "buttonTextColor", defaultColor: .white)
                            )
                            .frame(height: 60)
                            .cornerRadius(10)
                    }
                    .padding(.horizontal, 15)
                    .padding(.bottom, 10)
                } else {
                    pickupPaymentOptions
                }
            } else {
                // Delivery
                if viewModel.defaultAddress != nil {
                    deliveryPaymentOptions
                } else {
                    AddAddressButton(viewModel: viewModel)
                }
            }
        }
        .background(
            Color.clear.safeAreaInset(edge: .bottom) { Color.clear.frame(height: 0) }
        )
        .onAppear {
#if APPCLIP
   viewModel.selectedOption = .pickup
   #endif
            if viewModel.selectedOption == .pickup {
                showAddCollectionDetails = true
            }
            // Re-apply a stored voucher discount if present
            if let storedValue = UserDefaults.standard.value(forKey: "voucherValue") as? Double,
               storedValue > 0 {
                let storedIsPercentage = UserDefaults.standard.bool(forKey: "isPercentageVoucher")
                viewModel.applyVoucherDiscount(value: storedValue, isPercentage: storedIsPercentage)
            }
        }
        .sheet(isPresented: $showNameEmailSheet) {
            NameEmailSheet(
                tempName:    $tempName,
                tempEmail:   $tempEmail,
                tempComment: $tempComment,
                tempPhone:   $tempPhone
            ) {
                // Save user input
                userName  = tempName
                userEmail = tempEmail
                UserDefaults.standard.set(tempName,  forKey: "uName")
                UserDefaults.standard.set(tempPhone,  forKey: "uPhone")
                if !tempEmail.isEmpty{
                    UserDefaults.standard.set(tempEmail, forKey: "uEmail")
                }
                UserDefaults.standard.set(tempComment, forKey: "comment")
                
                // Hide the “Add collection details” button
                showAddCollectionDetails = false
            }
            .applyDynamicDetents(.customHeight(480))
        }
    }
    
    private var pickupPaymentOptions: some View {
        Group {
            if !viewModel.showApplePayButton {
                CardButton(viewModel: viewModel)
            } else {
                if let selectedPaymentMethod = viewModel.selectedPaymentMethod,
                   selectedPaymentMethod.id != "applePay" {
                    CardButton(viewModel: viewModel)
                } else if (viewModel.shopModel.subtotal + viewModel.deliveryFee - viewModel.discount) <= 0 {
                    CardButton(viewModel: viewModel)
                } else {
                    ApplePayButton(viewModel: viewModel)
                }
            }
        }
    }
    
    private var deliveryPaymentOptions: some View {
        Group {
            if !viewModel.showApplePayButton {
                CardButton(viewModel: viewModel)
            } else {
                if let selectedPaymentMethod = viewModel.selectedPaymentMethod,
                   selectedPaymentMethod.id != "applePay" {
                    CardButton(viewModel: viewModel)
                } else if (viewModel.shopModel.subtotal + viewModel.deliveryFee - viewModel.discount) <= 0 {
                    CardButton(viewModel: viewModel)
                } else {
                    ApplePayButton(viewModel: viewModel)
                }
            }
        }
    }
}

// MARK: - CardButton

struct CardButton: View {
    @ObservedObject var viewModel: CheckoutViewModel
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        VStack {
            Button(action: {
                let total = viewModel.shopModel.subtotal + viewModel.deliveryFee - viewModel.discount
                if total > 0 {
                    // Charge card if there's an amount due
                  // viewModel.sendCompleteOrderRequest()
                 viewModel.sendChargeCardRequestAndCompleteOrder(orderId: viewModel.orderId ?? "")
                } else {
                    // Otherwise free, so just finalize order
                    viewModel.sendCompleteOrderRequest()
                }
            }) {
                HStack {
                    if viewModel.isLoading {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(width: 16, height: 16)
                    } else {
                        Text("Confirm Order")
                            .appFont(size: 16, weight: .bold)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(getColor(forKey: "buttonColor", defaultColor: .black))
                .frame(height: 60)
                .foregroundColor(
                    colorScheme == .dark
                    ? Color(hex: "#242523")
                    : getColor(forKey: "buttonTextColor", defaultColor: .white)
                )
                .cornerRadius(10)
                .padding(.bottom, 10)
            }
            .disabled(viewModel.isLoading)
        }
        .padding(.horizontal, 15)
        .alert(isPresented: $viewModel.showAlert) {
            Alert(
                title: Text(""),
                message: Text(viewModel.alertMessage),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}

// MARK: - ApplePayButton

struct ApplePayButton: View {
    @ObservedObject var viewModel: CheckoutViewModel

    var body: some View {
        ApplePayButtonRepresentable {
            if let stripeVC = viewModel.stripe as? Stripe {
                stripeVC.viewModel = viewModel
                stripeVC.handleApplePayButtonTapped(
                    amount: (viewModel.shopModel.subtotal + viewModel.deliveryFee - viewModel.discount),
                    shopName: getShopName(),
                    orderId: viewModel.orderId ?? "",
                    customerName: UserDefaults.standard.string(forKey: "uName") ?? "Hello"
                )
            } else {
                print("Stripe object is not properly initialized.")
            }
        }
        .frame(height: 50)
        .padding(.bottom, 10)
        .cornerRadius(10)
        .padding(.horizontal, 15)
    }
}

import PassKit

struct ApplePayButtonRepresentable: UIViewRepresentable {
    var action: () -> Void
    @Environment(\.colorScheme) var colorScheme
    
    func makeUIView(context: Context) -> PKPaymentButton {
        let style: PKPaymentButtonStyle = (colorScheme == .dark ? .white : .black)
        let button = PKPaymentButton(paymentButtonType: .plain, paymentButtonStyle: style)
        button.layer.cornerRadius = 10
        button.clipsToBounds = true
        button.addTarget(context.coordinator, action: #selector(context.coordinator.handleTap), for: .touchUpInside)
        return button
    }
    
    func updateUIView(_ uiView: PKPaymentButton, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(action: action)
    }
    
    class Coordinator {
        var action: () -> Void
        init(action: @escaping () -> Void) { self.action = action }
        @objc func handleTap() { action() }
    }
}

// MARK: - AddAddressButton

struct AddAddressButton: View {
    @ObservedObject var viewModel: CheckoutViewModel
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        Button(action: {
            viewModel.showingDeliveryAddressFullScreen = true
        }) {
            Text(minitel ? "Add room details" : "Add delivery address")
                .appFont(size: 16, weight: .bold)
                .frame(maxWidth: .infinity, alignment: .center)
                .foregroundColor(
                    colorScheme == .dark
                    ? Color(hex: "#242523")
                    : getColor(forKey: "buttonTextColor", defaultColor: .white)
                )
                .padding()
                .frame(height: 60)
                .background(
                    getDarkMode()
                    ? Color.blue
                    : getColor(forKey: "buttonColor", defaultColor: .black)
                )
                .cornerRadius(10)
                .padding(.bottom, 10)
        }
        .padding(.horizontal, 15)
    }
}

// MARK: - BasketButton

struct BasketButton: View {
    @ObservedObject var viewModel: CheckoutViewModel
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        Button(action: {
            viewModel.showingBasketSheet = true
        }) {
            ZStack {
                // Replace with your basket icon logic
                Image(colorScheme == .dark ? "basketWhite" : "basket")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 26, height: 26)
                if viewModel.filteredBasketCount > 0 {
                    ZStack {
                        Circle()
                            .fill(
                                getDarkMode()
                                ? Color.blue
                                : getColor(forKey: "buttonColor", defaultColor: .black)
                            )
                            .frame(width: 20, height: 20)
                        Text("\(viewModel.filteredBasketCount)")
                            .appFont(size: 12, weight: .bold)
                            .foregroundColor(
                                colorScheme == .dark
                                ? Color(hex: "#242523")
                                : getColor(forKey: "buttonTextColor", defaultColor: .white)
                            )
                            .padding(.top, -1)
                    }
                    .offset(x: 13, y: -10)
                }
            }
            .frame(width: 26, height: 26)
        }
    }
}
