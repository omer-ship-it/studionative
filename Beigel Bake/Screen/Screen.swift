import SwiftUI
import AVKit
import Kingfisher

struct ContentView: View {
    // All medias (images or videos)
    @State private var medias: [DraggableMedia] = []
    @State private var selectedMediaID: UUID? = nil
    
    // Show pickers
    @State private var isShowingImagePicker = false
    @State private var isShowingVideoPicker = false
    
    // Text handling
    @State private var textItems: [String] = []
    @State private var newText: String = ""
    @State private var isAddingText = false
    
    // Disable scroll while manipulating
    @State private var isManipulatingMedia = false
    
    var body: some View {
        VStack(spacing: 0) {
            // ScrollView to hold content
            ScrollView {
                VStack {
                    Spacer()
                    
                    // Place all media items in a ZStack so they can overlap
                    ZStack {
                        ForEach($medias) { $media in
                            if media.isFullWidth {
                                // FULL WIDTH
                                fullWidthMediaView($media)
                                    .onTapGesture {
                                        selectedMediaID = media.id
                                    }
                            } else {
                                // PARTIAL
                                partialMediaView($media)
                                    .onTapGesture {
                                        selectedMediaID = media.id
                                    }
                            }
                        }
                    }
                    
                    // Display text items
                    ForEach(textItems, id: \.self) { txt in
                        Text(txt)
                            .font(.title3)
                            .padding(.vertical, 2)
                    }
                    
                    Spacer()
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 500) // extra space
            }
            .scrollDisabled(isManipulatingMedia)
            
            // If there's a selected media, show Partial/Full + Delete
            if let selectedID = selectedMediaID,
               let index = medias.firstIndex(where: { $0.id == selectedID }) {
                HStack {
                    Button {
                        medias[index].isFullWidth = false
                    } label: {
                        Image(systemName: "rectangle")
                        Text("Partial")
                    }
                    .padding()
                    
                    Button {
                        medias[index].isFullWidth = true
                    } label: {
                        Image(systemName: "rectangle.expand.vertical")
                        Text("Full Width")
                    }
                    .padding()
                    
                    // DELETE
                    Button {
                        medias.remove(at: index)
                        selectedMediaID = nil
                    } label: {
                        Image(systemName: "trash")
                        Text("Delete")
                    }
                    .padding()
                }
                .frame(maxWidth: .infinity)
                
            }
            
            // Bottom toolbar
            HStack {
                // Add Image
                Button {
                    isShowingImagePicker = true
                } label: {
                    Image(systemName: "photo.fill.on.rectangle.fill")
                    Text("Image")
                }
                .padding()
                
                // Add Video
                Button {
                    isShowingVideoPicker = true
                } label: {
                    Image(systemName: "video")
                    Text("Video")
                }
                .padding()
                
                // Add Text
                Button {
                    isAddingText = true
                } label: {
                    Image(systemName: "textformat")
                    Text("Text")
                }
                .padding()
                
                // Save (optional, if you want to send data to server)
                Button {
                    saveToMinitel(appId: "1", screenName: "home")
                } label: {
                    Image(systemName: "icloud.and.arrow.up")
                    Text("Save")
                }
                .padding()
            }
            .frame(maxWidth: .infinity)
           
        }
        // Pickers
        .sheet(isPresented: $isShowingImagePicker) {
            ImagePicker { uiImage in
                let imageName = UUID().uuidString
                // Show the local image immediately
                let newMedia = DraggableMedia(type: .image(imageName), localImage: uiImage)
                medias.append(newMedia)
                selectedMediaID = newMedia.id
                
                // Then upload in background
                saveImageToServer(image: uiImage, imageName: imageName) { result in
                    switch result {
                    case .success(_):
                        print("Image upload success")
                    case .failure(let error):
                        print("Error uploading image: \(error)")
                    }
                }
            }
        }
        .sheet(isPresented: $isShowingVideoPicker) {
            VideoPicker { videoURL in
                let newMedia = DraggableMedia(type: .video(videoURL))
                medias.append(newMedia)
                selectedMediaID = newMedia.id
            }
        }
        // Text prompt
        .alert("Add New Text", isPresented: $isAddingText) {
            TextField("Enter text", text: $newText)
            Button("Add", action: addText)
            Button("Cancel", role: .cancel) {}
        }
        .onAppear {
            // **Load** from server on appear
            loadFromMinitel(appId: "1", screenName: "home")
        }
    }
    
