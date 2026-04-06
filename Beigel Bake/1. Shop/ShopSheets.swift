import SwiftUI
import Kingfisher
import AuthenticationServices

struct BasketSheetView: View {
    @Binding var isImageLargeItemViewClicked: Bool
    var onCheckout: () -> Void
    
    @Environment(\.presentationMode) var presentationMode
    @Environment(\.colorScheme) var colorScheme
    
    let userId = UserDefaults.standard.string(forKey: "cid") ?? ""
    @ObservedObject var shopModel: ShopModel
    var isPresentedFromCheckoutView: Bool
    
    @Binding var measuredHeight: CGFloat

    @State private var selectedLanguage: String = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
    @State private var debounceWorkItem: DispatchWorkItem?
    @State private var previousId: String?

    // MARK: - Body
    var body: some View {
        VStack(spacing: 0) {
            // --- Sheet Grab Handle ---
            RoundedRectangle(cornerRadius: 5)
                .frame(width: 45, height: 4.5)
                .foregroundColor(.gray)
                .padding()

            // --- Title ---
            Text("Your basket")
                .appFont(size: 20, weight: .bold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 15)
                .padding(.top, -10)
                .padding(.bottom, 10)
                .foregroundColor(
                    shopId == "23"
                        ? getColor(forKey: "buttonColor", defaultColor: .black)
                        : .primary
                )

            // --- Scrollable Basket Items ---
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(shopModel.basket.filter { $0.amount > 0 }, id: \.basketId) { item in
                        HStack(alignment: .center) {
                            KFImage(URL(string: item.imageURL))
                                .resizable()
                                .scaledToFill()
                                .frame(width: 50, height: 50)
                                .cornerRadius(8)
                                .padding(.horizontal, 10)
                                .padding(.leading, 12)

                            VStack(alignment: .leading, spacing: 5) {
                                let originalName = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                                let translatedName = decodeHTMLEntities(originalName)

                                Text(translatedName)
                                    .appFont(size: 15, weight: .regular)
                                    .foregroundColor({
                                        let c1 = getColor(forKey: "basketNameTextColor", defaultColor: .clear)
                                        if c1 != .clear { return c1 }
                                        let c3 = getColor(forKey: "textColor", defaultColor: .clear)
                                        if c3 != .clear { return c3 }
                                        return .black
                                    }())
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(7)
                                   

                                if item.price == 0 {
                                    Text("Reward")
                                        .appFont(size: 15, weight: .medium)
                                        .foregroundColor({
                                            let c1 = getColor(forKey: "basketPriceTextColor", defaultColor: .clear)
                                            if c1 != .clear { return c1 }
                                            let c2 = getColor(forKey: "highlightTextColor", defaultColor: .clear)
                                            if c2 != .clear { return c2 }
                                            let c3 = getColor(forKey: "textColor", defaultColor: .clear)
                                            if c3 != .clear { return c3 }
                                            return .black
                                        }())
                                } else {
                                    let selectedOption = UserDefaults.standard.string(forKey: "selectedOption") ?? "Pickup"
                                    let effectivePrice = (selectedOption == "Delivery")
                                        ? (item.price + (item.deliveryDiscount ?? 0.0))
                                        : item.price

                                    Text("\((effectivePrice * Double(item.amount) * getPricePercentage()), format: .currency(code: "GBP").precision(.fractionLength(2))) ")
                                        .appFont(size: 15, weight: .regular)
                                        .foregroundColor({
                                            let c1 = getColor(forKey: "basketPriceTextColor", defaultColor: .clear)
                                            if c1 != .clear { return c1 }
                                            let c2 = getColor(forKey: "highlightTextColor", defaultColor: .clear)
                                            if c2 != .clear { return c2 }
                                            let c3 = getColor(forKey: "textColor", defaultColor: .clear)
                                            if c3 != .clear { return c3 }
                                            return .black
                                        }())
                                }
                            }
                            .padding(.trailing, 15)

                            Spacer()

                            if item.price > 0 {
                                Button(action: {
                                    updateItemAmount(for: item, delta: -1)
                                }) {
                                    Circle()
                                        .fill(Color.gray.opacity(0.2))
                                        .frame(width: 38, height: 38)
                                        .overlay(
                                            Text("-")
                                                .font(.system(size: 18, weight: .regular))
                                                .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .blue))
                                        )
                                }

                                Text("\(item.amount)")
                                    .appFont(size: 16, weight: .medium)
                                    .foregroundColor({
                                        let c1 = getColor(forKey: "productPriceTextColor", defaultColor: .clear)
                                        if c1 != .clear { return c1 }
                                        let c2 = getColor(forKey: "highlightTextColor", defaultColor: .clear)
                                        if c2 != .clear { return c2 }
                                        let c3 = getColor(forKey: "textColor", defaultColor: .clear)
                                        if c3 != .clear { return c3 }
                                        return .black
                                    }())
                                    .frame(width: 20)

                                Button(action: {
                                    if item.price != 0 || item.amount == 0 {
                                        updateItemAmount(for: item, delta: 1)
                                    }
                                }) {
                                    Circle()
                                        .fill(Color.gray.opacity(0.2))
                                        .frame(width: 38, height: 38)
                                        .overlay(
                                            Text("+")
                                                .font(.system(size: 18, weight: .regular))
                                                .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .blue))
                                        )
                                }
                                .padding(.trailing, 15)
                                .frame(height: 70)
                                .disabled(item.price == 0 && item.amount >= 1)
                            }
                        }
                        .padding(.bottom, 10)
                    }
                }
                // This lets the VStack take only as much vertical space as it needs
                .fixedSize(horizontal: false, vertical: true)
                // Measure *this* VStack's height, not the entire sheet
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: HeightPreferenceKey.self,
                                               value: proxy.size.height)
                    }
                )
            }
            // Listen for the child's measured height
            .onPreferenceChange(HeightPreferenceKey.self) { newHeight in
                measuredHeight = newHeight + (isPresentedFromCheckoutView ? 0 : 150)
            }

            // Checkout Button (optional, outside the scroll)
            if !isPresentedFromCheckoutView && shopModel.subtotal > 0 {
                checkoutButton
                    .padding(.horizontal, 15)
            }
        }
        .onDisappear {
            if shopModel.basket.isEmpty {
                presentationMode.wrappedValue.dismiss()
            }
        }
        // (Optional) If you want the sheet to avoid going under safe areas, remove .edgesIgnoringSafeArea(.all)
        // .edgesIgnoringSafeArea(.all)
    }

    // MARK: - Computed total (unchanged)
    var total: String {
        let selectedOption = UserDefaults.standard.string(forKey: "selectedOption") ?? "Pickup"
        let totalAmount = shopModel.basket.reduce(0.0) { sum, item in
            let effectivePrice = (selectedOption == "Delivery")
                ? (item.price + (item.deliveryDiscount ?? 0.0))
                : item.price
            return sum + (effectivePrice * Double(item.amount) * getPricePercentage())
        }
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "GBP"
        return formatter.string(from: NSNumber(value: totalAmount)) ?? "£0.00"
    }

    var filteredBasketCount: Int {
        shopModel.basket.filter { $0.amount > 0 }.count
    }

    // MARK: - Checkout Button
    private var checkoutButton: some View {
        Button(action: {
            presentationMode.wrappedValue.dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                onCheckout()
            }
        }) {
            HStack {
                Text("Go to checkout")
                    .foregroundColor(
                        colorScheme == .dark
                            ? Color(hex: "#242523")
                            : getColor(forKey: "buttonTextColor", defaultColor: .white)
                    )
                    .appFont(size: 16, weight: .bold)
                Spacer()
                Text("\(total) ")
                    .appFont(size: 16, weight: .regular)
                    .foregroundColor(
                        colorScheme == .dark
                            ? Color(hex: "#242523")
                            : getColor(forKey: "buttonTextColor", defaultColor: .white)
                    )
            }
            .padding(.horizontal)
            .frame(height: 60)
            .background(getDarkMode() ? Color.blue : getColor(forKey: "buttonColor", defaultColor: .black))
            .cornerRadius(10)
            .padding(.bottom, 0)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Update the basket
    private func updateItemAmount(for item: Product, delta: Int) {
        guard let index = shopModel.basket.firstIndex(where: { $0.basketId == item.basketId }) else { return }
        let newAmount = shopModel.basket[index].amount + delta
        
        if newAmount > 0 {
            shopModel.basket[index].amount = newAmount
        } else {
            shopModel.basket.remove(at: index)
        }
        
        if let productIndex = shopModel.products.firstIndex(where: { $0.id == item.id }) {
            shopModel.products[productIndex].amount = max(newAmount, 0)
        }
        
        let editParameter: Int
        if item.options.count > 0, let basketId = item.basketId, let basketIdInt = Int(basketId) {
            // Use the existing basketId as the edit param
            editParameter = basketIdInt
        } else {
            // If the item has options but no valid integer basketId, or no options
            editParameter = (item.options.count > 0) ? -1 : 1
        }

        if let basketIdString = item.basketId,
           let _ = Int(basketIdString) {
            debounceAddToBasket(item: item, newAmount: newAmount, edit: editParameter)
        }
        
        shopModel.objectWillChange.send()
        
        if shopModel.basket.isEmpty {
            presentationMode.wrappedValue.dismiss()
        }
    }

    // MARK: - Debounce logic
    private func debounceAddToBasket(item: Product, newAmount: Int, edit: Int) {
        if item.basketId != previousId {
            previousId = item.basketId
            updateBasket(item: item, newAmount: newAmount, edit: edit)
            return
        }
        
        debounceWorkItem?.cancel()
        let workItem = DispatchWorkItem {
            self.updateBasket(item: item, newAmount: newAmount, edit: edit)
        }
        debounceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: workItem)
    }

    private func updateBasket(item: Product, newAmount: Int, edit: Int) {
        shopModel.addToBasketNoFetching(
            userId: userId,
            product: item,
            amount: newAmount,
            edit: edit
        ) { success in
            if !success && newAmount > 0 {
                if let idx = shopModel.basket.firstIndex(where: { $0.basketId == item.basketId }) {
                    shopModel.basket[idx].amount = newAmount - 1
                    if let prodIdx = shopModel.products.firstIndex(where: { $0.basketId == item.basketId }) {
                        shopModel.products[prodIdx].amount = newAmount - 1
                    }
                }
            }
        }
    }
}


