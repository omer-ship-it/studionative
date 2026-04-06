import SwiftUI
import CoreImage.CIFilterBuiltins

import SwiftUI

struct miniBase: View {
    @Binding var isPresented: Bool
    let onFinish: (MiniApp) -> Void

    @State private var showShareSheet = false
    @State private var showSettings = false
    @State private var showColorPanel = false
    @State private var showFontPanel = false
    @State private var showCategoryPanel = false
    @State private var showProductViewPanel = false
    @State private var isCustomizationLoaded = false
    @State private var showTextEditor = false
    @State private var backgroundColor: Color = .white
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack {
            Color.clear.ignoresSafeArea()

            // Base MINI content
            if isCustomizationLoaded {
                miniMe(showTextEditor: $showTextEditor)
                    .ignoresSafeArea(edges: .top)
                    .zIndex(0)
            } else {
                ProgressView("Loading your MINI...")
                    .onAppear {
                        appState.shopId = String(UserDefaults.standard.integer(forKey: "shopId"))
                        appState.shopId = "65"
                        appState.fetchAndSaveAssets { _ in
                            isCustomizationLoaded = true
                        }
                    }
                    .zIndex(0)
            }

            // Top control bar
            VStack {
                HStack {
                    Button {
                        isPresented = false
                    } label: {
                        Image(systemName: "chevron.left")
                            .foregroundColor(.primary)
                            .frame(width: 32, height: 32)
                            .background(Color(.systemGray5))
                            .clipShape(Circle())
                    }

                    Spacer()

                    HStack(spacing: 12) {
                        Button {
                            showSettings = true
                        } label: {
                            Image(systemName: "gearshape")
                                .foregroundColor(.primary)
                                .frame(width: 40, height: 40)
                                .background(Color(.systemGray5))
                                .clipShape(Circle())
                        }

                        Button {
                            showShareSheet = true
                        } label: {
                            Image(systemName: "arrowshape.turn.up.forward.fill")
                                .foregroundColor(.primary)
                                .frame(width: 40, height: 40)
                                .background(Color(.systemGray5))
                                .clipShape(Circle())
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                Spacer()
            }
            .zIndex(1)
            
            // Bottom panel
            VStack {
                Spacer()
                if !showTextEditor {
                    MiniAppPanels(
                        showColorPanel: $showColorPanel,
                        showFontPanel: $showFontPanel,
                        showCategoryPanel: $showCategoryPanel,
                        showProductViewPanel: $showProductViewPanel
                    )
                }
            }
            .zIndex(2)

            // ✅ Overlay miniCanvas while editing text
           
        }
        .navigationDestination(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showShareSheet) {
            let shopId = UserDefaults.standard.integer(forKey: "shopId")
            MiniAppShareView(shopId: shopId > 0 ? shopId : 49)
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
    }
}


struct SettingsView: View {
    @State private var enableOrders = true
    @State private var enablePayments = false
    @State private var enableDeliveries = false

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            List {
                Section {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Menu / Catalog")
                                .font(.headline)

                            Text("Create your shop menu or product catalog.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)

                            Text("Ready to be launched from an NFC stand or link.")
                                .font(.footnote)
                                .foregroundColor(.gray)
                        }

                        Spacer()

                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.primary)
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    Toggle(isOn: $enableOrders) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Orders")
                                .font(.headline)
                            Text("Let customers order through your MINI. Orders will appear in your dashboard and via email.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }

                    Toggle(isOn: $enablePayments) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Payments")
                                .font(.headline)

                            Text("Allow people to pay through your MINI. You’ll get a free Stripe account. Payments go directly to you, with a 2% Stripe fee.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }

                    Toggle(isOn: $enableDeliveries) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Deliveries")
                                .font(.headline)
                            Text("Connect Uber Direct to offer on-demand delivery within 2 miles of your shop.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .listStyle(PlainListStyle())
            .background(Color.white)
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MiniAppShareView: View {
    let shopId: Int
    @State private var showShareSheet = false
    @State private var showCopyToast = false

    private let context = CIContext()
    private let filter = CIFilter.qrCodeGenerator()

    var shareURL: String {
        "https://bricklanebeigel.co.uk/chilled"
    }

    var body: some View {
        VStack(spacing: 24) {
            Text("@CHILLED")
                .font(.title2.bold())

            if let qrImage = generateQRCode(from: shareURL) {
                Image(uiImage: qrImage)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(width: 220, height: 220)
                    .background(Color.white)
                    .cornerRadius(20)
                    .shadow(radius: 4)
            }

         

            HStack(spacing: 20) {
                Button {
                    UIPasteboard.general.string = shareURL
                    withAnimation {
                        showCopyToast = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        withAnimation {
                            showCopyToast = false
                        }
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "link")
                            .font(.system(size: 24))
                        Text("Copy Link")
                            .font(.caption)
                    }
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }

                Button {
                    showShareSheet = true
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 24))
                        Text("Share")
                            .font(.caption)
                    }
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }
                .sheet(isPresented: $showShareSheet) {
                    ShareSheet(activityItems: [URL(string: shareURL)!])
                }
            }
            .padding(.horizontal)
        }
        .padding(.top, 60)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white)
        .overlay(
            Group {
                if showCopyToast {
                    Text("MINI link copied. Share it with your friends.")
                        .font(.subheadline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial)
                        .cornerRadius(12)
                        .transition(.opacity)
                        .padding(.top, 50)
                }
            },
            alignment: .top
        )
    }

    private func generateQRCode(from string: String) -> UIImage? {
        let data = Data(string.utf8)
        filter.setValue(data, forKey: "inputMessage")

        if let outputImage = filter.outputImage {
            let transform = CGAffineTransform(scaleX: 10, y: 10)
            let scaledImage = outputImage.transformed(by: transform)

            if let cgimg = context.createCGImage(scaledImage, from: scaledImage.extent) {
                return UIImage(cgImage: cgimg)
            }
        }
        return nil
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}



struct MiniAppPanels: View {
    @Binding var showColorPanel: Bool
    @Binding var showFontPanel: Bool
    @Binding var showCategoryPanel: Bool
    @Binding var showProductViewPanel: Bool

    var body: some View {
        ZStack {
            // ✅ Bottom-floating base panel
            VStack {
                Spacer()
                HStack(spacing: 24) {
                    Button {
                        withAnimation {
                            showColorPanel.toggle()
                            showFontPanel = false
                        }
                    } label: {
                        Image(systemName: "paintpalette")
                            .font(.system(size: 20))
                    }

                    Button {
                        withAnimation {
                            showFontPanel.toggle()
                            showColorPanel = false
                        }
                    } label: {
                        Image(systemName: "textformat")
                            .font(.system(size: 20))
                    }
                }
                .buttonStyle(.plain)
                .tint(.primary)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .shadow(radius: 6)
                .padding(.bottom, 24)
            }

            // ✅ Floating panels
            if showColorPanel {
                PanelWrapper {
                    ColorPanel()
                } onTapOutside: {
                    withAnimation { showColorPanel = false }
                }
            }

            if showFontPanel {
                PanelWrapper {
                    FontPanel()
                } onTapOutside: {
                    withAnimation { showFontPanel = false }
                }
            }

            if showCategoryPanel {
                PanelWrapper {
                    CategoryStylePanel()
                } onTapOutside: {
                    withAnimation { showCategoryPanel = false }
                }
            }

            if showProductViewPanel {
                PanelWrapper {
                    ProductViewPanel()
                } onTapOutside: {
                    withAnimation { showProductViewPanel = false }
                }
            }
        }
    }

    struct ColorPanel: View {
        @AppStorage("backgroundColor") private var backgroundHex: String = Color.white.hexString
        @AppStorage("textColor") private var textHex: String = Color.black.hexString
        @AppStorage("highlightTextColor") private var highlightHex: String = Color.blue.hexString
        @AppStorage("buttonColor") private var buttonHex: String = Color.blue.hexString

        var body: some View {
            HStack(spacing: 20) {
                colorPicker(label: "BG", color: Binding(get: { Color(hex: backgroundHex) }, set: { backgroundHex = $0.hexString }))
                colorPicker(label: "Text", color: Binding(get: { Color(hex: textHex) }, set: { textHex = $0.hexString }))
                colorPicker(label: "Highlight", color: Binding(get: { Color(hex: highlightHex) }, set: { highlightHex = $0.hexString }))
                colorPicker(label: "Button", color: Binding(get: { Color(hex: buttonHex) }, set: { buttonHex = $0.hexString }))
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(radius: 6)

            // ✅ Save to backend/local state
            .onChange(of: backgroundHex) { updateCustomizationKey("backgroundColor", value: $0) }
            .onChange(of: textHex) { updateCustomizationKey("textColor", value: $0) }
            .onChange(of: highlightHex) { updateCustomizationKey("highlightTextColor", value: $0) }
            .onChange(of: buttonHex) { updateCustomizationKey("buttonColor", value: $0) }
        }

        private func colorPicker(label: String, color: Binding<Color>) -> some View {
            VStack(spacing: 4) {
                ColorPicker("", selection: color)
                    .labelsHidden()
                    .scaleEffect(1.2)
                Text(label)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    

    }

    struct FontPanel: View {
        let fonts = ["System", "IndieFlower", "Kalam", "Oswald"]
        @State private var selectedFont = getFont()

        var body: some View {
            HStack(spacing: 12) {
                ForEach(fonts, id: \.self) { font in
                    Text(font)
                        .font(.custom(font == "System" ? UIFont.systemFont(ofSize: 18).fontName : font, size: 18))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color(.systemGray5))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(selectedFont == font ? Color.black : Color.clear, lineWidth: 1)
                        )
                        .onTapGesture {
                            selectedFont = font
                            updateCustomizationKey("font", value: font)
                            UserDefaults.standard.set(font, forKey: "font") // ✅ save globally
                        }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(radius: 6)
            .frame(maxWidth: .infinity, alignment: .center) // ✅ Centered horizontally
        }
    }

    struct ProductViewPanel: View {
        @State private var selectedStyle: ProductViewStyle = {
            if let raw = UserDefaults.standard.string(forKey: "productViewStyle"),
               let style = ProductViewStyle(rawValue: raw) {
                return style
            }
            return .list
        }()

        var body: some View {
            VStack {
                HStack(spacing: 16) {
                    ForEach(ProductViewStyle.allCases, id: \.self) { style in
                        let isSelected = selectedStyle == style

                        Text(style.rawValue.capitalized)
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(isSelected ? Color.blue : Color.clear)
                            .foregroundColor(isSelected ? .white : .primary)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? Color.black : Color.gray.opacity(0.2), lineWidth: 1)
                            )
                            .onTapGesture {
                                selectedStyle = style
                                UserDefaults.standard.set(style.rawValue, forKey: "productViewStyle")
                                updateCustomizationKey("productViewStyle", value: style.rawValue)
                            }
                    }
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
            }
            .background(Color(.systemBackground).opacity(0.95))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .shadow(radius: 4)
        }
    }

    struct CategoryStylePanel: View {
        @State private var selectedStyle: CategoryStyle = {
            if let raw = UserDefaults.standard.string(forKey: "categoryStyle"),
               let style = CategoryStyle(rawValue: raw) {
                return style
            }
            return .fill
        }()

        var body: some View {
            HStack(spacing: 16) {
                ForEach(CategoryStyle.allCases, id: \.self) { style in
                    let isSelected = selectedStyle == style

                    Text(style.rawValue.capitalized)
                        .font(.subheadline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(isSelected ? Color.blue : Color.clear)
                        .foregroundColor(isSelected ? .white : .primary)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(isSelected ? Color.black : Color.gray.opacity(0.2), lineWidth: 1)
                        )
                        .onTapGesture {
                            selectedStyle = style
                            UserDefaults.standard.set(style.rawValue, forKey: "categoryStyle")
                            updateCustomizationKey("categoryStyle", value: style.rawValue)
                        }
                }
            }
            .padding()
        }
    }
}

private struct PanelWrapper<Content: View>: View {
    let content: () -> Content
    let onTapOutside: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.001)
                .ignoresSafeArea()
                .onTapGesture(perform: onTapOutside)

            VStack {
                Spacer()
                content()
                    .background(.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .shadow(radius: 6)
                    .padding(.bottom, 100)
            }
        }
    }
}