    // MARK: - Upload Image to Server
    func saveImageToServer(
        image: UIImage,
        imageName: String,

        completion: @escaping (Result<String, Error>) -> Void
    ) {
        // 1) Scale down to 400px max
        let resized = image.scaled(toMaxDimension: 400) ?? image
        
        // 2) Convert to JPEG
        guard let imageData = resized.jpegData(compressionQuality: 0.7) else {
            completion(.failure(NSError(domain: "", code: -1)))
            return
        }
        let imageString = imageData.base64EncodedString()
        guard let uploadURL = URL(string: "https://minitel.co.uk/utilities/saveimage.aspx") else {
            completion(.failure(NSError(domain: "", code: -1)))
            return
        }
        
        var request = URLRequest(url: uploadURL)
        request.httpMethod = "POST"
        request.addValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        // The server expects something like: "myImageName.pngimage=BASE64DATA"
        let postBody = "\(imageName).pngimage=\(imageString)"
        request.httpBody = postBody.data(using: .utf8)
        request.addValue("\(postBody.count)", forHTTPHeaderField: "Content-Length")
        
        URLSession.shared.dataTask(with: request) { _, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            if let httpResp = response as? HTTPURLResponse,
               httpResp.statusCode == 200 {
                completion(.success(imageName))
            } else {
                completion(.failure(NSError(domain: "", code: -1)))
            }
        }.resume()
    }
    
    // MARK: - Partial Media View
    @ViewBuilder
    private func partialMediaView(_ media: Binding<DraggableMedia>) -> some View {
        ZStack {
            switch media.wrappedValue.type {
            case .image(let remoteName):
                if let local = media.wrappedValue.localImage {
                    Image(uiImage: local)
                        .resizable()
                        .scaledToFit()
                } else {
                    KFImage(URL(string: "https://minitel.co.uk/images/uploads/\(remoteName).png"))
                        .resizable()
                        .scaledToFit()
                }
            case .video(let url):
                VideoPlayer(player: AVPlayer(url: url))
                    .scaledToFit()
            }
        }
        // The partial content is 200 wide
        .frame(width: 200)
        // Apply SwiftUI transforms
        .scaleEffect(media.partialScale.wrappedValue * media.partialDragScale.wrappedValue)
        .rotationEffect(media.partialRotation.wrappedValue + media.partialDragRotation.wrappedValue)
        .offset(
            x: media.partialOffset.wrappedValue.width + media.partialDragOffset.wrappedValue.width,
            y: media.partialOffset.wrappedValue.height + media.partialDragOffset.wrappedValue.height
        )
        // GESTURES
        .simultaneousGesture(
            DragGesture()
                .onChanged { val in
                    isManipulatingMedia = true
                    media.partialDragOffset.wrappedValue = val.translation
                }
                .onEnded { val in
                    media.partialOffset.wrappedValue.width += val.translation.width
                    media.partialOffset.wrappedValue.height += val.translation.height
                    media.partialDragOffset.wrappedValue = .zero
                    isManipulatingMedia = false
                }
        )
        .simultaneousGesture(
            MagnificationGesture()
                .onChanged { scaleVal in
                    isManipulatingMedia = true
                    media.partialDragScale.wrappedValue = scaleVal
                }
                .onEnded { scaleVal in
                    media.partialScale.wrappedValue *= scaleVal
                    media.partialDragScale.wrappedValue = 1.0
                    isManipulatingMedia = false
                }
        )
        .simultaneousGesture(
            RotationGesture()
                .onChanged { angleVal in
                    isManipulatingMedia = true
                    media.partialDragRotation.wrappedValue = angleVal
                }
                .onEnded { angleVal in
                    media.partialRotation.wrappedValue += angleVal
                    media.partialDragRotation.wrappedValue = .zero
                    isManipulatingMedia = false
                }
        )
        // BACKGROUND geometry, so the content is visible,
        // but we can still measure final bounding box.
        .background(
            GeometryReader { geo in
                Color.clear
                    .onChange(of: media.partialOffset.wrappedValue) { _ in
                        updateAbsolutePositionPartial(geo: geo, media: media)
                    }
                    .onChange(of: media.partialScale.wrappedValue) { _ in
                        updateAbsolutePositionPartial(geo: geo, media: media)
                    }
                    .onChange(of: media.partialRotation.wrappedValue) { _ in
                        updateAbsolutePositionPartial(geo: geo, media: media)
                    }
                    .onAppear {
                        updateAbsolutePositionPartial(geo: geo, media: media)
                    }
            }
        )
    }

    private func updateAbsolutePositionPartial(geo: GeometryProxy, media: Binding<DraggableMedia>) {
        let frame = geo.frame(in: .global)
        DispatchQueue.main.async {
            media.wrappedValue.absoluteX = frame.minX
            media.wrappedValue.absoluteY = frame.minY
        }
    }
    