struct LoginSheet: View {
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var shopModel: ShopModel
    @Environment(\.presentationMode) var presentationMode
    @EnvironmentObject var appState: AppState
    let loginManager: LoginManager

    var body: some View {
        VStack(alignment: .center, spacing: 20) {
            Text("Log in or create an account")
                .appFont(size: 20, weight: .bold)
                .multilineTextAlignment(.center)
                .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .blue))
                .padding(.vertical, 20)

            SignInWithAppleButton { request in
                request.requestedScopes = [.fullName, .email]
            } onCompletion: { result in
                handleAppleSignInResult(result)
            }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: 50)
            .cornerRadius(10)

            HStack {
                Rectangle()
                    .fill(Color.gray.opacity(0.5))
                    .frame(height: 1)
                Text("OR")
                    .appFont(size: 11, weight: .bold)
                    .foregroundColor(.gray)
                    .padding(.horizontal, 8)
                Rectangle()
                    .fill(Color.gray.opacity(0.5))
                    .frame(height: 1)
            }
            .padding(.vertical, 5)

            Button(action: {
                loginManager.handleSignInButton { success in
                    if success {
                        print("Sign-in succeeded.")
                    } else {
                        print("Sign-in failed.")
                    }
                }
                presentationMode.wrappedValue.dismiss()
                shopModel.showLoginSheet = false
            }) {
                HStack(spacing: 12) {
                    KFImage(
                        URL(
                            string: colorScheme == .dark
                                ? "https://minitel.co.uk/images/gBlack.png"
                                : "https://minitel.co.uk/images/gWhite.png"
                        )
                    )
                    .resizable()
                    .scaledToFit()
                    .frame(width: 17, height: 17)
                    .padding(.trailing, -2)
                    
                    Text("Continue with Google ")
                        .appFont(size: 16, weight: .bold)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(getColor(forKey: "buttonColor", defaultColor: .black))
                .foregroundColor(
                    colorScheme == .dark
                    ? Color(hex: "#242523")
                    : getColor(forKey: "buttonTextColor", defaultColor: .white)
                )
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.gray.opacity(0.5), lineWidth: 1)
                )
            }

            Button(action: {
                shopModel.showLoginSheet = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    appState.showLogin = true
                }
            }) {
                HStack(spacing: 12) {
                    Image(systemName: "envelope.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 16)
                    Text("Continue with Email ")
                        .appFont(size: 16, weight: .bold)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(getColor(forKey: "buttonColor", defaultColor: .black))
                .foregroundColor(
                    colorScheme == .dark
                    ? Color(hex: "#242523")
                    : getColor(forKey: "buttonTextColor", defaultColor: .white)
                )
                .cornerRadius(10)
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 20)
    }

    private func handleAppleSignInResult(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authResults):
            if let credential = authResults.credential as? ASAuthorizationAppleIDCredential {
                let userIdentifier = credential.user
                let email = credential.email
                let fullName = credential.fullName?.formatted() ?? "User"
                sendAppleLoginRequest(email: userIdentifier) { response in
                    if let response = response {
                        let components = response.split(separator: "|", omittingEmptySubsequences: false).map { String($0) }
                        if components.count > 2 {
                            sendLogMessage(message: "logged in with Apple")
                            userId = components[1]
                            let userEmail = components[2]
                            var admin = components[3]
                            if admin.count < 3 && !admin.isEmpty {
                                UserDefaults.standard.set("shop", forKey: "admin")
                            } else {
                                UserDefaults.standard.set(admin, forKey: "admin")
                            }
                            if !admin.isEmpty {
                                UserDefaults.standard.set(admin, forKey: "adminType")
                                UserDefaults.standard.set(components[4], forKey: "adminId")
                                DispatchQueue.main.async {
                                    // appState?.rootView = .admin
                                }
                            }
                            UserDefaults.standard.set(userId, forKey: "cid")
                            if !userEmail.isEmpty {
                                UserDefaults.standard.set(userEmail, forKey: "uEmail")
                            } else {
                                UserDefaults.standard.set(userIdentifier, forKey: "uEmail")
                            }
                            presentationMode.wrappedValue.dismiss()
                            shopModel.showLoginSheet = false
                        }
                    }
                }
            }
        case .failure(let error):
            print("Apple sign-in failed: \(error.localizedDescription)")
        }
    }

    private func sendAppleLoginRequest(email: String?, completion: @escaping (String?) -> Void) {
        guard let email = email else {
            completion(nil)
            return
        }
        let urlString = "https://minitel.co.uk/https/request?command=appleLogin&email=\(email)&orderId=\(orderId)"
        guard let url = URL(string: urlString) else {
            completion(nil)
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        URLSession.shared.dataTask(with: request) { data, _, _ in
            guard let data = data, let responseString = String(data: data, encoding: .utf8) else {
                completion(nil)
                return
            }
            completion(responseString)
        }
        .resume()
    }
}

