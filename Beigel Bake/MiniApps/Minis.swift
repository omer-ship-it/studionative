import SwiftUI
import Kingfisher

struct MiniApp: Identifiable {
    let id: Int // was UUID
    let title: String
    let subtitle: String
    let imageName: String
    let localImage: UIImage?
    let dateAdded: Date
    let appClipLink: URL
    let shopID: String?
}

struct InstagramScrollNavBar: View {
    @Binding var miniApps: [MiniApp]
    @State private var navBarHidden = false
    @State private var lastOffset: CGFloat = 0
    @State private var selectedApp: MiniApp? = nil
    @State private var showStudio = true
    @State private var animate = false
    var onDismissStudio: () -> Void

    func addMiniApp(_ app: MiniApp) {
        miniApps.insert(app, at: 0) // insert at top
    }
    
    func saveAndShowStudio(_ app: MiniApp) {
        UserDefaults.standard.set(app.id, forKey: "shopId")
        UserDefaults.standard.set(app.title, forKey: "miniTitle")
        UserDefaults.standard.set(app.subtitle, forKey: "miniSubtitle")

        if let localImage = app.localImage,
           let data = localImage.jpegData(compressionQuality: 0.8) {
            UserDefaults.standard.set(data, forKey: "miniImage")
        }

        selectedApp = app
        showStudio = true
    }
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                GeometryReader { geo in
                    Color.clear
                        .preference(key: ScrollOffsetKey.self, value: geo.frame(in: .named("scroll")).minY)
                }
                .frame(height: 0)

                LazyVStack(spacing: 16) {
                    ForEach(miniApps.sorted(by: { $0.dateAdded > $1.dateAdded })) { app in
                        MiniAppClipCard(
                            imageURL: URL(string: app.imageName),
                            localImage: app.localImage,
                            title: app.title,
                            subtitle: app.subtitle
                        ) {
                            saveAndShowStudio(app)
                        }
                    }
                }
                .padding()
                .padding(.top, 44) // Push content below nav bar
            }
            .coordinateSpace(name: "scroll")
            .onPreferenceChange(ScrollOffsetKey.self) { offset in
                navBarHidden = offset < lastOffset
                lastOffset = offset
            }
            .fullScreenCover(isPresented: $showStudio) {
                NavigationStack {
                    miniBase(
                        isPresented: $showStudio,
                        onFinish: { newApp in
                            // handle new app
                        }
                    )
                }
            }
            .onChange(of: showStudio) { isPresented in
                        if !isPresented {
                            onDismissStudio()
                        }
                    }
            .overlay(alignment: .top) {
                if !navBarHidden {
                    HStack {
                        /*
                          Text("MINIS")
                              .font(.system(size: 26))
                              .fontWeight(.bold)
                         */
                          Image(systemName: "sparkles")
                            .scaleEffect(animate ? 2.0 : 0.6)
                              .opacity(animate ? 1.0 : 0.0)
                             // .offset(y: -5)
                              .padding(.leading, 10)
                              .animation(.easeOut(duration: 1.4), value: animate)

                          Spacer()
                      }
                      .onAppear {
                          animate = true
                      }
                    .padding(.leading, 16)
                    .frame(height: 32)
                    .padding(.bottom, 12)
                    .background(Color.white)
                    .animation(.easeInOut(duration: 0.25), value: navBarHidden)
                }
            }
           
        }
    }
}


