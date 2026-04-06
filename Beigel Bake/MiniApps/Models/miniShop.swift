import SwiftUI
import Kingfisher

struct miniShop: View {
    @State private var selectedCategory = "All"
    @State private var scrollTarget = "All"
    @State private var isSticky = false
    @StateObject private var model = MiniProductsModel()
    @State private var showFontPanel = false
    @State private var showColorPanel = false
    @State private var showCategoryPanel = false
    @State private var selectedProduct: Product? = nil
    @State private var showProductSheet = false
    @State private var showProductViewPanel = false
    @State private var sheetData: ProductSheetData? = nil
    
    var body: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .top) {
                ScrollView {
                    VStack(spacing: 0) {
                        miniHeader()
                            .padding(.top, -60)

                        // Inline CategoryBar with offset tracking
                        CategoryBarView(
                            model: model,
                            selectedCategory: $selectedCategory,
                            onCategoryTapped: { tapped in
                                scrollTarget = tapped
                            },
                            onEditTapped: {
                                withAnimation { showCategoryPanel.toggle() }
                            },
                            onAddProductTapped: {
                                let newProduct = Product(
                                    id: -1,
                                    name: "",
                                    description: "",
                                    price: 0.0,
                                    imageURL: "",
                                    status: 1,
                                    category: selectedCategory
                                )
                              
                                let height = calculateMiniDynamicHeight(for: newProduct)
                                sheetData = ProductSheetData(product: newProduct, height: height)
                            }
                        )
                        .background(
                            GeometryReader { geo in
                                Color.clear
                                    .preference(
                                        key: CategoryBarTopOffsetKey.self,
                                        value: geo.frame(in: .named("scroll")).minY
                                    )
                            }
                        )

                        miniProduct(
                            model: model,
                            selectedCategory: $selectedCategory,
                            showProductViewPanel: $showProductViewPanel
                        ) { product in
                            selectedProduct = product
                            showProductSheet = true
                        }

                        Spacer().frame(height: 100) // Extra bottom space
                    }
                }
                .coordinateSpace(name: "scroll")
                .onPreferenceChange(CategoryBarTopOffsetKey.self) { value in
                    
                    isSticky = value <= 0
                }
                .onPreferenceChange(VisibleCategoryKey.self) { values in
                                        if let closest = values.min(by: { abs($0.value) < abs($1.value) }) {
                                            if selectedCategory != closest.key {
                                                selectedCategory = closest.key
                                            }
                                        }
                                    }
                

                if isSticky {
                    CategoryBarView(
                        model: model,
                        selectedCategory: $selectedCategory,
                        onCategoryTapped: { tapped in
                            scrollTarget = tapped
                        },
                        onEditTapped: {
                            withAnimation { showCategoryPanel.toggle() }
                        },
                        onAddProductTapped: {
                            let newProduct = Product(
                                id: -1,
                                name: "",
                                description: "",
                                price: 0.0,
                                imageURL: "",
                                status: 1,
                                category: selectedCategory
                            )
                            let height = calculateMiniDynamicHeight(for: newProduct)
                            sheetData = ProductSheetData(product: newProduct, height: height)
                        }
                    )
                    .background(Color.white)
                  //  .shadow(radius: 1)
                    .transition(.opacity)
                    .zIndex(1)
                }

                // Panels
                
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
                        .applyDynamicDetents(.customHeight(700))
                       
                }
            }
            .onChange(of: scrollTarget) { target in
                withAnimation {
                    proxy.scrollTo(target, anchor: .top)
                }
            }
        }
        .onAppear {
            model.load()
        }
    }
}