struct ProductSheetView: View {
    @Environment(\.presentationMode) var presentationMode
    @ObservedObject var product: Product
    
    @State private var singleSelections: [String: UUID] = [:]
    @State private var multiSelections: [String: Set<UUID>] = [:]
    @State private var showToast = false
    @State private var toastText = ""
    
    @State private var amount = 1
    @State private var total = 0.00
    @State private var showingImagePicker = false
    @State private var isEditing = false
    @State private var selectedCategory: Category?
    @State private var newCategoryName = ""
    
    let imageFormat: Int
    var shopModel = ShopModel()
    let userId = UserDefaults.standard.string(forKey: "cid") ?? ""
    let isStretched = false
    
    @State private var editableName: String
    @State private var editablePrice: String
    @State private var editableDesc: String
    
    @Environment(\.colorScheme) var colorScheme
    
    @State private var canDecrementToZero = false
    @State private var initialAmount: Int = 0
    @State private var isRemoving = false
    
    let weekly = false  // <--- Hard-coded for now
      @State private var dayQuantities: [String: Int] = [
          "Sunday": 0, "Monday": 0, "Tuesday": 0,
          "Wednesday": 0, "Thursday": 0, "Friday": 0
      ]

    
    init(product: Product, imageFormat: Int, shopModel: ShopModel) {
        self.product = product
        self.imageFormat = imageFormat
        self.shopModel = shopModel
        
        let selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
        let translatedName = decodeHTMLEntities(product.name)
        let displayName = !product.diet.isEmpty
            ? "\(translatedName) (\(product.diet)) "
            : "\(translatedName) "
        
        let priceMultiplier = shopId == "1" ? 1.24 : 1.0
        let translatedPrice = String(format: "%.2f", product.price * priceMultiplier)
        
        _editableName = State(initialValue: displayName)
        _editablePrice = State(initialValue: translatedPrice)
        
        let decoded = decodeHTMLEntities(product.description)
        let replacedNewlines = decoded.replacingOccurrences(of: "\\n", with: "\n")
        _editableDesc = State(initialValue: replacedNewlines)
    }
    