    // MARK: - Full-Width Media View
    @ViewBuilder
    private func fullWidthMediaView(_ media: Binding<DraggableMedia>) -> some View {
        ZStack {
            switch media.wrappedValue.type {
            case .image(let remoteName):
                if let local = media.wrappedValue.localImage {
                    Image(uiImage: local)
                        .resizable()
                        .scaledToFit()
                } else {
                    KFImage(URL(string: "https://minitel.co.uk/images/uploads/\(remoteName).png"))
                        .resizable()
                        .scaledToFit()
                }
            case .video(let url):
                VideoPlayer(player: AVPlayer(url: url))
                    .scaledToFit()
            }
        }
        .frame(maxWidth: .infinity)
        .offset(y: media.fullOffsetY.wrappedValue + media.fullDragOffsetY.wrappedValue)
        .gesture(
            DragGesture()
                .onChanged { val in
                    isManipulatingMedia = true
                    media.fullDragOffsetY.wrappedValue = val.translation.height
                }
                .onEnded { val in
                    media.fullOffsetY.wrappedValue += val.translation.height
                    media.fullDragOffsetY.wrappedValue = 0
                    isManipulatingMedia = false
                }
        )
        // BACKGROUND geometry to measure final bounding box
        .background(
            GeometryReader { geo in
                Color.clear
                    // Update position whenever the offset changes
                    .onChange(of: media.fullOffsetY.wrappedValue) { _ in
                        updateAbsolutePositionFull(geo: geo, media: media)
                    }
                    .onAppear {
                        updateAbsolutePositionFull(geo: geo, media: media)
                    }
            }
        )
    }

    // A helper to measure the final bounding box in .global coords
    private func updateAbsolutePositionFull(geo: GeometryProxy, media: Binding<DraggableMedia>) {
        let frame = geo.frame(in: .global)
        DispatchQueue.main.async {
            media.wrappedValue.absoluteX = frame.minX
            media.wrappedValue.absoluteY = frame.minY
        }
    }
    
    // MARK: - Add text
    private func addText() {
        guard !newText.isEmpty else { return }
        textItems.append(newText)
        newText = ""
    }
    
    // MARK: - Make Screen JSON
    private func makeScreenJSON() throws -> String {
        let codableMedias = medias.map { $0.toCodable() }
        let screenState = ScreenState(medias: codableMedias, textItems: textItems)
        let data = try JSONEncoder().encode(screenState)
        guard let jsonString = String(data: data, encoding: .utf8) else {
            throw NSError(domain: "EncodingError", code: 1, userInfo: nil)
        }
        return jsonString
    }
    
    // MARK: - Save to Minitel
    private func saveToMinitel(appId: String, screenName: String) {
        do {
            let screenJSON = try makeScreenJSON()
            guard let escapedJSON = screenJSON.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
                print("Failed to encode JSON in URL")
                return
            }
            let urlString = "https://minitel.co.uk/https/request.aspx?command=saveScreenJson&appid=\(appId)&screen=\(screenName)&json=\(escapedJSON)"
            
            guard let url = URL(string: urlString) else {
                print("Invalid URL: \(urlString)")
                return
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            
            URLSession.shared.dataTask(with: request) { data, response, error in
                if let error = error {
                    print("Error saving: \(error)")
                    return
                }
                if let httpResponse = response as? HTTPURLResponse {
                    print("SAVE status: \(httpResponse.statusCode)")
                }
                if let data = data, let respStr = String(data: data, encoding: .utf8) {
                    print("SAVE response: \(respStr)")
                }
            }.resume()
            
        } catch {
            print("Error creating JSON: \(error)")
        }
    }
    
    // MARK: - Load from Minitel
    private func loadFromMinitel(appId: String, screenName: String) {
        let urlString = "https://minitel.co.uk/https/request.aspx?command=getScreenJson&appid=\(appId)&screen=\(screenName)"
        
        guard let url = URL(string: urlString) else {
            print("Invalid URL: \(urlString)")
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Error loading: \(error)")
                return
            }
            if let httpResponse = response as? HTTPURLResponse {
                print("LOAD status: \(httpResponse.statusCode)")
            }
            guard let data = data,
                  let rawString = String(data: data, encoding: .utf8) else {
                print("No data or invalid encoding")
                return
            }
            
            // Example server response: "prefix|{\"medias\":[...], \"textItems\":[...]}|suffix"
            // We split on '|'
            let parts = rawString.components(separatedBy: "|")
            
            guard parts.count > 1 else {
                print("Response does not contain expected '|' separators: \(rawString)")
                return
            }
            
            let jsonString = parts[1]  // The middle segment is the actual JSON
            
            // Decode into ScreenState
            let unescaped = jsonString.replacingOccurrences(of: "&quot;", with: "\"")
            
            if let jsonData = unescaped.data(using: .utf8) {
                do {
                    let loadedState = try JSONDecoder().decode(ScreenState.self, from: jsonData)
                    let loadedMedias = loadedState.medias.map { $0.toDraggableMedia() }
                    
                    // Notice we do NOT have localImage for these loaded items,
                    // so they'll just show the KFImage from remote
                    DispatchQueue.main.async {
                        self.medias = loadedMedias
                        self.textItems = loadedState.textItems
                    }
                } catch {
                    print("Error decoding JSON: \(error)")
                }
            } else {
                print("Unable to convert to Data")
            }
        }.resume()
    }
}

