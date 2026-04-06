import SwiftUI
import Kingfisher
import StoreKit
import FBSDKCoreKit
import AppTrackingTransparency

struct ShopView: View {
    @StateObject var shopModel = ShopModel()
    @StateObject var adminModel = AdminModel()
    @StateObject private var loginManager: LoginManager
    @StateObject private var scrollManager = ScrollManager()
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @State private var isImagePickerPresented = false
    @State private var selectedSetting: String? = nil
    @State private var selectedBackgroundColor = Color.white
    @State private var selectedButtonBackgroundColor = Color.blue
    @State private var selectedButtonTextColor = Color.white
    @State private var isDark = false
    @State private var menuMode = false
    @State private var navigateToMessageView = false
    @State private var showOrderView = false
    @State private var showCheckoutView = false
    @State private var showLoginView = false
    @State private var isEditSheetPresented = false
    @State private var isSettingsPresented = false
    @State private var isHistoryViewActive = false
    @State private var isAnimating = false
    @State private var isAnimationDisabled = false
    @State private var selectedProduct: Product?
    @State private var dragItem: Product?
    @State private var imageFormat = 0
    @State private var isImageLargeItemViewClicked = false
    @State private var selectedLanguage: String = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
    @State private var scrollOffset: CGFloat = 0
    @State private var scrollProxy: ScrollViewProxy?
    @State private var headerHeight: CGFloat = 0
    @State private var categoryUpdateTask: DispatchWorkItem?
    @State private var isInitialCategorySetupDone = false
    @State private var type = "shop"
    @State private var isGridView = false
    @State private var shouldObservePositions = true
    @State private var userName: String = ""
    @State private var showAccountView = false
    let categoriesAlignment = (UserDefaults.standard.string(forKey: "categoriesAlignment") ?? "center").lowercased()
    @State private var shopMessage: String = ""
    @State private var showShopMessageSheet = false
    @State private var sheetHeight: CGFloat = 0
    @State private var basketSheetHeight: CGFloat = 100
    @State private var weekly: Bool = true
    init(appState: AppState) {
        let shopModelInstance = ShopModel()
        _shopModel = StateObject(wrappedValue: shopModelInstance)
        _loginManager = StateObject(wrappedValue: LoginManager(shopModel: shopModelInstance, appState: appState))
        _selectedButtonBackgroundColor = State(initialValue: getColor(forKey: "buttonColor", defaultColor: .black))
        _selectedBackgroundColor = State(initialValue: getBgColor())
        _selectedButtonTextColor = State(initialValue: getColor(forKey: "buttonTextColor", defaultColor: .white))
        _isDark = State(initialValue: getDarkMode())
        _type = State(initialValue: getType())
    }
    
    var isUserDefaultBarTrue: Bool {
        UserDefaults.standard.bool(forKey: "isBar")
    }
    
    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        HeaderView(
                            selectedLanguage: $selectedLanguage,
                            viewModel: shopModel,
                            adminModel: adminModel,
                            loginManager: loginManager,
                            isDark: $isDark
                        )
                        .frame(height: shopModel.headerHeight)
                        
                        StickyHeader(
                            shopModel: shopModel,
                            headerHeight: $headerHeight,
                            selectedLanguage: $selectedLanguage,
                            selectedColor: $selectedBackgroundColor,
                            buttonBackgroundColor: $selectedButtonBackgroundColor,
                            buttonTextColor: $selectedButtonTextColor,
                            isDark: $isDark,
                            style: UserDefaults.standard.string(forKey: "categoryStyle") ?? "underline",
                            onCategoryTap: scrollToFirstProductInCategory
                        )
                        .padding(.top, 10 - calculateStickyHeaderOffset())
                        .zIndex(1)
                        
                        let products = shopModel.products
                        