    var body: some View {
        ZStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    productImageSection
                    productDetailsSection
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            bottomControls
            closeButton
        }
        .onAppear(perform: onAppearActions)
        .onChange(of: amount) { newValue in
            isRemoving = (newValue == initialAmount && newValue > 0)
        }
    }
    
    // MARK: - Subviews
    
    private var productImageSection: some View {
        Group {
            if product.imageURL.isEmpty {
                Color.clear
                    .frame(maxWidth: .infinity, maxHeight: 320)
                    .background(getDarkMode() ? Color.black : Color.white)
                    .clipped()
            } else {
                KFImage(URL(string: product.imageURL))
                    .resizable()
                    .scaledToFit()
                    .frame(width: UIScreen.main.bounds.width)
                    .background(getDarkMode() ? Color.black : Color.white)
                    .clipped()
                    .onTapGesture {
                        if isEditing { showingImagePicker = true }
                    }
            }
        }
    }
    
    private func showWeeklyToast() {
        toastText = "Weekly updated: \(shortSummary(dayQuantities))"
        showToast = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            showToast = false
        }
    }

    private func shortSummary(_ days: [String: Int]) -> String {
        days.filter { $0.value > 0 }
            .map { "\($0.key.prefix(3)): \($0.value)" }
            .joined(separator: ", ")
    }
    
    private var productDetailsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(editableName)
                .appFont(size: 30, weight: .bold)
                .padding(.top, 5)
                .foregroundColor(
                    shopId == "23"
                    ? getColor(forKey: "buttonColor", defaultColor: .black)
                    : .primary
                )
            
            Text("£\(editablePrice)")
                .appFont(size: 16, weight: .medium)
                .foregroundColor({
                    let c1 = getColor(forKey: "productSheetPriceTextColor", defaultColor: .clear)
                    if c1 != .clear { return c1 }
                    let c3 = getColor(forKey: "highlightTextColor", defaultColor: .clear)
                    if c3 != .clear { return c3 }
                    return .black
                }())
                .padding(.top, 10)
            
            productBadges
            
            if !editableDesc.isEmpty {
                Text(editableDesc)
                    .appFont(size: 15, weight: .regular)
                    .foregroundColor(
                        getColor(forKey: "secondaryTextColor", defaultColor: .gray)
                    )
                    .multilineTextAlignment(.leading)
            }
            if weekly {
                            weeklyDaysSection
                        }
            productOptions
        }
        .padding(.top, 10)
        .padding(.horizontal, 16)
        .padding(.bottom, 100)
    }
    
    @State private var showWeeklyInfo = false

    private var weeklyDaysSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Title + Info button
            HStack {
                Text("My weekly plan")
                    .appFont(size: 16, weight: .semibold)

                Button {
                    showWeeklyInfo = true
                } label: {
                    Text("Info")
                        .appFont(size: 14, weight: .medium)
                        .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .black))
                }

                Spacer()
            }
            .padding(.bottom, 5)

            let shortDays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri"]
            let fullDays = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]

            ForEach(Array(zip(fullDays, shortDays)), id: \.0) { fullDay, shortDay in
                let qty = dayQuantities[fullDay] ?? 0
                let isSelected = qty > 0
                let buttonColor = getColor(forKey: "buttonColor", defaultColor: .black)

                HStack {
                    SelectableCircle(
                        isSelected: isSelected,
                        isRadioStyle: true
                    )
                    .foregroundColor(buttonColor)

                    Text(shortDay)
                        .appFont(size: 16, weight: .regular)
                        .padding(.leading, 5)
                        .foregroundColor(buttonColor)

                    Spacer()

                    HStack(spacing: 10) {
                        Button {
                            let newQty = max(qty - 1, 0)
                              dayQuantities[fullDay] = newQty
                              shopModel.addToWeeklyBasket(product: product, schedule: dayQuantities)
                            updateWeeklyServer()
                              showWeeklyToast()
                        } label: {
                            Circle()
                                .fill(Color.gray.opacity(0.15))
                                .frame(width: 36, height: 36)
                                .overlay(
                                    Image(systemName: "minus")
                                        .foregroundColor(buttonColor)
                                )
                        }
                        .opacity(isSelected ? 1 : 0)
                        .disabled(!isSelected)

                        Text("\(qty)")
                            .frame(minWidth: 20)
                            .appFont(size: 16, weight: .medium)
                            .foregroundColor(buttonColor)
                            .opacity(isSelected ? 1 : 0)

                        Button {
                            dayQuantities[fullDay] = qty + 1
                               shopModel.addToWeeklyBasket(product: product, schedule: dayQuantities)
                            updateWeeklyServer()
                               showWeeklyToast()
                        } label: {
                            Circle()
                                .fill(Color.gray.opacity(0.15))
                                .frame(width: 36, height: 36)
                                .overlay(
                                    Image(systemName: "plus")
                                        .foregroundColor(buttonColor)
                                )
                        }
                        .opacity(isSelected ? 1 : 0)
                        .disabled(!isSelected)
                    }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 8)
                .contentShape(Rectangle())
                .onTapGesture {
                    let newQty = isSelected ? 0 : 1
                    dayQuantities[fullDay] = newQty
                    shopModel.addToWeeklyBasket(product: product, schedule: dayQuantities)
                    updateWeeklyServer()
                    showWeeklyToast()
                }
            }
        }
        .overlay(
            VStack {
                if showToast {
                    Text("\(toastText)")
                        .appFont(size: 14, weight: .medium)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(getColor(forKey: "buttonColor", defaultColor: .black))
                        .foregroundColor(getColor(forKey: "buttonTextColor", defaultColor: .white))
                        .cornerRadius(12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .padding(.bottom, 30)
                }
                Spacer()
            },
            alignment: .bottom
        )
        .animation(.easeInOut, value: showToast)
        .padding(.top, 10)
        .sheet(isPresented: $showWeeklyInfo) {
            let buttonColor = getColor(forKey: "buttonColor", defaultColor: .black)

            VStack(spacing: 20) {
                Capsule()
                    .fill(Color.secondary)
                    .frame(width: 40, height: 5)
                    .padding(.top, 12)

                Text("תפריט שבועי")
                    .appFont(size: 22, weight: .bold)
                    .multilineTextAlignment(.center)
                    .foregroundColor(buttonColor)

                Text("בחר את הימים שתרצה לקבל את המוצר הזה באופן קבוע.\nהמשלוח ימתין עבורך בקופסאת הלחם ליד הדלת - אין צורך לבצע הזמנה כל שבוע מחדש.")
                    .appFont(size: 16, weight: .regular)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .foregroundColor(buttonColor)
                Spacer()
                Button("סגור") {
                    showWeeklyInfo = false
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(getColor(forKey: "buttonColor", defaultColor: .black))
                .foregroundColor(getColor(forKey: "buttonTextColor", defaultColor: .white))
                .cornerRadius(12)
                .padding(.horizontal, 20)

             
            }
            .presentationDetents([.height(270)])
        }
    }
    
    private var productBadges: some View {
        HStack(spacing: 8) {
            if product.popular == "1" {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 10))
                    Text("POPULAR")
                        .font(.system(size: 10))
                        .fontWeight(.bold)
                }
                .foregroundColor(.white)
                .padding(.horizontal, 4)
                .padding(.vertical, 3)
                .background(getColor(forKey: "highlightTextColor", defaultColor: .clear))
                .cornerRadius(14)
                .cornerRadius(6)
            }
            
            if product.diet == "VE" {
                HStack(spacing: 4) {
                    Text("🌱").font(.system(size: 10))
                    Text("VEGAN")
                        .font(.system(size: 10))
                        .fontWeight(.bold)
                }
                .foregroundColor(.black)
                .padding(.horizontal, 4)
                .padding(.vertical, 3)
                .background(Color(hex: "#eafce5"))
                .cornerRadius(14)
            } else if product.diet == "V" {
                HStack(spacing: 4) {
                    Text("🥦").font(.system(size: 10))
                    Text("VEGETARIAN")
                        .font(.system(size: 10))
                        .fontWeight(.bold)
                }
                .foregroundColor(.black)
                .padding(.horizontal, 4)
                .padding(.vertical, 3)
                .background(Color(hex: "#eafce5"))
                .cornerRadius(12)
            }
        }
    }
    
    private var productOptions: some View {
        Group {
            if !product.options.isEmpty {
                let grouped = Dictionary(grouping: product.options) { opt in
                    opt.groupTitle?.isEmpty == false ? opt.groupTitle! : "Additions"
                }
                ForEach(grouped.keys.sorted(), id: \.self) { groupKey in
                    let groupItems = grouped[groupKey] ?? []
                    let maxSelection = groupItems.first?.valueMax ?? 0
                    Text(groupKey)
                        .appFont(size: 16, weight: .semibold)
                        .padding(.top, 15)
                    if maxSelection >= 2 && maxSelection <= 5 {
                        Text("Choose up to \(maxSelection)")
                            .foregroundColor(.gray)
                            .font(.footnote)
                            .padding(.top, -10)
                    }
                    ForEach(groupItems, id: \.id) { option in
                        let isSingleSelect = (maxSelection <= 1)
                        Button {
                            handleOptionSelection(option, groupKey: groupKey, singleSelect: isSingleSelect, maxSelection: maxSelection)
                            updateTotal()
                        } label: {
                            HStack {
                                if isSingleSelect {
                                    let isSelected = singleSelections[groupKey] == option.id
                                    SelectableCircle(isSelected: isSelected, isRadioStyle: true)
                                } else {
                                    let isChecked = multiSelections[groupKey]?.contains(option.id) ?? false
                                    SelectableCircle(isSelected: isChecked, isRadioStyle: false)
                                }
                                Text(option.name)
                                    .padding(.leading, 10)
                                    .appFont(size: 16, weight: .regular)
                                Spacer()
                                if option.price > 0 {
                                    Text("+ \(option.price, format: .currency(code: "GBP"))")
                                        .foregroundColor({
                                            let c1 = getColor(forKey: "viewBasketButtonColor", defaultColor: .clear)
                                            if c1 != .clear { return c1 }
                                            let c3 = getColor(forKey: "buttonColor", defaultColor: .clear)
                                            if c3 != .clear { return c3 }
                                            return .black
                                        }())
                                        .appFont(size: 16, weight: .regular)
                                }
                            }
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
    }
    
    private var bottomControls: some View {
        VStack {
            Spacer()
            HStack {
                quantityControls
                addButton
            }
            .padding(.horizontal)
        }
    }
    
    private var quantityControls: some View {
        HStack {
            Button {
                if canDecrementToZero {
                    if amount > 0 { amount -= 1 }
                } else {
                    if amount > 1 { amount -= 1 }
                }
                updateTotal()
            } label: {
                Circle()
                    .fill(colorScheme == .dark ? Color(hex: "#242523") : Color.white)
                    .frame(width: 30, height: 30)
                    .overlay(
                        Image(systemName: "minus")
                            .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .blue))
                    )
            }
            
            Text("\(amount)")
                .appFont(size: 14, weight: .medium)
                .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .blue))
                .padding(.horizontal, 10)
                .frame(minWidth: 36)
                .fixedSize(horizontal: true, vertical: false)
            
            Button {
                if let maxAmt = product.maxAmount, maxAmt > 0 {
                    if amount < maxAmt { amount += 1 }
                } else {
                    amount += 1
                }
                updateTotal()
            } label: {
                Circle()
                    .fill(colorScheme == .dark ? Color(hex: "#242523") : Color.white)
                    .frame(width: 30, height: 30)
                    .overlay(
                        Image(systemName: "plus")
                            .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .blue))
                    )
            }
        }
        .padding()
        .background(colorScheme == .dark ? Color(hex: "#1f3743") : Color(hex: "#f5f5f5"))
        .cornerRadius(10)
        .frame(width: 135)
        .padding(.trailing, 5)
    }
    
    private var addButton: some View {
        Button {
            if isRemoving { amount = 0 }
            addToOrder()
            presentationMode.wrappedValue.dismiss()
        } label: {
            HStack {
                Text((isRemoving || amount == 0)
                     ? "Remove "
                     : (initialAmount > 0 ? "Update order " : "Add to order ")
                )
                .appFont(size: 16, weight: .bold)
                
                Spacer()
                
                Text(
                    "£\(String(format: "%.2f", amount == 0 ? Double(editablePrice) ?? 0 : total)) "
                )
                .appFont(size: 16, weight: .bold)
            }
            .padding(.horizontal)
            .frame(height: 60)
            .foregroundColor(
                colorScheme == .dark
                    ? Color(hex: "#242523")
                    : getColor(forKey: "buttonTextColor", defaultColor: .white)
            )
            .background(
                (isRemoving || amount == 0)
                ? Color.red
                : getColor(forKey: "buttonColor", defaultColor: .black)
            )
            .cornerRadius(10)
        }
        .buttonStyle(.plain)
        
       
    }
    
    private var closeButton: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    presentationMode.wrappedValue.dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(Color(hex: "#1b1c20"))
                        .padding(10)
                        .background(Color(hex: "#ededed"))
                        .clipShape(Circle())
                }
                .padding(.trailing, 16)
                .padding(.top, 16)
            }
            Spacer()
        }
    }
    
    // MARK: - Methods
    
    private func onAppearActions() {
        if product.amount > 0, product.options.isEmpty {
            amount = product.amount
            initialAmount = product.amount
            canDecrementToZero = true
            isRemoving = true
        } else {
            amount = 1
            initialAmount = 0
            canDecrementToZero = false
            isRemoving = false
        }
        
        if let maxAmt = product.maxAmount, maxAmt > 0, amount > maxAmt {
            amount = maxAmt
        }
        
        autoSelectSingleOption()
        updateTotal()
    }
    
    private func autoSelectSingleOption() {
        guard !product.options.isEmpty else { return }
        let grouped = Dictionary(grouping: product.options) { opt in
            opt.groupTitle?.isEmpty == false ? opt.groupTitle! : "Additions"
        }
        for (groupKey, groupItems) in grouped {
            let maxSelection = groupItems.first?.valueMax ?? 0
            if maxSelection <= 1, let firstOpt = groupItems.first {
                singleSelections[groupKey] = firstOpt.id
                if let idx = product.options.firstIndex(where: { $0.id == firstOpt.id }) {
                    product.options[idx].isSelected = true
                }
            }
        }
    }
    
    private func handleOptionSelection(_ option: Option, groupKey: String, singleSelect: Bool, maxSelection: Int) {
        if singleSelect {
            product.options.forEach {
                if $0.groupTitle == option.groupTitle {
                    $0.isSelected = false
                }
            }
            singleSelections[groupKey] = option.id
            if let idx = product.options.firstIndex(where: { $0.id == option.id }) {
                product.options[idx].isSelected = true
            }
        } else {
            var currentSet = multiSelections[groupKey] ?? []
            if currentSet.contains(option.id) {
                currentSet.remove(option.id)
                if let idx = product.options.firstIndex(where: { $0.id == option.id }) {
                    product.options[idx].isSelected = false
                }
            } else {
                if maxSelection == 0 || currentSet.count < maxSelection {
                    currentSet.insert(option.id)
                    if let idx = product.options.firstIndex(where: { $0.id == option.id }) {
                        product.options[idx].isSelected = true
                    }
                }
            }
            multiSelections[groupKey] = currentSet
        }
    }
    
    
     func updateWeeklyServer() {
        guard let customerId = Int(userId), customerId > 0 else { return }

        let dayMap: [String: Int] = [
            "Sunday": 1, "Monday": 2, "Tuesday": 3,
            "Wednesday": 4, "Thursday": 5, "Friday": 6
        ]

        let lines = dayQuantities.compactMap { day, qty -> String? in
            guard qty > 0, let dayIndex = dayMap[day] else { return nil }
            return "\(product.id)|\(dayIndex)|\(qty)"
        }

        guard !lines.isEmpty else { return }

        let dataString = lines.joined(separator: "$")
        let urlString = "https://minitel.co.uk/https/request.aspx?command=updateSub&customerId=\(customerId)&data=\(dataString)&shop=\(shopId)"

        guard let url = URL(string: urlString) else { return }
        print(url)
        URLSession.shared.dataTask(with: url).resume()
    }
    
    private func updateTotal() {
        var selectedIDs = Set<UUID>()
        singleSelections.values.forEach { selectedIDs.insert($0) }
        multiSelections.values.forEach { selectedIDs.formUnion($0) }
        
        let selectedOptionsPrice = product.options
            .filter { selectedIDs.contains($0.id) }
            .reduce(0.0) { $0 + $1.price }
        
        let basePrice = Double(editablePrice) ?? 0.0
        total = Double(amount) * (basePrice + selectedOptionsPrice)
    }
    
    private func addToOrder() {
        if dayQuantities.values.contains(where: { $0 > 0 }) {
            // Add to weekly basket with existing dayQuantities
            shopModel.addToWeeklyBasket(product: product, schedule: dayQuantities)

          

            presentationMode.wrappedValue.dismiss()
        } else {
            // Add to normal basket
            shopModel.addToBasket(userId: userId, product: product, amount: amount, edit: 0) { _ in
                presentationMode.wrappedValue.dismiss()
            }
        }
    }
}