private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct MainTabView: View {
    @State private var selectedTab = 0
    @State private var showCreateMiniApp = false
    @State private var miniApps: [MiniApp] = MiniApp.sampleData
    
    var body: some View {
        TabView(selection: $selectedTab) {
            InstagramScrollNavBar(miniApps: $miniApps, onDismissStudio: fetchMiniApps)
                .tabItem {
                    Image(systemName: "house.fill")
                    Text("")
                }
                .tag(0)
            
            EmptyTabPlaceholderView(
                title: "Search",
                description: "Discover and search for powerful MINIS built by creators like you."
            )
                .tabItem {
                    Image(systemName: "magnifyingglass")
                    Text("")
                }
                .tag(1)
            
            
            InstagramScrollNavBar(miniApps: $miniApps, onDismissStudio: fetchMiniApps)
                .tabItem {
                    Image(systemName: "plus.circle")
                    Text("")
                }
                .tag(2)
            
            EmptyTabPlaceholderView(
                title: "Map",
                description: "Discover location-based MINIS near you — from menus to events and services."
            )
                .tabItem {
                    Image(systemName: "location")
                    Text("")
                }
                .tag(3)
            
            EmptyTabPlaceholderView(
                title: "Profile",
                description: "This is where all the MINIS you’ve created will appear."
            )
                .tabItem {
                    Image(systemName: "person.crop.circle")
                    Text("")
                }
                .tag(4)
        }
        .onAppear {
            fetchMiniApps()
        }
        .onChange(of: selectedTab) { newValue in
            if newValue == 2 {
                showCreateMiniApp = true
                selectedTab = 0
            }
        }
        .fullScreenCover(isPresented: $showCreateMiniApp) {
            CreateMiniAppView(isPresented: $showCreateMiniApp) { newMiniApp in
                miniApps.insert(newMiniApp, at: 0) // ✅ add to top
            }
        }
    }
    
    func fetchMiniApps() {
        let cid = UserDefaults.standard.integer(forKey: "cid")
        let urlString = "https://studionative.io/tools/requests?command=getMiniApps&cid=\(cid)"
        guard let url = URL(string: urlString) else { return }

        URLSession.shared.dataTask(with: url) { data, _, error in
            guard let data = data, error == nil else { return }

            let response = String(data: data, encoding: .utf8) ?? ""

            // Split by $ to isolate app rows from the final cid section
            let parts = response.components(separatedBy: "$")
            let appRows = parts.dropLast()

            let apps = appRows
                .filter { $0.contains("|") }
                .compactMap { MiniApp.from(responseString: $0) }

            // Grab last section (expected to end with |12345| or similar)
            if let last = parts.last {
                let pipeParts = last.components(separatedBy: "|")
                if pipeParts.count > 1,
                   let newCid = Int(pipeParts[1]) {
                    UserDefaults.standard.set(newCid, forKey: "cid")
                }
            }

            DispatchQueue.main.async {
                self.miniApps = apps.sorted(by: { $0.dateAdded > $1.dateAdded })
            }
        }.resume()
    }
}

struct EmptyTabPlaceholderView: View {
    let title: String
    let description: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "app")
                .font(.system(size: 50))
                .foregroundColor(.gray.opacity(0.5))
            Text(title)
                .font(.title2)
                .fontWeight(.semibold)
            Text(description)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
        .padding(.top, 100)
    }
}

struct CreateMiniAppView: View {
    @Binding var isPresented: Bool
    @Environment(\.dismiss) var dismiss
    @State private var pushToStudio = false

    @State private var selectedModel: String? = nil
    @State private var miniAppName: String = ""
    @State private var miniAppSubtitle: String = ""
    @State private var image: UIImage? = nil
    @State private var isCreating = false
    @State private var errorMessage: String?
    @State private var pushToStep2 = false
    @State private var pushToStep3 = false
    var onCreated: (MiniApp) -> Void
    
    var body: some View {
        NavigationStack {
            VStack {
                StepOneView { model in
                    selectedModel = model
                    pushToStep2 = true
                }

                NavigationLink("", isActive: $pushToStep2) {
                    StepPreviewView(
                        title: $miniAppName,
                        subtitle: $miniAppSubtitle,
                        image: $image,
                        onNext: {
                            pushToStudio = true
                        }
                    )
                }
            }
            .navigationTitle("Create MINI")
            .navigationBarBackButtonHidden(false)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.white, for: .navigationBar)
            .toolbarColorScheme(.light, for: .navigationBar)
            .navigationBarBackButtonHidden(false)
            NavigationLink("", isActive: $pushToStudio) {
                miniBase(
                    isPresented: $isPresented,
                    onFinish: { miniApp in
                        // save
                    }
                    
                    
                )
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        if pushToStep3 {
                            pushToStep3 = false
                        } else if pushToStep2 {
                            pushToStep2 = false
                        } else {
                            dismiss()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                           
                        }
                        .foregroundColor(.primary)
                    }
                }
            }
        }
    }

   
}