                        if isGridView {
                            
                        } else {
                            LazyVStack(alignment: .leading, spacing: 8) {
                                ForEach(Array(products.enumerated()), id: \.1.id) { index, product in
                                    if index == 0 || product.category != products[index - 1].category {
                                        Text(
                                            product.category
                                                .replacingOccurrences(of: "and", with: "&")
                                                .uppercased()
                                        )
                                        .appFont(size: 18, weight: .bold)
                                        .padding(.horizontal, 10)
                                        .foregroundColor({
                                            let c1 = getColor(forKey: "categoryTitleTextColor", defaultColor: .clear)
                                            if c1 != .clear {
                                                return c1
                                            }
                                            let c2 = getColor(forKey: "textColor", defaultColor: .clear)
                                            if c2 != .clear {
                                                return c2
                                            }
                                            return .black
                                        }())
                                        .padding(.vertical, 15)
                                        .padding(.horizontal, 5)
                                        .frame(
                                            maxWidth: .infinity,
                                            alignment: categoriesAlignment != "left" ? .center : .leading
                                        )
                                    }
                                    
                                    Button(action: {
                                        selectedProduct = product
                                    }) {
                                        ListView(product: product)
                                    }
                                    .background(
                                        GeometryReader { geometry in
                                            Color.clear
                                                .preference(
                                                    key: ProductPositionPreferenceKey.self,
                                                    value: [product.id: geometry.frame(in: .named("scrollView")).minY]
                                                )
                                        }
                                    )
                                }
                            }
                            .background(.white)
                            .coordinateSpace(name: "scrollView")
                            .onPreferenceChange(ProductPositionPreferenceKey.self) { positions in
                                guard !isAnimationDisabled else { return }
                                let visibleY = headerHeight + 0
                                let sortedPositions = positions.sorted { $0.value < $1.value }
                                if let firstVisibleProductId = sortedPositions.first(where: { $0.value >= visibleY })?.key,
                                   let product = shopModel.products.first(where: { $0.id == firstVisibleProductId }) {
                                    guard shopModel.selectedCategory != product.category else { return }
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.2)) {
                                        shopModel.selectedCategory = product.category
                                        shopModel.selectedCategoryId = shopModel.categories.first(where: { $0.name == product.category })?.id
                                    }
                                }
                            }
                            .simultaneousGesture(
                                DragGesture().onChanged { _ in
                                    isAnimationDisabled = false
                                }
                            )
                            .padding(.horizontal, 0)
                            .padding(.top, 55)
                            .padding(.bottom, 100)
                            .onAppear {
                                scrollManager.proxy = proxy
                            }
                        }
                    }
                }
            }
            
            let hasRegularBasket = shopModel.subtotal > 0
            let hasWeekly = !shopModel.weeklyBasket.isEmpty || !shopModel.weeklySubscriptions.isEmpty

            if hasRegularBasket || hasWeekly {
                HStack(spacing: 10) {
                    if hasRegularBasket && !hasWeekly {
                        // Only View Basket (full width)
                        Button(action: {
                            shopModel.showingBasketSheet = true
                        }) {
                            HStack {
                                Text("\(shopModel.basket.filter { $0.amount > 0 }.count)")
                                    .foregroundColor(selectedButtonBackgroundColor)
                                    .frame(width: 22, height: 22)
                                    .background(Circle().fill(selectedButtonTextColor))
                                    .appFont(size: 13, weight: .medium)

                                Text("View Basket")
                                    .appFont(size: 16, weight: .bold)
                                    .foregroundColor(selectedButtonTextColor)

                                Spacer()

                                Text(shopModel.calculateTotal(basket: shopModel.basket))
                                    .appFont(size: 16, weight: .medium)
                                    .foregroundColor(selectedButtonTextColor)
                            }
                            .padding(.horizontal, 15)
                            .frame(height: 60)
                            .background(selectedButtonBackgroundColor)
                            .cornerRadius(10)
                        }

                    } else if !hasRegularBasket && hasWeekly {
                        // Only Weekly (full width)
                        Button(action: {
                            shopModel.showWeeklySheet = true
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "calendar.badge.clock")
                                    .font(.system(size: 20, weight: .bold))
                                Text("Weekly plan")
                                    .appFont(size: 16, weight: .bold)
                            }
                            .foregroundColor(selectedButtonTextColor)
                            .frame(maxWidth: .infinity)
                            .frame(height: 60)
                            .background(selectedButtonBackgroundColor)
                            .cornerRadius(10)
                        }

                    } else {
                        // Both buttons side by side
                        Button(action: {
                            shopModel.showingBasketSheet = true
                        }) {
                            HStack {
                                Text("\(shopModel.basket.filter { $0.amount > 0 }.count)")
                                    .foregroundColor(selectedButtonBackgroundColor)
                                    .frame(width: 22, height: 22)
                                    .background(Circle().fill(selectedButtonTextColor))
                                    .appFont(size: 13, weight: .medium)

                                Text("View Basket")
                                    .appFont(size: 16, weight: .bold)
                                    .foregroundColor(selectedButtonTextColor)

                                Spacer()

                                Text(shopModel.calculateTotal(basket: shopModel.basket))
                                    .appFont(size: 16, weight: .medium)
                                    .foregroundColor(selectedButtonTextColor)
                            }
                            .padding(.horizontal, 15)
                            .frame(height: 60)
                            .background(selectedButtonBackgroundColor)
                            .cornerRadius(10)
                        }

                        Button(action: {
                            shopModel.showWeeklySheet = true
                        }) {
                            Image(systemName: "calendar.badge.clock")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(selectedButtonTextColor)
                                .frame(width: 80, height: 60)
                                .background(selectedButtonBackgroundColor)
                                .cornerRadius(10)
                        }
                    }
                }
                .padding(.horizontal, 15)
                .padding(.bottom, 10)
                .transition(.move(edge: .bottom))
                .animation(.easeInOut(duration: 0.3), value: "\(shopModel.subtotal)-\(shopModel.weeklyBasket.count)-\(shopModel.weeklySubscriptions.count)")
            }
        }
        .navigationBarHidden(true)
        .toolbarBackground(.white, for: .navigationBar)
        .animation(.easeInOut, value: shopModel.subtotal)
        .background(colorScheme == .dark ? Color.black : selectedBackgroundColor)
        .background(NavigationLink(destination: TrackerView(order: shopModel.lastOrder ?? Order.default), isActive: $shopModel.showOrderView) { EmptyView() }.hidden())
        .overlay((colorScheme == .dark ? Color.black : selectedBackgroundColor).frame(height: 50).edgesIgnoringSafeArea(.top), alignment: .top)
        .onAppear {
            shopId = appState.shopId
            if shopId.count > 0 {
                shopModel.fetchProducts(oid: "", shopId: shopId, uid: userId)
            }

            if let msg = UserDefaults.standard.string(forKey: "shopMessage"), !msg.isEmpty {
                shopMessage = msg
            }

            if weekly {
                if let cid = UserDefaults.standard.string(forKey: "cid") {
                    shopModel.loadWeeklySubscriptions(for: cid)
                }
            }
        }
        .sheet(isPresented: $shopModel.showWeeklySheet) {
            WeeklySheetView(shopModel: shopModel)
        }
        .sheet(isPresented: $showShopMessageSheet) {
          VStack(spacing: 20) {
              let displayText = shopMessage.replacingOccurrences(of: "\\n", with: "\n")
            Text(displayText)
                  .lineLimit(nil)
              .multilineTextAlignment(.center)
              .font(.custom("IndieFlower", size: 24))
              .padding()
              
              Button {
                   showShopMessageSheet = false
                   UserDefaults.standard.removeObject(forKey: "shopMessage")
                 } label: {
                   Text("OK")
                     .appFont(size: 16, weight: .semibold)
                     .foregroundColor(selectedButtonTextColor)
                     .padding()
                     .frame(maxWidth: .infinity)
                     .background(selectedButtonBackgroundColor)
                     .cornerRadius(10)
                 }
                 .padding(.horizontal, 20)
          }
          // measure it
          .background(
            GeometryReader { proxy in
              Color.clear
                .preference(key: SheetHeightKey.self,
                            value: proxy.size.height)
            }
          )
          // update state whenever it changes
          .onPreferenceChange(SheetHeightKey.self) { newHeight in
            sheetHeight = newHeight
          }
          // apply exactly that height as your detent
          .presentationDetents([ .height(sheetHeight+270) ])
          .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $shopModel.showLoginSheet) {
            LoginSheet(shopModel: shopModel, loginManager: loginManager)
                .applyDynamicDetents(.customHeight(400))
                .applyDynamicDetents(.customHeight(400))
        }
        .fullScreenCover(isPresented: $appState.showLogin) {
            LoginView().environmentObject(appState)
        }
        .sheet(isPresented: Binding(get: { shopModel.showingBasketSheet && shopModel.subtotal > 0 }, set: { shopModel.showingBasketSheet = $0 })) {
            BasketSheetView(
                isImageLargeItemViewClicked: $isImageLargeItemViewClicked,
                onCheckout: {
                    showCheckoutView = true
                    sendLogMessage(message: "tapped Checkout (ios)")
                },
                shopModel: shopModel,
                isPresentedFromCheckoutView: false,
                measuredHeight: $basketSheetHeight
            )
            .applyDynamicDetents(.customHeight(basketSheetHeight))
            .background(colorScheme == .dark ? Color.clear : selectedBackgroundColor)
        }
        .navigationDestination(isPresented: $showCheckoutView) {
            CheckoutView(shopModel: shopModel, loginManager: loginManager)
        }
     //   .background(NavigationLink(destination: AccountView(appState: appState).environmentObject(appState), isActive: $showAccountView) { EmptyView() })
        .sheet(isPresented: $appState.showGreetingSheet) {
            GreetingSheet(name: appState.userName)
                .applyDynamicDetents(.customHeight(500))
                .onAppear{
                    shopModel.fetchProducts(oid: "", shopId: shopId, uid: userId)
                }
           
        }
       
        .sheet(item: $selectedProduct) { product in
            let dynamicHeight = calculateDynamicHeight(for: product, in: shopModel)
            ProductSheetView(product: product, imageFormat: imageFormat, shopModel: shopModel)
                .applyDynamicDetents(.customHeight(dynamicHeight))
                .background(getBgColor())
        }
        .onChange(of: selectedProduct) { newValue in
            if newValue == nil {
                shopModel.fetchProducts(oid: "", shopId: shopId, uid: userId)
            }
        }
    }

