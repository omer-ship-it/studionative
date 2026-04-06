
import SwiftUI
import Kingfisher

struct CategoryBarView: View {
    @ObservedObject var model: MiniProductsModel
    @Binding var selectedCategory: String
    let onCategoryTapped: (String) -> Void
    let onEditTapped: () -> Void
    let onAddProductTapped: () -> Void
    @AppStorage("categoryStyle") private var styleRaw: String = CategoryStyle.fill.rawValue

    private var categoryStyle: CategoryStyle {
        CategoryStyle(rawValue: styleRaw) ?? .fill
    }

    @State private var categories: [String] = []


    @AppStorage("textColor") private var textColorHex: String = Color.primary.hexString
    @AppStorage("highlightTextColor") private var highlightColorHex: String = Color.blue.hexString

    private var textColor: Color { Color(hex: textColorHex) }
    private var highlightColor: Color { Color(hex: highlightColorHex) }

   

    private var font: (Font.TextStyle) -> Font = { style in
        let fontName = UserDefaults.standard.string(forKey: "font") ?? ""
        let size = UIFont.preferredFont(forTextStyle: style.toUIFontTextStyle()).pointSize
        switch fontName {
        case "IndieFlower": return .custom("IndieFlower", size: size)
        case "Kalam": return .custom("Kalam-Regular", size: size)
        case "Oswald": return .custom("Oswald", size: size)
        default: return .system(size: size)
        }
    }

    init(
        model: MiniProductsModel,
        selectedCategory: Binding<String>,
        onCategoryTapped: @escaping (String) -> Void,
        onEditTapped: @escaping () -> Void,
        onAddProductTapped: @escaping () -> Void
    ) {
        self.model = model
        self._selectedCategory = selectedCategory
        self.onCategoryTapped = onCategoryTapped
        self.onEditTapped = onEditTapped
        self.onAddProductTapped = onAddProductTapped
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    // Plus button
                    Button {
                        onAddProductTapped()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.primary)
                    }

                    // Edit button
                    Button {
                        onEditTapped()
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(.primary)
                    }

                    // Category chips
                    ForEach(categories, id: \.self) { category in
                        let isSelected = selectedCategory == category
                        VStack(spacing: 4) {
                            Text(category)
                                .font(font(.subheadline))
                                .foregroundColor(
                                    categoryStyle == .fill && isSelected ? .white :
                                    isSelected ? highlightColor : textColor
                                )
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    categoryStyle == .fill && isSelected ? highlightColor : Color.clear
                                )
                                .clipShape(Capsule())

                            Group {
                                if categoryStyle == .underline {
                                    Rectangle()
                                        .fill(isSelected ? highlightColor : .clear)
                                        .frame(height: 2)
                                } else if categoryStyle == .dottedUnderline {
                                    Canvas { context, size in
                                        let spacing: CGFloat = 8
                                        let dotSize: CGFloat = 4
                                        let dotCount = Int(size.width / spacing)
                                        let startX = (size.width - CGFloat(dotCount - 1) * spacing) / 2
                                        for i in 0..<dotCount {
                                            let x = startX + CGFloat(i) * spacing
                                            let dot = CGRect(x: x, y: 0, width: dotSize, height: dotSize)
                                            let color = isSelected ? highlightColor : .clear
                                            context.fill(Path(ellipseIn: dot), with: .color(color))
                                        }
                                    }
                                    .frame(height: 6)
                                } else {
                                    Color.clear.frame(height: 6)
                                }
                            }
                        }
                        .id(category)
                        .onTapGesture {
                            withAnimation {
                                selectedCategory = category
                                onCategoryTapped(category)
                                scrollProxy.scrollTo(category, anchor: .center)
                            }
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.leading, 15)
                .padding(.top, 8)
                .onChange(of: selectedCategory) { category in
                        withAnimation {
                            scrollProxy.scrollTo(category, anchor: .center)
                        }
                    }
            }
            
            .onReceive(model.$products) { products in
                let new = Set(
                    products
                        .map { $0.category.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                ).sorted()

                if categories != new {
                    categories = new
                    if let first = new.first, selectedCategory == "All" || !categories.contains(selectedCategory) {
                        selectedCategory = first
                        onCategoryTapped(first)
                    }
                }
            }
        }
    }
}

