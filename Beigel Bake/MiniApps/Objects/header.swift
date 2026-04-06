import SwiftUI
import Kingfisher

struct miniHeader: View {
    @State private var title: String = UserDefaults.standard.string(forKey: "miniTitle") ?? getTitle()
    @State private var subtitle: String = UserDefaults.standard.string(forKey: "miniSubtitle") ?? getBio()
    @State private var localImage: UIImage? = {
        if let data = UserDefaults.standard.data(forKey: "miniImage") {
            return UIImage(data: data)
        }
        return nil
    }()
    @State private var isEditingTitle = false
    @State private var isEditingSubtitle = false
   
    @State private var remoteImageURL: URL? = {
        if let url = UserDefaults.standard.string(forKey: "topImage") {
            return URL(string: url)
        }
        return nil
    }()
    @State private var showImagePicker = false

    private var textColor: Color {
        getColor(forKey: "textColor", defaultColor: .primary)
    }

    private var secondaryTextColor: Color {
        getColor(forKey: "secondaryTextColor", defaultColor: .gray)
    }

    @AppStorage("font") private var fontName: String = getFont()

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
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                if let image = localImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        
                } else if let url = remoteImageURL {
                    KFImage(url)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color(.systemGray5)
                        .overlay(Image(systemName: "photo")
                            .font(.system(size: 40))
                            .foregroundColor(.gray))
                }
            }
            .frame(height: 250)
            .frame(maxWidth: .infinity)
            .clipped()
            .onTapGesture {
                showImagePicker = true
            }

            VStack(spacing: 8) {
                if isEditingTitle {
                    TextEditor(text: $title)
                        .font(font(.largeTitle).weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundColor(textColor)
                        .frame(minHeight: 60)
                        .onDisappear {
                            updateCustomizationKey("name", value: title)
                        }
                } else {
                    Text(title.isEmpty ? "Your miniApp title" : title)
                        .font(font(.largeTitle).weight(.bold))
                        .multilineTextAlignment(.center)
                        .foregroundColor(textColor)
                        .lineLimit(3)
                        .onTapGesture { isEditingTitle = true }
                }

                if isEditingSubtitle {
                    TextEditor(text: $subtitle)
                        .font(font(.subheadline))
                        .multilineTextAlignment(.center)
                        .foregroundColor(secondaryTextColor)
                        .frame(minHeight: 40)
                        .onDisappear {
                            updateCustomizationKey("bio", value: subtitle)
                        }
                } else {
                    Text(subtitle.isEmpty ? "A short description goes here..." : subtitle)
                        .font(font(.subheadline))
                        .multilineTextAlignment(.center)
                        .foregroundColor(secondaryTextColor)
                        .lineLimit(3)
                        .onTapGesture { isEditingSubtitle = true }
                }
            }
            .padding(.top, 20)
            .padding(.bottom, 10)
        }
        .onChange(of: title) {
            updateCustomizationKey("name", value: $0)
            UserDefaults.standard.set($0, forKey: "miniTitle")
        }
        .onChange(of: subtitle) {
            updateCustomizationKey("bio", value: $0)
            UserDefaults.standard.set($0, forKey: "miniSubtitle")
        }
        .onChange(of: localImage) { image in
            guard let image else { return }
            let filename = "topImage_\(UUID().uuidString.prefix(8))"
            
            // Save to UserDefaults immediately (local copy)
            if let imageData = image.jpegData(compressionQuality: 0.8) {
                UserDefaults.standard.set(imageData, forKey: "miniImage")
            }

            saveImageToServer(image: image, imageName: filename) { result in
                if case .success(let savedName) = result {
                    let newURL = "https://minitel.co.uk/images/uploads/\(savedName).png"
                    updateCustomizationKey("topImage", value: newURL)
                    remoteImageURL = URL(string: newURL)
                }
            }
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker { image in
                localImage = image
            }
        }
    }
}