// 1️⃣ Define a PreferenceKey
struct SheetHeightKey: PreferenceKey {
  static var defaultValue: CGFloat = 0
  static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
    value = nextValue()
  }
}
    
    private func calculateStickyHeaderOffset() -> CGFloat {
        let window = UIApplication.shared.windows.first
        let statusBarHeight = window?.safeAreaInsets.top ?? 0
        return statusBarHeight
    }
    
    private func scrollToFirstProductInCategory(categoryName: String) {
        guard let proxy = scrollManager.proxy else { return }
        guard let firstProduct = shopModel.products.first(where: { $0.category == categoryName }) else { return }
        isAnimationDisabled = true
        let yOffset = headerHeight - (isUserDefaultBarTrue ? 398 : type == "menu" ? 350 : 68)
        withAnimation {
            proxy.scrollTo(firstProduct.id, anchor: .init(x: 0.5, y: -yOffset / UIScreen.main.bounds.height))
        }
    }
    
    func calculateDynamicHeight(for product: Product, in shopModel: ShopModel) -> CGFloat {
        let optionsCount = product.options.filter { $0.type == .option }.count
        let additionsCount = product.options.filter { $0.type == .addition }.count
        let optionsHeight = optionsCount > 0 ? CGFloat(optionsCount) * 30 + 20 : 0
        let additionsHeight = additionsCount > 0 ? CGFloat(additionsCount) * 30 + 20 : 0
        
        let nameLabel = UILabel()
        nameLabel.numberOfLines = 0
        nameLabel.font = UIFont.boldSystemFont(ofSize: 30)
        nameLabel.text = product.name
        let nameHeight = nameLabel
            .sizeThatFits(CGSize(width: UIScreen.main.bounds.width - 30,
                                 height: .greatestFiniteMagnitude))
            .height
        
        let descriptionLabel = UILabel()
        descriptionLabel.numberOfLines = 0
        descriptionLabel.font = UIFont.systemFont(ofSize: 15)
        descriptionLabel.text = product.description
        let descriptionHeight = descriptionLabel
            .sizeThatFits(CGSize(width: UIScreen.main.bounds.width - 30,
                                 height: .greatestFiniteMagnitude))
            .height
        
        let descriptionPadding: CGFloat = (optionsCount == 0 && !product.description.isEmpty) ? 80 : 20
        let staticHeight: CGFloat = product.imageURL.isEmpty ? 200 : 550
        
        return (nameHeight
                + descriptionHeight
                + descriptionPadding
                + optionsHeight
                + additionsHeight
                + staticHeight)
    }
    
    struct CheckoutButton: View {
        let basket: [Product]
        let calculateTotal: () -> String
        @Binding var showBasketSheet: Bool
        @Binding var selectedLanguage: String
        @Binding var buttonBackgroundColor: Color
        @Binding var buttonTextColor: Color
        @Environment(\.colorScheme) var colorScheme
        
        var filteredBasketCount: Int {
            basket.filter { $0.amount > 0 }.count
        }
        
        var body: some View {
            Button(action: {
                showBasketSheet = true
            }) {
                HStack {
                    Text("\(filteredBasketCount)")
                        .foregroundColor({
                            let c1 = getColor(forKey: "viewBasketButtonColor", defaultColor: .clear)
                            if c1 != .clear { return c1 }
                            let c3 = getColor(forKey: "buttonColor", defaultColor: .clear)
                            if c3 != .clear { return c3 }
                            return .black
                        }())
                        .frame(width: 22, height: 22)
                        .background(
                            Circle()
                                .fill(colorScheme == .dark ? Color(hex: "#242523") : getColor(forKey: "buttonTextColor", defaultColor: .white))
                        )
                        .appFont(size: 13, weight: .medium)
                    
                    Text("View basket")
                        .foregroundColor(colorScheme == .dark ? Color(hex: "#242523") : getColor(forKey: "buttonTextColor", defaultColor: .white))
                        .appFont(size: 16, weight: .bold)
                    
                    Spacer()
                    
                    Text("\(calculateTotal()) ")
                        .appFont(size: 16, weight: .medium)
                        .foregroundColor(colorScheme == .dark ? Color(hex: "#242523") : getColor(forKey: "buttonTextColor", defaultColor: .white))
                }
                .padding(.horizontal, 15)
                .frame(height: 60)
                .background(getDarkMode() ? .blue : getColor(forKey: "buttonColor", defaultColor: .black))
                .cornerRadius(10)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 15)
            .padding(.bottom, 0)
        }
    }
}

struct GreetingSheet: View {
    let name: String
    /// called right before the sheet dismisses
    var onDismiss: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    @Environment(\.presentationMode) private var presentationMode
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let firstName = name.components(separatedBy: " ").first ?? name

