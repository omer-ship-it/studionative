import SwiftUI
import Kingfisher

struct WelcomeView: View {
    @State private var orderType: String = "Collection"
    @State private var navigateToShop = false
    @EnvironmentObject var appState: AppState
    
    private let orderOptions: [(title: String, systemIcon: String)] = [
        ("Collection", "bag.fill"),
        ("Delivery", "bicycle")
    ]
    
    private var invoiceIconURL: String {
        UserDefaults.standard.string(forKey: "iconInvoice") ?? ""
    }
    private var rawUserName: String {
        UserDefaults.standard.string(forKey: "uName") ?? ""
    }
    private var firstName: String {
        rawUserName.split(separator: " ").map(String.init).first ?? ""
    }
    
    private var brandColor: Color {
        getColor(forKey: "buttonColor", defaultColor: .blue)
    }
    
    var body: some View {
      
            ZStack(alignment: .top) {
                // 1) Background
                Color.white.ignoresSafeArea()
                
                // 2) Main content (text + circles)
                VStack(spacing: 0) {
                    // Greeting
                    if firstName.isEmpty {
                        Text("Welcome!".uppercased())
                            .font(.custom("MotterCorpusStd-SemiCond", size: 30))
                            .foregroundColor(brandColor)
                            .padding(.top, 16)
                    } else {
                        Text("Hello, \(firstName)".uppercased())
                            .font(.custom("MotterCorpusStd-SemiCond", size: 30))
                            .foregroundColor(brandColor)
                            .padding(.top, 16)
                    }
                    
                    Spacer()
                    // Subtitle
                    Text("Please choose:")
                        .appFont(size: 16, weight: .regular)
                        .foregroundColor(brandColor)
                        .padding(.top, 24)
                        .padding(.bottom, 15)
                    
                    // Pickup/Delivery circles
                    HStack(spacing: 40) {
                        ForEach(orderOptions, id: \.title) { option in
                            VStack(spacing: 8) {
                                Image(systemName: option.systemIcon)
                                    .font(.system(size: 24))
                                    .foregroundColor(.white)
                                
                                Text(option.title)
                                    .appFont(size: 14, weight: .semibold)
                                    .foregroundColor(.white)
                            }
                            .frame(width: 120, height: 120)
                            .background(brandColor)
                            .clipShape(Circle())
                            .overlay(
                                Circle()
                                    .stroke(
                                        orderType == option.title ? brandColor : .clear,
                                        lineWidth: 2
                                    )
                            )
                            .onTapGesture {
                                orderType = option.title
                                UserDefaults.standard.set(orderType, forKey: "selectedOption")
                                
                                navigateToShop = true
                            }
                        }
                    }
                    .padding(.top, 0)
                    
                    Spacer() // Pushes content up if screen is taller
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Push main content down so the logo can be “on top”
                .padding(.top, 350)  // <== Adjust this distance to suit your design
                
                // 3) Logo pinned near the top
                KFImage(
                    URL(string: invoiceIconURL.isEmpty
                         ? "https://minitel.co.uk/images/cplogoinvoice.png"
                         : invoiceIconURL
                    )
                )
                .resizable()
                .scaledToFit()
                .frame(width: 300, height: 300)
                .padding(.top, 10)  // small top padding
            }
            .navigationDestination(isPresented: $navigateToShop) {
                ShopView(appState: appState).environmentObject(appState)
                
            }
            
        }
    
}