struct miniProduct: View {
    @ObservedObject var model: MiniProductsModel
    @Binding var selectedCategory: String
    @Binding var showProductViewPanel: Bool
    let onProductTapped: (Product) -> Void
    @State private var sheetData: ProductSheetData? = nil
    @AppStorage("font") private var fontName: String = getFont()
    @AppStorage("productViewStyle") private var styleRaw: String = ProductViewStyle.list.rawValue

    private var productViewStyle: ProductViewStyle {
        ProductViewStyle(rawValue: styleRaw) ?? .list
    }

    @State private var draggingItemID: Int?

    private var font: (Font.TextStyle) -> Font {
        { style in
            let size = UIFont.preferredFont(forTextStyle: style.toUIFontTextStyle()).pointSize
            switch fontName {
            case "IndieFlower": return .custom("IndieFlower", size: size)
            case "Kalam": return .custom("Kalam-Regular", size: size)
            case "Oswald": return .custom("Oswald", size: size)
            default: return .system(size: size)
            }
        }
    }

    @AppStorage("textColor") private var textColorHex: String = Color.primary.hexString
    @AppStorage("secondaryTextColor") private var secondaryTextColorHex: String = Color.gray.hexString
    @AppStorage("highlightTextColor") private var highlightColorHex: String = Color.blue.hexString

    @State private var textColor: Color = getColor(forKey: "textColor", defaultColor: .primary)
    @State private var secondaryColor: Color = getColor(forKey: "secondaryTextColor", defaultColor: .gray)
    @State private var highlightColor: Color = getColor(forKey: "highlightTextColor", defaultColor: .blue)
    @State private var dynamicHeight: CGFloat = 400
    private var fontSize: CGFloat { 16 }

    private var groupedProducts: [String: [Product]] {
        Dictionary(grouping: model.products, by: { $0.category })
            .sorted { $0.key < $1.key }
            .reduce(into: [String: [Product]]()) { $0[$1.key] = $1.value }
    }
    