        VStack(alignment: .leading, spacing: 16) {
            // Logo centered, close button top‑right
            Image("bb+")
                .resizable()
                .scaledToFit()
                .frame(height: 150)
                .padding(.top, 16)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .topTrailing) {
                    Button {
                        onDismiss?()
                        presentationMode.wrappedValue.dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundColor(Color(hex: "#1b1c20"))
                            .padding(10)
                            .background(Color(hex: "#ededed"))
                            .clipShape(Circle())
                    }
                    .padding(.top, 16)
                    .padding(.trailing, 16)
                }
                .padding(.top, 16)

            // Main Content
            VStack(alignment: .center, spacing: 8) {
                Text("Welcome to Beigel Bake+")
                    .appFont(size: 24, weight: .bold)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                        Text("10% off any order")
                    }
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                        Text("Enjoy £0 delivery fee for orders above £20")
                    }
                   
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                        Text("Special offers and items")
                    }
                }
                .appFont(size: 16, weight: .regular)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 15)

                Text("We can’t wait to serve your next favourite beigel craving!")
                    .appFont(size: 14, weight: .regular)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 15)
            }
            .padding(.horizontal, 20)

            Spacer()

            Button {
                dismiss()
            } label: {
                Text("Start Shopping")
                    .foregroundColor(.white)
                    .appFont(size: 16, weight: .semibold)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(getColor(forKey: "buttonColor", defaultColor: .clear))
                    .cornerRadius(8)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 25)
        }
    }
}

struct LoyaltyStampsView: View {
    @State private var stampsCount: Int = 0
    @State private var showInstallPrompt = false
    @AppStorage("didPromptInstall") private var didPromptInstall = false
    @AppStorage("plus") private var plusValue: String = "0"

   // private var isPlusMember: Bool { plusValue == "1" }
    private var isPlusMember: Bool { true }
    init() {
        // 1. Load existing stamp count
        let storedString = UserDefaults.standard.string(forKey: "stamps") ?? "0"
        var count = Int(storedString) ?? 0

        // 2. If addStamp flag is set, increment once...
        if UserDefaults.standard.string(forKey: "addStamp") == "1" {
            count += 1
            // …and clear the flag so we don’t re‑add on next init
            UserDefaults.standard.set("0", forKey: "addStamp")
            // Persist the updated count back to UserDefaults
        }

        // 3. Initialize your @State with the final count
        self._stampsCount = State(initialValue: count)
    }
    var body: some View {
        VStack(spacing: 20) {
            Capsule()
                .fill(Color.secondary)
                .brightness(0.3)
                .frame(width: 40, height: 5)
                .padding(.top, 15)

         //   Text("Earn 1 stamp for each \(getStampsText()) you buy.\nCollect 10 stamps to get your 10th one free")
            Text("Gagnez 1 tampon pour chaque glace achetée. Collectez-en 10 et la 10ᵉ est offerte")
                .multilineTextAlignment(.center)
                .appFont(size: 16, weight: .regular)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .foregroundColor( getColor(forKey: "buttonColor", defaultColor: .clear))

            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        isPlusMember
                        // ——— PLUS MEMBER: use a Gradient with explicit stops ———
                        ? LinearGradient(
                            gradient: Gradient(stops: [
                                .init(color: Color(hex: "#F5E3A1").opacity(0.85), location: 0.0),
                                    .init(color: Color(hex: "#D4AF37").opacity(0.70), location: 0.5),
                                    .init(color: Color(hex: "#A97C50").opacity(0.85), location: 1.0)
                            ]),
                            startPoint: .bottomTrailing,
                            endPoint: .topLeading
                          )
                        // ——— NON‑PLUS: fallback to the old “buttonColor” gradient ———
                        : LinearGradient(
                            gradient: Gradient(colors: [
                              getColor(forKey: "buttonColor", defaultColor: .clear).opacity(0.80),
                              getColor(forKey: "buttonColor", defaultColor: .clear).opacity(0.70),
                              getColor(forKey: "buttonColor", defaultColor: .clear).opacity(0.80)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                          )
                      )
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
                    )
                    .shadow(color: .black.opacity(0.12), radius: 8, x: 0, y: 4)

                VStack(alignment: .leading, spacing: 0) {
                    Text(isPlusMember ? "\(getShopName().uppercased())+" : "\(getShopName().uppercased()) REWARDS")
                        .appFont(size: 20, weight: .semibold)
                        .foregroundColor(.clear)
                        .overlay(
                            LinearGradient(
                                gradient: Gradient(colors:
                                    // silver title stays the same
                                    [Color.white,
                                     Color(white: 0.93),
                                     Color(white: 0.85),
                                     Color(white: 0.93),
                                     Color.white]
                                ),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .mask(
                                Text(isPlusMember ? "\(getShopName().uppercased())+" : "\(getShopName().uppercased()) REWARDS")
                                    .appFont(size: 20, weight: .semibold)
                            )
                        )
                        .shadow(color: .black.opacity(0.10), radius: 0.5, y: 1)

                    Spacer().frame(height: 20)

                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            ForEach(0..<5) { i in
                                StampSlot(index: i,
                                          isFilled: i < stampsCount,
                                          isGift: false)
                                    .background(Circle().fill(Color.white))
                                    .rotationEffect(.degrees(Double((i * 13) % 11 - 5)))
                            }
                        }
                        HStack(spacing: 8) {
                            ForEach(5..<10) { i in
                                StampSlot(index: i,
                                          isFilled: i < stampsCount,
                                          isGift: i == 9)
                                    .background(Circle().fill(Color.white))
                                    .rotationEffect(.degrees(Double((i * 13) % 11 - 5)))
                            }
                        }
                    }
                }
                .padding(.top, 15)
                .padding(.horizontal, 10)
                .padding(.bottom, 30)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)

            Spacer()