// MARK: - ImagePicker
struct ImagePicker: UIViewControllerRepresentable {
    var onImagePicked: (UIImage) -> Void
    @Environment(\.presentationMode) var presentationMode
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    
    class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: ImagePicker
        init(_ parent: ImagePicker) { self.parent = parent }
        
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImagePicked(image)
            }
            parent.presentationMode.wrappedValue.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
}

// MARK: - VideoPicker
struct VideoPicker: UIViewControllerRepresentable {
    var onVideoPicked: (URL) -> Void
    @Environment(\.presentationMode) var presentationMode
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.mediaTypes = ["public.movie"]
        return picker
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    
    class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: VideoPicker
        init(_ parent: VideoPicker) { self.parent = parent }
        
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let url = info[.mediaURL] as? URL {
                parent.onVideoPicked(url)
            }
            parent.presentationMode.wrappedValue.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
}

// MARK: - Models
enum MediaType {
    case image(String) // a remote name or filename
    case video(URL)
}

/// Now we add localImage to show instantly (not stored in JSON).
struct DraggableMedia: Identifiable {
    let id = UUID()
    var type: MediaType
    var localImage: UIImage? = nil  // immediate display
    var isFullWidth: Bool = false
    
    // Partial transforms
    var partialOffset: CGSize = .zero
    var partialDragOffset: CGSize = .zero
    var partialScale: CGFloat = 1.0
    var partialDragScale: CGFloat = 1.0
    var partialRotation: Angle = .zero
    var partialDragRotation: Angle = .zero
    
    // Full-width transforms
    var fullOffsetY: CGFloat = 0
    var fullDragOffsetY: CGFloat = 0
    
    // NEW: final absolute position in global coords
    var absoluteX: CGFloat? = nil
    var absoluteY: CGFloat? = nil
    
    // Convert to codable
    func toCodable() -> DraggableMediaCodable {
        let mediaTypeString: String
        let path: String
        switch type {
        case .image(let remoteName):
            mediaTypeString = "image"
            path = remoteName
        case .video(let videoURL):
            mediaTypeString = "video"
            path = videoURL.absoluteString
        }
        
        return DraggableMediaCodable(
            id: id,
            isFullWidth: isFullWidth,
            partialOffset: partialOffset,
            partialScale: partialScale,
            partialRotation: partialRotation.radians,
            fullOffsetY: fullOffsetY,
            mediaType: mediaTypeString,
            mediaPath: path,
            
            alignment: "center",
            baseWidth: 200,
            baseHeight: 150,
            transformOrder: "scale->rotate->offset",
            offsetIsCenter: true,
            
            // store final absolute coords
            absoluteX: absoluteX,
            absoluteY: absoluteY
        )
    }
}

struct DraggableMediaCodable: Codable {
    let id: UUID
    let isFullWidth: Bool
    
    // partial transforms
    let partialOffset: CGSize
    let partialScale: CGFloat
    let partialRotation: Double
    
    // full transforms
    let fullOffsetY: CGFloat
    
    let mediaType: String
    let mediaPath: String
    
    // Extra keys
    let alignment: String?
    let baseWidth: CGFloat?
    let baseHeight: CGFloat?
    let transformOrder: String?
    let offsetIsCenter: Bool?
    
    // NEW: final absolute position
    let absoluteX: CGFloat?
    let absoluteY: CGFloat?
}

struct ScreenState: Codable {
    let medias: [DraggableMediaCodable]
    let textItems: [String]
}




extension DraggableMediaCodable {
    func toDraggableMedia() -> DraggableMedia {
        let mediaEnum: MediaType
        if mediaType == "image" {
            mediaEnum = .image(mediaPath)
        } else {
            if let url = URL(string: mediaPath) {
                mediaEnum = .video(url)
            } else {
                mediaEnum = .video(URL(fileURLWithPath: "/"))
            }
        }
        
        return DraggableMedia(
            type: mediaEnum,
            isFullWidth: isFullWidth,
            partialOffset: partialOffset,
            partialScale: partialScale,
            partialRotation: .radians(partialRotation),
            fullOffsetY: fullOffsetY,
            
            // restore absolute coords
            absoluteX: absoluteX,
            absoluteY: absoluteY
        )
    }
}