func shortSummary(_ days: [String: Int]) -> String {
    days.filter { $0.value > 0 }
        .map { "\($0.key.prefix(3)): \($0.value)" }
        .joined(separator: ", ")
}
// MARK: - SelectableCircle
struct SelectableCircle: View {
    var isSelected: Bool
    var isRadioStyle: Bool
    
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        if isRadioStyle {
            ZStack {
                Circle()
                    .fill(isSelected
                          ? (getDarkMode() ? Color.blue : getColor(forKey: "buttonColor", defaultColor: .black))
                          : Color.gray.opacity(0.1))
                    .frame(width: 24, height: 24)
                    .overlay(
                        Circle().stroke(
                            isSelected
                            ? (getDarkMode() ? Color.blue : getColor(forKey: "buttonColor", defaultColor: .black))
                            : Color(hex: "#d8d8d8"),
                            lineWidth: 2
                        )
                    )
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(
                            colorScheme == .dark
                            ? Color(hex: "#242523")
                            : getColor(forKey: "buttonTextColor", defaultColor: .white)
                        )
                }
            }
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(isSelected
                          ? (getDarkMode() ? Color.blue : getColor(forKey: "buttonColor", defaultColor: .black))
                          : Color.gray.opacity(0.1))
                    .frame(width: 24, height: 24)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4).stroke(
                            isSelected
                            ? (getDarkMode() ? Color.blue : getColor(forKey: "buttonColor", defaultColor: .black))
                            : Color(hex: "#d8d8d8"),
                            lineWidth: 2
                        )
                    )
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(
                            colorScheme == .dark
                            ? Color(hex: "#242523")
                            : getColor(forKey: "buttonTextColor", defaultColor: .white)
                        )
                }
            }
        }
    }
}