            #if APPCLIP
            Button {
                showInstallPrompt = true
            } label: {
                Label("Get the full app", systemImage: "arrow.down.circle.fill")
                    .appFont(size: 17, weight: .medium)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(getColor(forKey: "buttonColor", defaultColor: .clear))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }
            .padding(.bottom, 15)
            .padding(.top, 0)
            .appStoreOverlay(isPresented: $showInstallPrompt) {
                SKOverlay.AppConfiguration(
                    appIdentifier: "id1471121787",
                    position: .bottom
                )
            }
            #endif
        }
        .padding(.horizontal, 20)
        .task {
            guard !didPromptInstall else { return }
            try? await Task.sleep(for: .seconds(5))
            showInstallPrompt = true
            didPromptInstall = true
        }
    }
}
struct StampSlot: View {
    let index: Int
    let isFilled: Bool
    let isGift: Bool
    private let stampSize: CGFloat = 55
    
    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(
                    isFilled
                        ? Color.clear
                        : getColor(forKey: "buttonColor", defaultColor: .black).opacity(0.2), // ⬅︎ placeholder + gift border
                    lineWidth: 1
                )
                .frame(width: stampSize, height: stampSize)
            
            if isGift {                                     // 🎁
                Image(systemName: "gift")
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(
                        isFilled
                            ? getColor(forKey: "buttonColor", defaultColor: .black)
                            : getColor(forKey: "buttonColor", defaultColor: .black).opacity(0.7)
                    )
                    .frame(width: 30, height: 30)
            } else if isFilled {                            // ✅ stamped
                if shopId == "23" {
                    Image("stamp\(index + 1)")
                        .resizable()
                        .scaledToFill()
                        .frame(width: stampSize, height: stampSize)
                        .clipShape(Circle())
                } else {
                    KFImage(URL(string: getBrandIcon()))
                        .resizable()
                        .scaledToFill()
                        .frame(width: stampSize, height: stampSize)
                        .clipShape(Circle())
                }
            } else {                                        // ⬜️ placeholder
                Image(systemName: "seal")                   // generic stamp icon
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(
                        getColor(forKey: "buttonColor", defaultColor: .black).opacity(0.2) // ⬅︎ placeholder tint
                    )
                    .frame(width: 28, height: 28)
            }
        }
    }
}
struct ListView: View {
    let product: Product
  
    var body: some View {
        VStack {
            HStack(alignment: .top, spacing: 5) {
                VStack(alignment: .leading, spacing: 0) {
                    (
                        Text(product.amount > 0 ? "\(product.amount) x " : "")
                            .foregroundColor({
                                let c1 = getColor(forKey: "productAmountTextColor", defaultColor: .clear)
                                if c1 != .clear { return c1 }
                                let c2 = getColor(forKey: "highlightTextColor", defaultColor: .clear)
                                if c2 != .clear { return c2 }
                                let c3 = getColor(forKey: "textColor", defaultColor: .clear)
                                if c3 != .clear { return c3 }
                                return .black
                            }())
                        +
                        Text(decodeHTMLEntities(product.name))
                            .foregroundColor({
                                let c1 = getColor(forKey: "productNameTextColor", defaultColor: .clear)
                                if c1 != .clear { return c1 }
                                let c3 = getColor(forKey: "textColor", defaultColor: .clear)
                                if c3 != .clear { return c3 }
                                return .black
                            }())
                    )
                    .appFont(size: 17, weight: .medium)
                    .lineLimit(1)
                    .padding(.top, 10)
                    
                    let truncatedDescription = decodeHTMLEntities(product.description)
                        .components(separatedBy: "\\n")
                        .first ?? ""
                    
                    Text(truncatedDescription)
                        .multilineTextAlignment(.leading)
                        .appFont(size: 13, weight: .regular)
                        .foregroundColor({
                            let c1 = getColor(forKey: "productDescTextColor", defaultColor: .clear)
                            if c1 != .clear { return c1 }
                            let c3 = getColor(forKey: "secondaryTextColor", defaultColor: .clear)
                            if c3 != .clear { return c3 }
                            return .gray
                        }())
                        .lineLimit(2)
                        .lineSpacing(0)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 5)
                    
                    Text("£\(product.price * (shopId == "1" ? 1.24 : 1.0), specifier: "%.2f")")
                        .appFont(size: 14, weight: .regular)
                        .foregroundColor({
                            let c1 = getColor(forKey: "productPriceTextColor", defaultColor: .clear)
                            if c1 != .clear { return c1 }
                            let c3 = getColor(forKey: "highlightTextColor", defaultColor: .clear)
                            if c3 != .clear { return c3 }
                            return .black
                        }())
                        .padding(.top, 5)
                    
                    HStack(spacing: 10) {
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
                        }
                        let dietParts = product.diet
                            .split(separator: ",")
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                        if dietParts.contains("VE") {
                            Text("🌱")
                        }
                        if dietParts.contains("V") {
                            Text("🥦")
                        }
                    }
                    .padding(.top, 5)
                }
                Spacer()
                KFImage(URL(string: product.imageURL))
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 100, height: 100)
                    .cornerRadius(8)
                    .clipped()
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 5)
            Divider()
        }
    }
}


struct HeaderView: View {
    @Binding var selectedLanguage: String
    @ObservedObject var viewModel: ShopModel
    @ObservedObject var adminModel: AdminModel
    var loginManager: LoginManager
    @EnvironmentObject var appState: AppState
    @Environment(\.presentationMode) var presentationMode
    @Binding var isDark: Bool
    @State private var offsetX: CGFloat = 0
    @State private var showLoginButton = false
    @State private var navigateToMessageView = false
    @State private var headerTitle: String = ""
    @State private var decodedSubtitle: String = ""
    @Environment(\.colorScheme) var colorScheme
    @State private var showOrderView = false
    @State private var currentStamps = 0
    @State private var showAccountView = false
    let styleString = UserDefaults.standard.string(forKey: "categoryStyle") ?? "none"
    