struct StepOneView: View {
    let onSelect: (String) -> Void

    let models: [(name: String, type: String, symbol: String, description: String)] = [
        ("Shop", "miniShop", "bag", "Catalogue/Menu, Collections, Deliveries, Loyalty"),
        ("Invitation", "miniInvitation", "envelope.open", "Create and share wedding, birthday, or event invites"),
        ("Greeting", "miniGreeting", "giftcard", "Celebrate birthdays or special moments"),
        ("Tickets", "miniTickets", "theatermask.and.paintbrush", "Sell event or entry tickets"),
        ("Portfolio", "miniPortfolio", "square.grid.3x3.fill", "Present your work or projects"),
        ("MINI-Me", "miniMe", "person.text.rectangle", "Your personal intro card")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
               

                ForEach(models, id: \.name) { model in
                    Button(action: {
                        onSelect(model.name)
                    }) {
                        HStack(spacing: 14) {
                            Image(systemName: model.symbol)
                                .font(.system(size: 24, weight: .medium))
                                .foregroundColor(.primary)
                                .frame(width: 32, height: 32)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(model.name)
                                    .font(.headline)
                                    .foregroundColor(.primary)

                                Text(model.description)
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.leading)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .foregroundColor(.gray)
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .padding()
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
            }
            .padding(.horizontal)
            .padding(.top, 30)
        }
    }
}

struct StepPreviewView: View {
    @Binding var title: String
    @Binding var subtitle: String
    @Binding var image: UIImage?
    var onNext: () -> Void
    
    @Environment(\.dismiss) var dismiss
    @State private var showImagePicker = false
    @State private var showNameExistsAlert = false
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // MARK: - Image or Placeholder
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.white)
                        .frame(height: 220)
                        .overlay(
                            Group {
                                if let image = image {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(height: 220)
                                        .clipped()
                                        .cornerRadius(12)
                                } else {
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                                        .foregroundColor(.gray.opacity(0.5))
                                        .overlay(
                                            VStack(spacing: 6) {
                                                Image(systemName: "photo.on.rectangle.angled")
                                                    .font(.system(size: 32))
                                                    .foregroundColor(.gray)
                                                Text("Tap to add image")
                                                    .font(.footnote)
                                                    .foregroundColor(.gray)
                                            }
                                        )
                                }
                            }
                        )
                        .padding(.horizontal)
                }
                .onTapGesture {
                    showImagePicker = true
                }
                .padding(.top, 16) // ✅ Pushes content down
                .alert(isPresented: $showNameExistsAlert) {
                    Alert(
                        title: Text("Name already exists"),
                        message: Text("This MINI name is already taken. Please choose another one."),
                        dismissButton: .default(Text("OK"))
                    )
                }
                // MARK: - Inputs
                VStack(spacing: 16) {
                    TextField("MINI name", text: $title)
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                        .font(.system(size: 17, weight: .semibold))
                    
                    TextField("MINI description", text: $subtitle)
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                        .font(.system(size: 15))
                    
                    Text("Your custom MINI card will go live within 24–48 hours once Apple approves it. Until then, a default card will be shown.")
                        .font(.footnote)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
                .padding()
                .background(Color.white)
                
                Spacer()
            }
        }
        .background(Color.white)
        .navigationTitle("MINI preview")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundColor(.primary)
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Next") {
                    createMiniApp()
                }
                .foregroundColor(.blue)
                .font(.system(size: 17, weight: .semibold))
            }
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker { picked in
                image = picked
            }
        }
    }
    
    func createMiniApp() {
        let trimmedName = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        
        let type = "shop"
        let encodedName = title.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let encodedSubtitle = subtitle.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        
        // Fallback image URL if nothing selected
        let fallbackImageURL = "https://minitel.co.uk/assets/placeholder.png"
        
        if let selectedImage = image {
            let imageName = "mini_\(UUID().uuidString.prefix(8))"
            
            saveImageToServer(image: selectedImage, imageName: imageName) { result in
                DispatchQueue.main.async {
                    switch result {
                    case .success(let uploadedName):
                        let finalURL = "https://minitel.co.uk/images/uploads/\(uploadedName).png"
                        submitMiniApp(name: encodedName, subtitle: encodedSubtitle, type: type, imageURL: finalURL)
                    case .failure:
                        submitMiniApp(name: encodedName, subtitle: encodedSubtitle, type: type, imageURL: fallbackImageURL)
                    }
                }
            }
        } else {
            submitMiniApp(name: encodedName, subtitle: encodedSubtitle, type: type, imageURL: fallbackImageURL)
        }
    }
    
    func submitMiniApp(name: String, subtitle: String, type: String, imageURL: String) {
        let encodedImageURL = imageURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let encodedName = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let encodedSubtitle = subtitle.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

        // Read the current cid (or use 0 if none)
        let cid = UserDefaults.standard.integer(forKey: "cid")

        let urlString = "https://studionative.io/tools/requests.aspx?command=createMiniApp&name=\(encodedName)&type=\(type)&subtitle=\(encodedSubtitle)&image=\(encodedImageURL)&cid=\(cid)"
        guard let url = URL(string: urlString) else { return }

        print("Creating MINI:", url)

        URLSession.shared.dataTask(with: url) { data, _, error in
            guard let data = data,
                  let text = String(data: data, encoding: .utf8) else { return }

            DispatchQueue.main.async {
                let parts = text.components(separatedBy: "|")
                if parts.count > 1,
                   let shopId = Int(parts[1].trimmingCharacters(in: .whitespaces)) {

                    UserDefaults.standard.set(shopId, forKey: "shopId")
                    UserDefaults.standard.set(name.removingPercentEncoding ?? name, forKey: "miniTitle")
                    UserDefaults.standard.set(subtitle.removingPercentEncoding ?? subtitle, forKey: "miniSubtitle")

                    if let image = image,
                       let imageData = image.jpegData(compressionQuality: 0.8) {
                        UserDefaults.standard.set(imageData, forKey: "miniImage")
                    }

                    onNext()
                } else {
                    showNameExistsAlert = true
                }
            }
        }.resume()
    }
}