    @State private var selectedProduct: Product? = nil
    @State private var showProductSheet: Bool = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 16) {
                switch productViewStyle {
                case .list, .listNoImage:
                    ForEach(groupedProducts.keys.sorted(), id: \.self) { category in
                        VStack(alignment: .leading, spacing: 8) {
                            GeometryReader { geo in
                                let offset = geo.frame(in: .named("scroll")).minY
                                Color.clear
                                    .preference(key: VisibleCategoryKey.self, value: [category: offset])
                            }
                            .frame(height: 0)
                            
                            Text(category.uppercased())
                                .font(font(.title3).weight(.semibold))
                                .foregroundColor(textColor)
                                .padding(.bottom, 20)
                                .id(category)
                            
                            ForEach(groupedProducts[category] ?? []) { product in
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(product.name)
                                            .font(font(.body).weight(.bold))
                                            .foregroundColor(textColor)
                                        
                                        Text(product.description)
                                            .font(font(.subheadline))
                                            .foregroundColor(secondaryColor)
                                        
                                        Text("£\(product.price, specifier: "%.2f")")
                                            .font(font(.body))
                                            .foregroundColor(highlightColor)
                                    }
                                    
                                    Spacer()
                                    
                                    if productViewStyle == .list {
                                        Group {
                                            if let image = product.updatedImage {
                                                Image(uiImage: image)
                                                    .resizable()
                                            } else {
                                                KFImage(URL(string: product.imageURL))
                                                    .resizable()
                                            }
                                        }
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 100, height: 100)
                                        .cornerRadius(10)
                                        .clipped()
                                    }
                                }
                                .onTapGesture {
                                    let height = calculateMiniDynamicHeight(for: product)
                                    sheetData = ProductSheetData(product: product, height: height)
                                }
                                .onDrag {
                                    self.draggingItemID = product.id
                                    return NSItemProvider(object: "\(product.id)" as NSString)
                                }
                                .onDrop(of: [.text], delegate: GridDropDelegate(
                                    current: product,
                                    items: $model.products,
                                    draggingItemID: $draggingItemID,
                                    model: model
                                ))
                            }
                        }
                        .padding(.vertical, 8)
                    }
                    
                case .grid2:
                    let columns = Array(repeating: GridItem(.flexible()), count: 2)
                    
                    VStack(spacing: 32) {
                        ForEach(groupedProducts.keys.sorted(), id: \.self) { category in
                            VStack(spacing: 12) {
                                GeometryReader { geo in
                                    let offset = geo.frame(in: .named("scroll")).minY
                                    Color.clear
                                        .preference(key: VisibleCategoryKey.self, value: [category: offset])
                                }
                                .frame(height: 0)
                                
                                Text(category.uppercased())
                                    .font(font(.title3).weight(.semibold))
                                    .foregroundColor(textColor)
                                    .frame(maxWidth: .infinity)
                                    .multilineTextAlignment(.center)
                                
                                LazyVGrid(columns: columns, spacing: 16) {
                                    ForEach(groupedProducts[category] ?? []) { product in
                                        GeometryReader { geo in
                                            let cellWidth = geo.size.width
                                            
                                            VStack(spacing: 6) {
                                                Group {
                                                    if let image = product.updatedImage {
                                                        Image(uiImage: image)
                                                            .resizable()
                                                    } else {
                                                        KFImage(URL(string: product.imageURL))
                                                            .resizable()
                                                    }
                                                }
                                                .scaledToFit()
                                                .frame(width: cellWidth, height: 140)
                                                .clipped()
                                                
                                                Text(product.name)
                                                    .font(font(.body).weight(.semibold))
                                                    .foregroundColor(textColor)
                                                    .multilineTextAlignment(.center)
                                                
                                                Text("£\(product.price, specifier: "%.2f")")
                                                    .font(font(.subheadline))
                                                    .foregroundColor(highlightColor)
                                            }
                                            .frame(width: cellWidth)
                                            .onTapGesture {
                                                let height = calculateMiniDynamicHeight(for: product)
                                                sheetData = ProductSheetData(product: product, height: height)
                                            }
                                            .onDrag {
                                                self.draggingItemID = product.id
                                                return NSItemProvider(object: "\(product.id)" as NSString)
                                            }
                                            .onDrop(of: [.text], delegate: GridDropDelegate(
                                                current: product,
                                                items: $model.products,
                                                draggingItemID: $draggingItemID,
                                                model: model
                                            ))
                                        }
                                        .frame(height: 200)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding()
            .id(textColorHex + secondaryTextColorHex + highlightColorHex)

            Button(action: {
                withAnimation {
                    showProductViewPanel.toggle()
                }
            }) {
                Image(systemName: "slider.horizontal.3")
                    .padding(10)
                    .background(Color(.systemBackground).opacity(0.9))
                    .clipShape(Circle())
                    .foregroundColor(.primary)
            }
            .padding()
        }
        .sheet(item: $sheetData) { data in
            if let index = model.products.firstIndex(where: { $0.id == data.product.id }) {
                MiniProductSheet(product: $model.products[index])
                    .environmentObject(model)
                    .applyDynamicDetents(.customHeight(data.height))
            } else {
                // Provide a constant binding for new products
                MiniProductSheet(product: .constant(data.product))
                    .environmentObject(model)
                    .applyDynamicDetents(.customHeight(data.height))
                   
            }
        }
        .onChange(of: textColorHex) { textColor = Color(hex: $0) }
        .onChange(of: secondaryTextColorHex) { secondaryColor = Color(hex: $0) }
        .onChange(of: highlightColorHex) { highlightColor = Color(hex: $0) }
    }
}

struct miniProductRow: View {
    let product: Product
    let showImage: Bool
    let fontSize: CGFloat
    let textColor: Color
    let secondaryColor: Color
    let highlightColor: Color

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(product.name)
                    .appFont(size: fontSize, weight: .bold)
                    .foregroundColor(textColor)

                Text(product.description)
                    .appFont(size: fontSize - 2, weight: .regular)
                    .foregroundColor(secondaryColor)

                Text("£\(product.price, specifier: "%.2f")")
                    .appFont(size: fontSize, weight: .medium)
                    .foregroundColor(highlightColor)
            }

            Spacer()

            if showImage {
                KFImage(URL(string: product.imageURL))
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 100, height: 100)
                    .cornerRadius(10)
                    .clipped()
            }
        }
    }
}