    var body: some View {
        VStack(spacing: 0) {
            topRow
            if !getBio().isEmpty {
                Text(
                    getBio()
                        .replacingOccurrences(of: "\\n", with: "\n")
                )
                .lineSpacing(1)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.center)
                .appFont(size: 14, weight: .regular)
                .foregroundColor({
                    let firstChoice = getColor(forKey: "bioTextColor", defaultColor: .clear)
                    if firstChoice != .clear {
                        return firstChoice
                    }
                    let secondChoice = getColor(forKey: "textColor", defaultColor: .clear)
                    if secondChoice != .clear {
                        return secondChoice
                    }
                    return .black
                }())
                .padding(.vertical, 5)
                .padding(.bottom, 10)
                .frame(maxWidth: 300)
            }
           
            if let order = viewModel.lastOrder {
                OrderStatusView(
                    orderStatus: order.pickup == "1" ? "Collection" : getStatusText(for: String(order.status)),
                    orderDate: order.deliveryTime,
                    productImages: order.images?.split(separator: "*").map(String.init) ?? [],
                    orderAgainAction: {
                        orderAgain(lastOrderId: order.orderId) {
                            viewModel.isBasketInitialized = false
                            viewModel.initializeBasketIfNeeded(products: viewModel.products, userId: userId)
                        }
                    },
                    detailsAction: {
                        adminModel.selectedOrder = order
                        viewModel.showOrderView = true
                    },
                    pickup: order.pickup ?? "0",
                    selectedOrder: Binding(get: { order }, set: { _ in order }),
                    showOrderView: $showOrderView,
                    pastOrder: order
                )
                .padding()
            }
        }
        .frame(maxWidth: .infinity)
        .background(
            GeometryReader { geometry in
                Color.clear
                    .onAppear { updateHeaderHeight(geometry: geometry) }
                    .onChange(of: viewModel.lastOrder) { _ in
                        updateHeaderHeight(geometry: geometry)
                    }
            }
        )
        .sheet(isPresented: $appState.showLoyaltySheet) {
#if APPCLIP
 let sheetHeight: CGFloat = 490
#else
 let sheetHeight: CGFloat = 390
#endif

LoyaltyStampsView()
    .applyDynamicDetents(.customHeight(sheetHeight))
        }
        .background {
            NavigationLink("", destination: AccountView(appState: appState), isActive: $showAccountView)
               .hidden()
        }
    }
    
    @State private var screensConfig: String = UserDefaults.standard.string(forKey: "screensConfig") ?? ""
    
    private var topRow: some View {
        ZStack {
            let alignment = UserDefaults.standard.string(forKey: "iconAlignment") ?? "center"
            
            HStack {
                if alignment == "left" {
                    KFImage(URL(string: colorScheme == .dark ? getIconDark() : getIcon()))
                        .resizable()
                        .scaledToFit()
                        .frame(height: getIconHeight())
                        .padding(.leading, 5)
                    Spacer()
                } else {
                    Spacer()
                    KFImage(URL(string: colorScheme == .dark ? getIconDark() : getIcon()))
                        .resizable()
                        .scaledToFit()
                        .frame(height: getIconHeight())
                    Spacer()
                }
            }
            
            HStack {
                VStack {
                    if appState.shopId == "23" {
                    #if !APPCLIP
                        Button(action: { presentationMode.wrappedValue.dismiss() }) {
                            ZStack(alignment: .leading) {
                                Circle()
                                    .fill(Color.white)
                                    .frame(width: 36, height: 36)
                                Image(systemName: "chevron.left")
                                    .foregroundColor(getColor(forKey: "brandColor", defaultColor: .blue))
                                    .font(.system(size: 18, weight: .medium))
                                    .padding(.leading, 4)
                            }
                        }
                        #endif
                    }
            #if !APPCLIP
                    KFImage(URL(string: getBrandIcon()))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 34, height: 34)
                        .padding(.leading, 0)
                        .padding(.top, 10)
                        .onTapGesture {
                            appState.showLoyaltySheet = true
                        }
                    #endif
                }
                .padding(.top, screensConfig == "welcome" ? -43 : 0)
                Spacer()
            }
            
            HStack {
                Spacer()
                HStack(spacing: 8) {
                    if getIsStarts() == "1" {
                        Image(systemName: "star")
                            .foregroundColor(.primary)
                            .font(.system(size: 20))
                            .frame(width: 24, height: 24)
                            .padding(.horizontal, 10)
                            .onTapGesture {
                                viewModel.showBeigelView.toggle()
                            }
                    }
                    if true {
                        if let email = UserDefaults.standard.string(forKey: "uEmail") {
                            let initials = email
                                .components(separatedBy: "@")
                                .first?
                                .prefix(2)
                                .uppercased() ?? "??"
                            Group {
                                if initials.lowercased() == "00" {
                                    Image(systemName: "person.crop.circle")
                                        .resizable()
                                        .scaledToFit()
                                        .foregroundColor(.primary)
                                        .frame(width: 25, height: 25)
                                        .background(
                                            Circle().fill(Color(UIColor.secondarySystemBackground))
                                        )
                                        .clipShape(Circle())
                                        .onTapGesture {
                                            showAccountView = true
                                        }
                                } else {
                                #if !APPCLIP
                                    Text(initials)
                                        .appFont(size: 14, weight: .regular)
                                        .foregroundColor(.primary)
                                        .frame(width: 38, height: 38)
                                        .background(
                                            Circle().fill(Color(UIColor.secondarySystemBackground))
                                        )
                                        .clipShape(Circle())
                                        .onTapGesture {
                                            showAccountView = true
                                        }
                                    #endif
                                }
                            }
                        } else {
                            #if !APPCLIP
                                Button(action: {
                                    viewModel.showLoginSheet = true
                                }) {
                                    Text("Login")
                                        .foregroundColor(
                                            colorScheme == .dark
                                            ? Color(hex: "#242523")
                                            : {
                                                let firstChoice = getColor(forKey: "loginButtonTextColor", defaultColor: .clear)
                                                if firstChoice != .clear { return firstChoice }
                                                let secondChoice = getColor(forKey: "buttonTextColor", defaultColor: .clear)
                                                return secondChoice != .clear ? secondChoice : .white
                                            }()
                                        )
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .appFont(size: 14, weight: .medium)
                                        .background({
                                            let firstChoice = getColor(forKey: "loginButtonColor", defaultColor: .clear)
                                            if firstChoice != .clear {
                                                return firstChoice
                                            } else {
                                                let secondChoice = getColor(forKey: "buttonColor", defaultColor: .clear)
                                                return secondChoice != .clear ? secondChoice : .black
                                            }
                                        }())
                                        .cornerRadius(8)
                                }
                                .padding(.top, 3)
                                .frame(height: 40)
                        #endif
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(Color.clear)
    }
    
    private func updateHeaderHeight(geometry: GeometryProxy) {
        viewModel.headerHeight = geometry.size.height
    }
    
    private func logout() {
        viewModel.isLoggedIn = false
        viewModel.isBasketInitialized = false
        
        let keysToRemove = ["uEmail", "cid", "oid", "adminId", "admin", "placeId"]
        for key in keysToRemove {
            UserDefaults.standard.removeObject(forKey: key)
        }
        UserDefaults.standard.synchronize()
        
        appState.fetchAndSaveAssets() { hasDynamicSplash in
            if hasDynamicSplash {
                print("Dynamic splash config was found.")
            } else {
                print("No dynamic splash config.")
            }
            presentationMode.wrappedValue.dismiss()
        }
    }
}

struct StickyHeader: View {
    @ObservedObject var shopModel: ShopModel
    @EnvironmentObject var scrollManager: ScrollManager
    @Binding var headerHeight: CGFloat
    @Binding var selectedLanguage: String
    @Binding var selectedColor: Color
    @Binding var buttonBackgroundColor: Color
    @Binding var buttonTextColor: Color
    @Binding var isDark: Bool
    
    @Namespace private var underlineNamespace
    @Environment(\.colorScheme) var colorScheme
    var style: String = UserDefaults.standard.string(forKey: "categoryStyle") ?? "underline"
    var onCategoryTap: (String) -> Void
    
    @State private var contentWidth: CGFloat = 0
    let categoriesAlignment = (UserDefaults.standard.string(forKey: "categoriesAlignment") ?? "center").lowercased()
    
    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                ScrollViewReader { scrollProxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        if shopModel.categories.count <= 3 && categoriesAlignment != "left" {
                            LazyHStack(spacing: 10) {
                                ForEach(shopModel.categories) { category in
                                    categoryView(category: category, style: style, scrollProxy: scrollProxy)
                                }
                            }
                            .background(WidthReader())
                            .onPreferenceChange(WidthKey.self) { newWidth in
                                contentWidth = newWidth
                            }
                            .frame(
                                width: contentWidth < geometry.size.width ? geometry.size.width : contentWidth,
                                alignment: .center
                            )
                            .padding(.horizontal, 20)
                        } else {
                            LazyHStack(spacing: 10) {
                                ForEach(shopModel.categories) { category in
                                    categoryView(category: category, style: style, scrollProxy: scrollProxy)
                                }
                            }
                            .padding(.horizontal, 20)
                        }
                    }
                    .frame(height: 57)
                    .onChange(of: shopModel.selectedCategoryId) { newCategoryId in
                        if let newCategoryId {
                            DispatchQueue.main.async {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.2)) {
                                    scrollProxy.scrollTo(newCategoryId, anchor: .center)
                                }
                            }
                        }
                    }
                }
            }
            .background(
                Group {
                    if style == "underline" {
                        (colorScheme == .dark ? Color.black : selectedColor)
                            .overlay(
                                Divider()
                                    .frame(height: 0.5)
                                    .foregroundColor(Color(hex: "#d8d8d8")),
                                alignment: .bottom
                            )
                    } else {
                        (colorScheme == .dark ? Color.black : selectedColor)
                    }
                }
            )
            .padding(.top,
                isUserDefaultBarTrue
                ? navigationBarHeight() + 40
                : geometry.safeAreaInsets.top + navigationBarHeight()
            )
            .offset(y: max(-geometry.frame(in: .global).minY, 0))
            .zIndex(1)
            .onAppear {
                updateHeaderHeight(geometry: geometry)
                selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
            }
            .onChange(of: geometry.size.height) { newHeight in
                headerHeight = newHeight
            }
        }
    }
    
    @ViewBuilder
    private func categoryView(category: Category, style: String, scrollProxy: ScrollViewProxy) -> some View {
        switch style {
        case "underline":
            UnderlineCategoryView(category: category, selectedLanguage: selectedLanguage, selectedCategoryId: shopModel.selectedCategoryId, style: style, underlineNamespace: underlineNamespace)
                .onTapGesture { selectCategory(category, scrollProxy) }

        case "dottedUnderline":
            DottedUnderlineCategoryView(category: category, selectedLanguage: selectedLanguage, selectedCategoryId: shopModel.selectedCategoryId, style: style, underlineNamespace: underlineNamespace)
                .onTapGesture { selectCategory(category, scrollProxy) }

        case "background":
            BackgroundCapsuleCategoryView(category: category, selectedLanguage: selectedLanguage, selectedCategoryId: shopModel.selectedCategoryId)
                .onTapGesture { selectCategory(category, scrollProxy) }

        default:
            Text(category.name
                .replacingOccurrences(of: "and", with: "&")
                .uppercased()
            )
            .padding(.horizontal, 10)
            .padding(.top, 15)
            .foregroundColor(.gray)
            .appFont(size: 12, weight: .medium)
            .onTapGesture { selectCategory(category, scrollProxy) }
        }
    }
    
    private func selectCategory(_ category: Category, _ scrollProxy: ScrollViewProxy) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0.2)) {
            shopModel.selectedCategoryId = category.id
            shopModel.selectedCategory = category.name
            onCategoryTap(category.name)
            scrollProxy.scrollTo(category.id, anchor: .center)
        }
    }

    private func navigationBarHeight() -> CGFloat {
        let window = UIApplication.shared.windows.first
        let statusBarHeight = window?.safeAreaInsets.top ?? 0
        return max(0, statusBarHeight - 13)
    }

    private func updateHeaderHeight(geometry: GeometryProxy) {
        headerHeight = geometry.size.height
    }

    private var isUserDefaultBarTrue: Bool {
        UserDefaults.standard.bool(forKey: "bar")
    }
}