/// A preference key to store the maximum height of our child view.
struct HeightPreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}


import SwiftUI
import Kingfisher

struct WeeklySheetView: View {
    @ObservedObject var shopModel: ShopModel
    @Environment(\.dismiss) var dismiss

    func displayDay(from code: String) -> String {
        switch code {
        case "1": return "Sunday"
        case "2": return "Monday"
        case "3": return "Tuesday"
        case "4": return "Wednesday"
        case "5": return "Thursday"
        case "6": return "Friday"
        default: return code
        }
    }

    var body: some View {
        let textColor = getColor(forKey: "textColor", defaultColor: .black)

        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button(action: {
                        shopModel.showWeeklySheet = false
                        dismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(Color(hex: "#1b1c20"))
                            .padding(10)
                            .background(Color(hex: "#ededed"))
                            .clipShape(Circle())
                    }
                    .padding(.trailing, 20)
                    .padding(.top, 30)
                }

                HStack {
                    Text("My weekly plan")
                        .appFont(size: 26, weight: .bold)
                        .foregroundColor(textColor)
                        .padding(.leading, 20)
                        .padding(.top, 10)
                    Spacer()
                }

                List {
                    ForEach(groupedByDay.keys.sorted(), id: \.self) { day in
                        Section {
                            ForEach(groupedByDay[day] ?? []) { sub in
                                HStack {
                                    KFImage(URL(string: sub.imageUrl))
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 50, height: 50)
                                        .clipShape(RoundedRectangle(cornerRadius: 2))
                                        .clipped()

                                    Text(sub.name)
                                        .appFont(size: 16, weight: .regular)
                                        .foregroundColor(textColor)

                                    Spacer()

                                    HStack(spacing: 12) {
                                        Button(action: {
                                            updateAmount(for: sub.productId, delta: -1)
                                        }) {
                                            Image(systemName: "minus.circle.fill")
                                                .font(.system(size: 20))
                                                .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .black))
                                        }
                                        .disabled(sub.amount <= 0)

                                        Text("\(sub.amount)")
                                            .appFont(size: 16, weight: .medium)
                                            .foregroundColor(textColor)

                                        Button(action: {
                                            updateAmount(for: sub.productId, delta: 1)
                                        }) {
                                            Image(systemName: "plus.circle.fill")
                                                .font(.system(size: 20))
                                                .foregroundColor(getColor(forKey: "buttonColor", defaultColor: .black))
                                        }
                                    }
                                }
                                .padding(.vertical, 6)
                                .padding(.horizontal, 20)
                                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                                .listRowBackground(Color.white)
                                .listRowSeparator(.hidden)
                            }
                        } header: {
                            Text(displayDay(from: day))
                                .appFont(size: 18, weight: .semibold)
                                .foregroundColor(textColor)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, 0)
                                .padding(.bottom, 10)
                                .background(Color.white)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .background(Color.white)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .onAppear {
            if let cid = UserDefaults.standard.string(forKey: "cid") {
                shopModel.loadWeeklySubscriptions(for: cid)
            }
        }
    }

    private var groupedByDay: [String: [WeeklySubscription]] {
        Dictionary(grouping: shopModel.weeklySubscriptions) { $0.day }
    }

    private func updateAmount(for productId: String, delta: Int) {
        guard let index = shopModel.weeklySubscriptions.firstIndex(where: { $0.productId == productId }) else { return }
        var sub = shopModel.weeklySubscriptions[index]
        sub.amount = max(sub.amount + delta, 0)
        shopModel.weeklySubscriptions[index] = sub
    }
}