struct MiniProductSheet: View {
    @Environment(\.presentationMode) var presentationMode
    @Binding var product: Product
    @EnvironmentObject var miniProductsModel: MiniProductsModel

    @State private var amount = 1
    @State private var total: Double = 0
    @State private var selectedImage: UIImage? = nil
    @State private var showImagePicker = false

    @State private var editableName: String
    @State private var editablePrice: String
    @State private var editableDescription: String
    @State private var descriptionHeight: CGFloat = 24

    private let buttonColor = getColor(forKey: "buttonColor", defaultColor: .black)
    private let buttonTextColor = getColor(forKey: "buttonTextColor", defaultColor: .white)

    @State private var selectedCategory: String = ""
    @State private var newCategoryName = ""
    @State private var showAddCategorySheet = false
    @State private var hasUnsavedChanges = false
    
    @State private var showNameError = false
    @State private var showPriceError = false
    @State private var showCategoryError = false
    
    private var isNewProduct: Bool {
        product.id == -1
    }

    @State private var localCategories: [String] = []


    init(product: Binding<Product>) {
        self._product = product
        _editableName = State(initialValue: product.wrappedValue.name)
        _editablePrice = State(initialValue: product.wrappedValue.price == 0 ? "" : String(format: "%.2f", product.wrappedValue.price))
        _editableDescription = State(initialValue: product.wrappedValue.description)
        _selectedCategory = State(initialValue: product.wrappedValue.category)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        productImage
                        productForm
                        Spacer(minLength: 60) // For bottom spacing
                    }
                }
                bottomBar
            }

            Button(action: {
                saveChanges()
                presentationMode.wrappedValue.dismiss()
            }) {
                Image(systemName: "xmark")
                    .padding(10)
                    .background(Color(.systemGray5))
                    .clipShape(Circle())
            }
            .padding([.top, .trailing], 16)
        }
        .onAppear {

            updateTotal()
            localCategories = Array(Set(miniProductsModel.products.map {
                    $0.category.trimmingCharacters(in: .whitespacesAndNewlines)
                }).filter { !$0.isEmpty }).sorted()
        }
        .sheet(isPresented: $showAddCategorySheet) {
            VStack {
                VStack(spacing: 20) {
                    Text("Add New Category")
                        .font(.headline)

                    TextField("Category name", text: $newCategoryName)
                        .padding(.horizontal, 16)
                        .frame(height: 50)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                        )
                        .padding(.horizontal)
                }
                .padding(.top, 40)

                Spacer()

                Button(action: {
                    let trimmed = newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    if !localCategories.contains(trimmed) {
                        localCategories.append(trimmed)
                        localCategories.sort()
                    }
                    selectedCategory = trimmed
                    product.category = trimmed
                    newCategoryName = ""
                    showAddCategorySheet = false
                }) {
                    Text("Add Category")
                        .font(.system(size: 18, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 55)
                        .foregroundColor(.white)
                        .background(Color.accentColor)
                        .cornerRadius(12)
                        .padding(.horizontal)
                }
                .padding(.bottom, 20)
            }
            .presentationDetents([.height(250)])
            .presentationDragIndicator(.visible) // optional
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker { selectedImage = $0 }
        }
        .onChange(of: amount) { _ in updateTotal(); saveChanges() }
        .onChange(of: editableName) { _ in hasUnsavedChanges = true }
        .onChange(of: editablePrice) { _ in hasUnsavedChanges = true }
        .onChange(of: editableDescription) { _ in hasUnsavedChanges = true }
        .onChange(of: selectedCategory) { _ in hasUnsavedChanges = true }
    }

    private func deleteProduct() {
        miniProductsModel.deleteProductRemotely(productId: product.id) { success in
           
        }
        if let index = miniProductsModel.products.firstIndex(where: { $0.id == product.id }) {
            miniProductsModel.products.remove(at: index)
        }
        presentationMode.wrappedValue.dismiss()
    }
    
    private var productImage: some View {
        Group {
            if let image = selectedImage {
                Image(uiImage: image).resizable().scaledToFit()
            } else if let url = URL(string: product.imageURL), !product.imageURL.isEmpty {
                KFImage(url).resizable().scaledToFit()
            } else {
                ZStack {
                    Color(.systemGray5)
                    Text("Tap to add image").foregroundColor(.gray)
                }
            }
        }
        .frame(height: 300).frame(maxWidth: .infinity)
        .clipped()
        .onTapGesture { showImagePicker = true }
    }

    private var productForm: some View {
        
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                TextField("Enter product name", text: $editableName)
                    .appFont(size: 22, weight: .bold)
                    .padding(8)
                //    .background(Color(.systemGray6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(showNameError ? Color.red : Color.clear, lineWidth: 1)
                    )
                if !isNewProduct {
                    Button(action: {
                        deleteProduct()
                    }) {
                        Image(systemName: "trash")
                            .foregroundColor(.primary)
                            .padding(.leading, 8)
                    }
                }
            }

            TextField("£0.00", text: $editablePrice)
                .keyboardType(.decimalPad)
                .appFont(size: 18, weight: .semibold)
                .padding(8)
               // .background(Color(.systemGray6))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(showPriceError ? Color.red : Color.clear, lineWidth: 1)
                )

            VStack(alignment: .leading) {
            
                Menu {
                    ForEach(localCategories, id: \.self) { category in
                        Button(category) {
                            selectedCategory = category
                            product.category = category
                        }
                    }
                    Button("+ Add category") {
                        selectedCategory = ""
                        showAddCategorySheet = true
                    }
                } label: {
                    HStack {
                        Text(selectedCategory.isEmpty ? "Select Category" : selectedCategory)
                        Spacer()
                        Image(systemName: "chevron.down")
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(showCategoryError ? Color.red : Color.clear, lineWidth: 1)
                    )
                }
                .onChange(of: selectedCategory) { value in
                    if value == "+add" {
                        selectedCategory = ""
                        showAddCategorySheet = true
                    } else {
                        product.category = value
                    }
                }
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $editableDescription)
                    .appFont(size: 16, weight: .semibold)
                    .frame(minHeight: descriptionHeight)
                    .onChange(of: editableDescription) { _ in recalculateHeight() }

                if editableDescription.isEmpty {
                    Text("Enter description...")
                        .foregroundColor(.gray)
                        .padding(.top, 8)
                        .padding(.leading, 6)
                        .appFont(size: 16, weight: .semibold)
                }
            }
            .onAppear { recalculateHeight() }
        }
        .padding()
    }

    private func recalculateHeight() {
        let text = editableDescription.isEmpty ? " " : editableDescription
        let width = UIScreen.main.bounds.width - 30
        let font = UIFont.systemFont(ofSize: 16)
        let boundingRect = text.boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font],
            context: nil
        )
        descriptionHeight = max(24, ceil(boundingRect.height) + 16)
    }

    private var bottomBar: some View {
       
        Group {
        if isNewProduct {
            Button("Add Product") {
                // Reset error flags
                showNameError = false
                showPriceError = false
                showCategoryError = false

                // Trim and parse inputs
                let trimmedName = editableName.trimmingCharacters(in: .whitespacesAndNewlines)
                let trimmedCategory = selectedCategory.trimmingCharacters(in: .whitespacesAndNewlines)
                let trimmedPrice = editablePrice.trimmingCharacters(in: .whitespacesAndNewlines)
                let priceValue = Double(trimmedPrice.replacingOccurrences(of: ",", with: "."))

                if !miniProductsModel.products.contains(where: { $0.id == product.id }) {
                    if let image = selectedImage {
                        product.updatedImage = image // ✅ Set before appending
                    }
                    miniProductsModel.products.append(product)
                }
                var hasError = false

                if trimmedName.isEmpty {
                    showNameError = true
                    hasError = true
                }

                if trimmedPrice.isEmpty || priceValue == nil || priceValue! <= 0 {
                    showPriceError = true
                    hasError = true
                }

                if trimmedCategory.isEmpty || trimmedCategory == "+ Add category" {
                    showCategoryError = true
                    hasError = true
                }

                // ⛔️ Abort if any error
                guard !hasError else { return }
                
                // ✅ Only proceed if all valid
                product.name = trimmedName
                product.description = editableDescription
                product.price = priceValue!
                product.category = trimmedCategory
                product.amount = amount
                product.lastUpdated = Date()
                
                product.id = -1
                if let image = selectedImage {
                    product.updatedImage = image
                }
               
                if !miniProductsModel.products.contains(where: { $0.id == product.id }) {
                    miniProductsModel.products.append(product)
                }
                
              
                
                func sendToServer(with imageURL: String) {
                    // Immediately update the original product before async call
                    product.imageURL = imageURL
                    product.id = -1 // ensure it's treated as new
                    product.updatedImage = selectedImage // 👈 preserve image
                    presentationMode.wrappedValue.dismiss() // 👈 dismiss immediately

                    // Send to server in background
                    miniProductsModel.addProductRemotely(product) { newId in
                        if let newId = newId {
                            DispatchQueue.main.async {
                                if let index = miniProductsModel.products.firstIndex(where: { $0.id == product.id }) {
                                    miniProductsModel.products[index].id = newId
                                }
                            }
                        }

                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            miniProductsModel.load()
                        }
                    }
                }
                presentationMode.wrappedValue.dismiss()
                if let image = selectedImage {
                    let filename = "product_\(UUID().uuidString.prefix(8))"
                    saveImageToServer(image: image, imageName: filename) { result in
                        if case .success(let savedName) = result {
                            let newURL = "https://minitel.co.uk/images/uploads/\(savedName).png"
                            sendToServer(with: newURL)
                        }
                    }
                } else {
                    sendToServer(with: product.imageURL)
                }
            }
            .appFont(size: 18, weight: .bold)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(buttonColor)
            .foregroundColor(buttonTextColor)
            .cornerRadius(10)
            .padding()

        }
        else if hasUnsavedChanges {
                Button("Save Changes") {
                    product.name = editableName
                    product.description = editableDescription
                    product.price = Double(editablePrice.replacingOccurrences(of: ",", with: ".")) ?? 0
                    product.category = selectedCategory
                    product.amount = amount
                    product.lastUpdated = Date()

                    miniProductsModel.addProductRemotely(product) { newId in
                        if let newId = newId {
                            product.id = newId
                        }
                        presentationMode.wrappedValue.dismiss()
                        if let index = miniProductsModel.products.firstIndex(where: { $0.id == product.id }) {
                            miniProductsModel.products[index] = product
                        }
                        hasUnsavedChanges = false
                        presentationMode.wrappedValue.dismiss()
                    }
                }
                .appFont(size: 18, weight: .bold)
                .frame(maxWidth: .infinity, minHeight: 55)
                .foregroundColor(buttonTextColor)
                .background(buttonColor)
                .cornerRadius(10)
                .padding()

            } else {
                HStack {
                    quantityStepper
                    Button(action: {
                        saveChanges()
                        presentationMode.wrappedValue.dismiss()
                    }) {
                        HStack {
                            Text("Add to basket")
                            Spacer()
                            Text("£\(String(format: "%.2f", total))")
                        }
                        .appFont(size: 16, weight: .bold)
                        .padding(.horizontal)
                        .frame(height: 60)
                        .foregroundColor(buttonTextColor)
                        .background(buttonColor)
                        .cornerRadius(10)
                    }
                }
                .padding()
            }
        }
    }

    private var quantityStepper: some View {
        HStack {
            Button { if amount > 1 { amount -= 1 } } label: {
                Circle().fill(Color.white).frame(width: 30, height: 30)
                    .overlay(Image(systemName: "minus").foregroundColor(.black))
            }

            Text("\(amount)")
                .appFont(size: 16, weight: .medium)
                .frame(minWidth: 36)
                .padding(.horizontal)

            Button { amount += 1 } label: {
                Circle().fill(Color.white).frame(width: 30, height: 30)
                    .overlay(Image(systemName: "plus").foregroundColor(.black))
            }
        }
        .padding()
        .background(Color(UIColor.systemGray6))
        .cornerRadius(10)
        .frame(width: 135)
    }

    private func updateTotal() {
        let price = Double(editablePrice.replacingOccurrences(of: ",", with: ".")) ?? 0
        total = price * Double(amount)
    }

    private func saveChanges() {
        if let image = selectedImage {
            let filename = "product_\(UUID().uuidString.prefix(8))"
            saveImageToServer(image: image, imageName: filename) { result in
                if case .success(let savedName) = result {
                    let url = "https://minitel.co.uk/images/uploads/\(savedName).png"
                    commit(imageURL: url)
                    presentationMode.wrappedValue.dismiss()
                }
            }
        } else {
            commit(imageURL: product.imageURL)
            presentationMode.wrappedValue.dismiss()
        }
    }

    private func commit(imageURL: String) {
        product.name = editableName
        product.description = editableDescription
        product.price = Double(editablePrice.replacingOccurrences(of: ",", with: ".")) ?? 0
        product.category = selectedCategory
        product.imageURL = imageURL
        product.amount = amount
        product.lastUpdated = Date()

        if let index = miniProductsModel.products.firstIndex(where: { $0.id == product.id }) {
            miniProductsModel.products[index] = product
        } else {
         //   miniProductsModel.products.append(product)
        }
    }
}