// MARK: - Dotted Line Shape
struct DottedLine: Shape {
    let dotDiameter: CGFloat
    let spacing: CGFloat
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let totalWidth = rect.width
        let segmentWidth = dotDiameter + spacing
        let dotCount = Int(totalWidth / segmentWidth)
        let leftover = totalWidth - (CGFloat(dotCount) * segmentWidth)
        let startX = leftover / 2
        
        for i in 0..<dotCount {
            let x = startX + CGFloat(i) * segmentWidth
            let y = rect.midY - (dotDiameter / 2)
            path.addEllipse(in: CGRect(x: x, y: y, width: dotDiameter, height: dotDiameter))
        }
        return path
    }
}

// MARK: - Category View Variants
private struct UnderlineCategoryView: View {
    let category: Category
    let selectedLanguage: String
    let selectedCategoryId: UUID?
    let style: String
    var underlineNamespace: Namespace.ID

    var body: some View {
        VStack(spacing: 0) {
            Text(category.name
                .replacingOccurrences(of: "and", with: "&")
                .uppercased()
            )
            .padding(.horizontal, 10)
            .padding(.top, 15)
            .foregroundColor(category.id == selectedCategoryId
                ? getColor(forKey: "buttonColor", defaultColor: .black)
                : getColor(forKey: "categoryTextColor", defaultColor: .gray))
            .appFont(size: 12, weight: .medium)

            Spacer().frame(height: 17)

            if category.id == selectedCategoryId {
                Rectangle()
                    .fill(getColor(forKey: "buttonColor", defaultColor: .black))
                    .frame(height: 3)
                    .matchedGeometryEffect(id: "underline", in: underlineNamespace)
            } else {
                Spacer().frame(height: 3)
            }
        }
    }
}