extension MiniApp {
    static let sampleData: [MiniApp] = [
       
    ]
}

struct MiniAppClipCard: View {
    let imageURL: URL?
    let localImage: UIImage?
    let title: String
    let subtitle: String
    let onOpenTapped: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // IMAGE WITH BACKGROUND
            ZStack {
                Color.gray.opacity(0.2)

                if let localImage = localImage {
                    Image(uiImage: localImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    KFImage(imageURL)
                        .resizable()
                        .scaledToFill()
                }
            }
            .frame(maxWidth: .infinity, minHeight: 180, maxHeight: 180)
            .clipped()

            // TEXT + BUTTON
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.title3)
                        .bold()

                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .lineLimit(2)
                        .truncationMode(.tail)
                }

                Spacer()

                Button(action: {
                    onOpenTapped()
                }) {
                    Text("Open")
                        .font(.system(size: 17, weight: .semibold))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .foregroundColor(.white)
                }
                .background(Color.blue)
                .clipShape(Capsule())
            }
            .padding()
            .padding(.bottom, 30)
        }
        .background(.ultraThinMaterial)
        .cornerRadius(20)
        .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
    }
}

extension MiniApp {
    static func from(responseString: String) -> MiniApp? {
        let components = responseString.components(separatedBy: "|")
        guard components.count >= 4, // only require 4 now
              let id = Int(components[0].trimmingCharacters(in: .whitespaces)),
              let imageUrlStr = components[2].addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://studionative.io/shop.html?id=\(id)") else {
            return nil
        }

        let shopID = components.count >= 5 ? components[4].trimmingCharacters(in: .whitespaces) : nil

        return MiniApp(
            id: id,
            title: components[1].trimmingCharacters(in: .whitespaces),
            subtitle: components[3].trimmingCharacters(in: .whitespaces),
            imageName: imageUrlStr, localImage: nil,
            dateAdded: Date(),
            appClipLink: url,
            shopID: shopID
        )
    }
}