class MiniProductsModel: ObservableObject {
    @Published var products: [Product] = []
    let shopId = UserDefaults.standard.integer(forKey: "shopId")
    
    func deleteProductRemotely(productId: Int, completion: @escaping (Bool) -> Void) {
        let urlString = "https://minitel.co.uk/https/request?command=deleteProduct&id=\(productId)"
        guard let url = URL(string: urlString) else {
            completion(false)
            return
        }

        URLSession.shared.dataTask(with: url) { data, response, error in
            DispatchQueue.main.async {
                if let data = data, let responseStr = String(data: data, encoding: .utf8), responseStr.contains("OK") {
                    self.products.removeAll { $0.id == productId }
                    completion(true)
                } else {
                    completion(false)
                }
            }
        }.resume()
    }
    func addProductRemotely(_ product: Product, completion: @escaping (Int?) -> Void) {
      
        let name = product.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let desc = product.description.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let price = String(format: "%.2f", product.price)
        let image = product.imageURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let category = product.category.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

        // ✅ Use ID only if product already has one
        let idPart = product.id > 0 ? "&id=\(product.id)" : ""


        let urlString = "https://minitel.co.uk/https/request?command=updateProduct&id=\(idPart)&name=\(name)&price=\(price)&desc=\(desc)&image=\(image)&category=\(category)&shop=\(shopId)"

        guard let url = URL(string: urlString) else {
            completion(nil)
            return
        }

        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data,
                  let response = String(data: data, encoding: .utf8),
                  let idStr = response.components(separatedBy: "|").dropFirst().first,
                  let id = Int(idStr) else {
                completion(nil)
                return
            }

            DispatchQueue.main.async {
                completion(id)
            }
        }.resume()
    }
    
    func updateSortOrderRemotely() {
        for (index, product) in products.enumerated() {
            let sort = index * 10
            let urlString = "https://minitel.co.uk/https/request?command=updateSort&id=\(product.id)&sort=\(sort)"
            guard let url = URL(string: urlString) else { continue }

            URLSession.shared.dataTask(with: url).resume()
        }
    }
    
    func load() {
        let storedOrderId = UserDefaults.standard.string(forKey: "oid") ?? ""
        let storedUserId = UserDefaults.standard.string(forKey: "cid") ?? ""
        let resolvedOrderId = storedOrderId.isEmpty ? "" : storedOrderId

        let urlString = "https://minitel.co.uk/https/request?command=getProducts&orderid=\(resolvedOrderId)&shop=\(shopId)&userid=\(storedUserId)&minitel="

        guard let url = URL(string: urlString) else { return }

        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data,
                  let responseString = String(data: data, encoding: .utf8) else { return }

            let productStrings = responseString.split(separator: "$").map(String.init)
            var fetched: [Product] = []

            for productString in productStrings {
                let components = productString.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
                if components.count >= 14 {
                    let id = Int(components[0]) ?? 0
                    let name = components[1]
                    let price = Double(components[2]) ?? 0
                    let description = components[3]
                    let imageURL = components[4]
                    let status = Int(components[5]) ?? 0
                    let category = components[11]
                    let amount = Int(components[8]) ?? 1
                    let popular = components[15]
                    let diet = components[16]
                    let maxAmount = Int(components[17]) ?? 0
                    let oneTime = Int(components[18]) ?? 0

                    var deliveryDiscount: Double? = nil
                    if components.count > 19 {
                        let jsonString = components[19].replacingOccurrences(of: "&quot;", with: "\"")
                        if let data = jsonString.data(using: .utf8),
                           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                           let discount = json["deliveryDiscount"] as? String,
                           let discountValue = Double(discount) {
                            deliveryDiscount = discountValue
                        }
                    }

                    let product = Product(
                        id: id,
                        name: name,
                        description: description,
                        price: price,
                        imageURL: imageURL,
                        status: status,
                        category: category,
                        options: [], // Add actual parsing later
                        amount: amount,
                        popular: popular,
                        diet: diet,
                        maxAmount: maxAmount,
                        oneTime: oneTime,
                        deliveryDiscount: deliveryDiscount
                    )

                    fetched.append(product)
                }
            }

            DispatchQueue.main.async {
                for fetchedProduct in fetched {
                    if let index = self.products.firstIndex(where: { $0.id == fetchedProduct.id }) {
                        self.products[index] = fetchedProduct
                    } else {
                        self.products.append(fetchedProduct)
                    }
                }
            }
        }.resume()
    }
}


struct GridDropDelegate: DropDelegate {
    let current: Product
    @Binding var items: [Product]
    @Binding var draggingItemID: Int?
    let model: MiniProductsModel  // <- Add this

    func dropEntered(info: DropInfo) {
        guard let draggingID = draggingItemID,
              let fromIndex = items.firstIndex(where: { $0.id == draggingID }),
              let toIndex = items.firstIndex(of: current),
              fromIndex != toIndex else { return }

        withAnimation {
            let draggedItem = items.remove(at: fromIndex)
            items.insert(draggedItem, at: toIndex)
        }

        model.updateSortOrderRemotely() // ✅ Call here
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingItemID = nil
        return true
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }
}

enum ProductViewStyle: String, CaseIterable {
    case list, listNoImage, grid2
}

struct VisibleCategoryKey: PreferenceKey {
    static var defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct CategoryBarTopOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = min(value, nextValue())
    }
}