private struct DottedUnderlineCategoryView: View {
    let category: Category
    let selectedLanguage: String
    let selectedCategoryId: UUID?
    let style: String
    var underlineNamespace: Namespace.ID

    var body: some View {
        VStack(spacing: 0) {
            Text(category.name
                .replacingOccurrences(of: "and", with: "&")
                .uppercased()
            )
            .padding(.horizontal, 10)
            .padding(.top, 5)
            .foregroundColor(category.id == selectedCategoryId
                ? getColor(forKey: "selectedCategoryTextColor", defaultColor: .black)
                : getColor(forKey: "categoryTextColor", defaultColor: .gray))
            .appFont(size: 12, weight: .medium)

            Spacer().frame(height: 8)

            if category.id == selectedCategoryId {
                DottedLine(dotDiameter: 4, spacing: 3)
                    .fill(getColor(forKey: "selectedCategoryTextColor", defaultColor: .black))
                    .frame(height: 4)
                    .matchedGeometryEffect(id: "dottedUnderline", in: underlineNamespace)
            } else {
                Spacer().frame(height: 3)
            }
        }
    }
}

private struct BackgroundCapsuleCategoryView: View {
    let category: Category
    let selectedLanguage: String
    let selectedCategoryId: UUID?

    var body: some View {
        Text(category.name
            .replacingOccurrences(of: "and", with: "&")
            .uppercased()
        )
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .foregroundColor(category.id == selectedCategoryId
            ? getColor(forKey: "selectedCategoryTextColor", defaultColor: .black)
            : getColor(forKey: "categoryTextColor", defaultColor: .gray))
        .background(category.id == selectedCategoryId
            ? getColor(forKey: "buttonColor", defaultColor: .black)
            : Color.clear)
        .cornerRadius(16)
        .appFont(size: 12, weight: .medium)
    }
}

// MARK: - Preference Key & Reader
struct WidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct WidthReader: View {
    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .preference(key: WidthKey.self, value: proxy.size.width)
        }
    }
}

struct OrderStatusView: View {
    var orderStatus: String
    var orderDate: String
    var productImages: [String]
    var orderAgainAction: () -> Void
    var detailsAction: () -> Void
    var pickup: String
    @Binding var selectedOrder: Order?
    @Binding var showOrderView: Bool
    let pastOrder: Order
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        VStack(alignment: .center, spacing: 5) {
            Text(displayedDate)
                .appFont(size: 16, weight: .semibold)
                .fontWeight(.bold)
                .foregroundColor(
                    colorScheme == .dark
                    ? .white
                    : shopId == "23"
                        ? getColor(forKey: "buttonColor", defaultColor: .black)
                        : .primary
                )
            
            Text("#\(pastOrder.orderId)")
                .foregroundColor(
                    colorScheme == .dark
                    ? .white
                    : shopId == "23"
                        ? getColor(forKey: "buttonColor", defaultColor: .black)
                        : .primary
                )
                .appFont(size: 16, weight: .semibold)
            
            Button(action: detailsAction) {
                Text("Track")
                    .appFont(size: 14, weight: .semibold)
                    .foregroundColor(.white)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 16)
                    .background(getColor(forKey: "buttonColor", defaultColor: .black))
                    .cornerRadius(8)
            }
            .padding(.top, 5)
        }
        .padding(.vertical, 15)
        .padding(.horizontal, 15)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(
            colorScheme == .dark
            ? Color.white.opacity(0.06)
            : Color.gray.opacity(0.06)
        )
        .cornerRadius(12)
    }
    
    private var displayedDate: String {
        let inputFormatter = DateFormatter()
        inputFormatter.dateFormat = "M/d/yyyy h:mm:ss a"
        inputFormatter.locale = Locale(identifier: "en_US_POSIX")
        
        guard let parsedDate = inputFormatter.date(from: orderDate) else {
            return orderDate
        }
        
        let now = Date()
        let diffInSeconds = parsedDate.timeIntervalSince(now)
        
        if diffInSeconds > 0, diffInSeconds < 3600 {
            let diffInMinutes = diffInSeconds / 60
            let increments = ceil(diffInMinutes / 5)
            let nextMultipleOf5 = Int(increments * 5)
            return pickup == "1"
                ? "Collection within \(nextMultipleOf5) min"
                : "Delivery within \(nextMultipleOf5) min"
        }
        
        let calendar = Calendar.current
        
        if calendar.isDate(parsedDate, inSameDayAs: now) {
            return pickup == "1"
                ? "Collection today at \(formatTime(parsedDate))"
                : "Delivery today at \(formatTime(parsedDate))"
        }
        
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
           calendar.isDate(parsedDate, inSameDayAs: tomorrow) {
            return pickup == "1"
                ? "Collection tomorrow at \(formatTime(parsedDate))"
                : "Delivery tomorrow at \(formatTime(parsedDate))"
        }
        
        let outputFormatter = DateFormatter()
        outputFormatter.dateFormat = "EEE dd/MM 'at' HH:mm"
        return outputFormatter.string(from: parsedDate)
    }
    
    private func formatTime(_ date: Date) -> String {
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"
        return timeFormatter.string(from: date)
    }
}

struct CustomSpinner: View {
    @State private var isAnimating: Bool = false
    
    var body: some View {
        Circle()
            .trim(from: 0, to: 0.7)
            .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .frame(width: 18, height: 18)
            .rotationEffect(Angle(degrees: isAnimating ? 360 : 0))
            .animation(
                .linear(duration: 1.0)
                    .repeatForever(autoreverses: false),
                value: isAnimating
            )
            .onAppear {
                isAnimating = true
            }
    }
}
