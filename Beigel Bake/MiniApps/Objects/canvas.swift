import SwiftUI
import UIKit
import Kingfisher
import MapKit

struct miniCanvas: View {
    @Binding var showTextEditor: Bool
    @State private var inputText = ""
    @State private var textAlignment: TextAlignment = .center
    @State private var selectedColor: Color = .black
    @State private var selectedFont = getFont()
    @State private var isShowingColors = false
    @FocusState private var isFocused: Bool
    @State private var textBeingEdited: CanvasTextItem? = nil
    @State private var canvasElements: [CanvasElement] = []
    @State private var selectedElementId: UUID? = nil
    @State private var showImagePicker = false
    @AppStorage("backgroundColor") private var backgroundHex: String = "#FFFFFF"
    private let colorOptions: [Color] = [.black, .gray, .red, .blue, .green, .orange, .pink, .purple]
    private let fonts = ["System", "IndieFlower", "Kalam", "Oswald"]
    @State private var lastSelectedElementId: UUID? = nil
    @FocusState private var focusedTextId: UUID?
    @State private var showColorPanel = false
    @State private var showFontPanel = false
    @State private var showSizeSlider = false
    @State private var sliderY: CGFloat = 150.0 // Add this at the top of your View for initial slider position
    @State private var isBold: Bool = false
    @State private var showMapAddressSearchSheet = false
    @State private var pendingMapItem: CanvasMapItem? = nil
    @State private var selectedMapItem: CanvasMapItem? = nil
    @State private var mapIdBeingEdited: MapEditSession? = nil
    @State private var selectedAnnotation: CanvasAnnotation? = nil
    @State private var showMapOptions = false
    @State private var showContactSelector = false
    @State private var contactMethods: [ContactMethod] = []
    @State private var selectedContactType: ContactMethodType? = nil
    @State private var showPreview = false
    
    func saveCanvasCustomization() {
        let screenSize = UIScreen.main.bounds.size

        let items: [[String: Any]] = canvasElements.compactMap { element in
            switch element {
            case .text(let text):
                return [
                    "id": text.id.uuidString,
                    "type": "text",
                    "content": text.content.replacingOccurrences(of: "\n", with: "\\n"),
                    "font": text.font,
                    "color": UIColor(text.color).toHex ?? "#000000",
                    "alignment": text.alignment.asString,
                    "offset": ["width": text.offset.width, "height": text.offset.height],
                    "scale": text.scale,
                    "angle": text.angle.degrees,
                    "isBold": text.isBold,
                    "screenSize": ["width": screenSize.width, "height": screenSize.height]
                ]

            case .image(let image):
                return [
                    "id": image.id.uuidString,
                    "type": "image",
                    "url": image.imageURL,
                    "offset": ["width": image.offset.width, "height": image.offset.height],
                    "scale": image.scale,
                    "angle": image.angle.degrees,
                    "isFullWidth": image.isFullWidth,
                    "screenSize": ["width": screenSize.width, "height": screenSize.height]
                ]

            case .map(let map):
                return [
                    "id": map.id.uuidString,
                    "type": "map",
                    "offset": ["width": map.offset.width, "height": map.offset.height],
                    "scale": map.scale,
                    "angle": map.angle.degrees,
                    "zoomLevel": map.zoomLevel,
                    "isFullWidth": map.isFullWidth,
                    "annotations": map.annotations.map { annotation in
                        [
                            "id": annotation.id.uuidString,
                            "title": annotation.title ?? "",
                            "iconName": annotation.iconName,
                            "color": UIColor(annotation.color).toHex ?? "#FF0000",
                            "coordinate": [
                                "lat": annotation.coordinate.latitude,
                                "lng": annotation.coordinate.longitude
                            ],
                            "zoomLevel": annotation.zoomLevel
                        ]
                    },
                    "screenSize": ["width": screenSize.width, "height": screenSize.height]
                ]

            case .contact(let contact):
                return [
                    "id": contact.id.uuidString,
                    "type": "contact",
                    "label": contact.method.label,
                    "value": contact.method.value,
                    "iconName": contact.method.type.iconName,
                    "offset": ["width": contact.offset.width, "height": contact.offset.height],
                    "scale": contact.scale,
                    "angle": contact.angle.degrees,
                    "screenSize": ["width": screenSize.width, "height": screenSize.height]
                ]
            }
        }
        
        if let data = try? JSONSerialization.data(withJSONObject: items, options: []),
           let jsonString = String(data: data, encoding: .utf8) {
            updateCustomizationKey("canvasTexts", value: jsonString)
        }
    }
    
    var isEditingTextItem: Bool {
        canvasElements.contains {
            if case .text(let t) = $0 {
                return t.isEditing
            }
            return false
        }
    }
    
    var body: some View {
        ZStack {
            Color(hex: backgroundHex)
            
            GeometryReader { geo in
                ScrollView(.vertical, showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        // Tall tappable background to capture deselection
                        Rectangle()
                        let safeBottom = max(maxElementBottom, 0) // fallback
                        Color(hex: backgroundHex)
                            .frame(height: max(safeBottom + 500, UIScreen.main.bounds.height))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selectedElementId = nil
                                focusedTextId = nil
                                
                                // Remove editing from all text elements
                                canvasElements = canvasElements.map {
                                    if case .text(var t) = $0 {
                                        t.isEditing = false
                                        return .text(t)
                                    }
                                    return $0
                                }
                            }
                        
                        // Canvas elements
                        ForEach($canvasElements) { $element in
                            DraggableCanvasItem(
                                item: $element,
                                isSelected: selectedElementId == element.id,
                                focusedTextId: $focusedTextId,
                                onMapAnnotationTap: { mapItem in
                                    selectedMapItem = mapItem
                                },
                                mapIdBeingEdited: $mapIdBeingEdited ,
                                selectedAnnotation: $selectedAnnotation
                               // ✅ This was missing
                            )
                            .environment(\.deleteCanvasItem, {
                                if let index = canvasElements.firstIndex(where: { $0.id == element.id }) {
                                    canvasElements.remove(at: index)
                                }
                            })
                            .onTapGesture {
                                switch element {
                                case .text(var t):
                                    if selectedElementId == element.id {
                                        if !t.isEditing {
                                            // 2nd tap: enter edit mode
                                            canvasElements = canvasElements.map {
                                                if case .text(var x) = $0 {
                                                    x.isEditing = false
                                                    return .text(x)
                                                }
                                                return $0
                                            }
                                            t.isEditing = true
                                            element = .text(t)
                                        }
                                    } else {
                                        selectedElementId = element.id
                                    }
                                    
                                case .image, .map, .contact:
                                    selectedElementId = element.id
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                  
                }
                .simultaneousGesture(
                    MagnificationGesture().onChanged { _ in }.onEnded { _ in }
                )
            }
            
            VStack(spacing: 15) {
                Button(action: {
                    saveCanvasCustomization()
                }) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.title2)
                        .foregroundColor(.white)
                        .padding()
                        .background(Color.black.opacity(0.6))
                        .clipShape(Circle())
                }
                menuButton(title: "Image", systemImage: "photo") {
                    showImagePicker = true
                }
                
                menuButton(title: "Text", systemImage: "textformat") {
                    let newId = UUID()
                    let placeholderText = ""
                    
                    let estimatedWidth = estimatedTextWidth(
                        " ", // estimate minimal width
                        fontName: selectedFont,
                        fontSize: 24,
                        scale: 1.0
                    )
                    let safeX = max((UIScreen.main.bounds.width - estimatedWidth) / 2, 16)
                    
                    let screenWidth = UIScreen.main.bounds.width
                    let defaultWidth: CGFloat = screenWidth * 1.0
                    let xOffset = (screenWidth - defaultWidth) / 2
                    showTextEditor = true
                    
                    let newText = CanvasTextItem(
                        id: newId,
                        content: "",
                        font: selectedFont,
                        color: selectedColor,
                        alignment: .center,
                        offset: CGSize(width: xOffset, height: maxElementBottom + 0),
                        isEditing: true
                    )
                    canvasElements.append(.text(newText))
                    
                    selectedElementId = newId
                    lastSelectedElementId = newId
                    textBeingEdited = newText
                    inputText = "" // Not needed anymore unless you're still using it elsewhere
                }
              
                
                menuButton(title: "Map", systemImage: "map") {
                    showMapAddressSearchSheet = true
                }
                
                menuButton(title: "Contact", systemImage: "person.crop.circle") {
                    showContactSelector = true
                }
                
                
            }
            .onChange(of: isEditingTextItem) { newValue in
                if newValue {
                    showTextEditor = true
                }
            }
            .padding(.top, 100)
            .padding(.trailing, 16)
            .frame(maxWidth: .infinity, alignment: .topTrailing)
            .sheet(isPresented: $showImagePicker) {
                ImagePicker { image in
                    addImageToCanvas(image)
                }
            }
            .sheet(item: $selectedAnnotation) { annotation in
                AnnotationEditorView(annotation: annotation) {
                    selectedAnnotation = nil
                }
                .applyDynamicDetents(.customHeight(250))
            }
           
            if isEditingTextItem {
                ZStack {
                    // Left side scale slider – fixed on top-left
                    VStack {
                        GeometryReader { geo in
                            let totalHeight: CGFloat = 300
                            let widthTop: CGFloat = 24
                            let widthBottom: CGFloat = 8
                            
                            ZStack(alignment: .top) {
                                // Cone background
                                Path { path in
                                    path.move(to: CGPoint(x: geo.size.width / 2 - widthTop / 2, y: 0))
                                    path.addLine(to: CGPoint(x: geo.size.width / 2 + widthTop / 2, y: 0))
                                    path.addLine(to: CGPoint(x: geo.size.width / 2 + widthBottom / 2, y: totalHeight))
                                    path.addLine(to: CGPoint(x: geo.size.width / 2 - widthBottom / 2, y: totalHeight))
                                    path.closeSubpath()
                                }
                                .fill(.ultraThinMaterial)
                                .shadow(radius: 4)
                                
                                // Slider knob
                                Circle()
                                    .fill(Color.primary)
                                    .frame(width: 26, height: 26)
                                    .position(x: geo.size.width / 2, y: sliderY)
                                    .gesture(
                                        DragGesture()
                                            .onChanged { value in
                                                let clampedY = max(0, min(totalHeight, value.location.y))
                                                sliderY = clampedY
                                                
                                                let scale = 1.0 - (clampedY - totalHeight / 2) / (totalHeight / 2)
                                                if let id = selectedElementId,
                                                   let index = canvasElements.firstIndex(where: { $0.id == id }),
                                                   case .text(var t) = canvasElements[index] {
                                                    t.scale = max(0.5, min(3.0, scale))
                                                    canvasElements[index] = .text(t)
                                                }
                                            }
                                    )
                            }
                        }
                        .frame(width: 60, height: 300)
                        .padding(.leading, 0)
                        .padding(.top, 150)
                        
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .zIndex(2)
                    
                    
                    // Bottom panel floating above keyboard
                    VStack(spacing: 12) {
                        if showColorPanel {
                            colorPickerPanel()
                        } else {
                            fontPanel()
                        }
                        
                        HStack(spacing: 24) {
                            Button { showColorPanel = false } label: {
                                Image(systemName: "textformat")
                                    .fontWeight(showColorPanel ? .regular : .bold)
                            }
                            Button { showColorPanel = true } label: {
                                Image(systemName: "paintpalette")
                                    .fontWeight(showColorPanel ? .bold : .regular)
                            }
                            Button {
                                textAlignment = nextAlignment(current: textAlignment)
                                if let id = selectedElementId,
                                   let index = canvasElements.firstIndex(where: { $0.id == id }),
                                   case .text(var t) = canvasElements[index] {
                                    t.alignment = textAlignment
                                    canvasElements[index] = .text(t)
                                }
                            } label: {
                                Image(systemName: alignmentIcon(for: textAlignment))
                            }
                            Button {
                                if let id = selectedElementId,
                                   let index = canvasElements.firstIndex(where: { $0.id == id }),
                                   case .text(var t) = canvasElements[index] {
                                    t.isBold.toggle()
                                    canvasElements[index] = .text(t)
                                }
                            } label: {
                                Image(systemName: "bold")
                                    .fontWeight(currentTextItem?.isBold == true ? .bold : .regular)
                            }
                        }
                        .padding()
                        .tint(.primary)
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(radius: 4)
                    }
                   // .padding(.bottom, 15) // manually position above keyboard
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .zIndex(1)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .animation(.easeInOut, value: isEditingTextItem)
            }
            // Bottom of ZStack
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button(action: {
                        showPreview = true
                    }) {
                        Text("Next")
                            .font(.body)
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.accentColor)
                            .cornerRadius(16)
                    }
                    .padding(.bottom, 24)
                    .padding(.trailing, 20)
                }
            }
            .ignoresSafeArea()
            
        }
        .navigationDestination(isPresented: $showPreview) {
            MiniCanvasPreviewView()
 
        }
        .sheet(isPresented: $showContactSelector) {
            AddContactSelectorView(
                contactMethods: $contactMethods,
                canvasElements: $canvasElements, // ✅ this fixes it
                isPresented: $showContactSelector
            )
        }
        .sheet(isPresented: $showMapAddressSearchSheet) {
            MapPickerView { newAnnotation in
                let yOffset = maxElementBottom + 50
                let newId = UUID() // ✅ single UUID used below

                let mapItem = CanvasMapItem(
                    id: newId, // ✅ use the same ID here
                    coordinate: newAnnotation.coordinate,
                    zoomLevel: newAnnotation.zoomLevel,
                    annotationTitle: newAnnotation.title,
                    offset: CGSize(width: UIScreen.main.bounds.width / 2 - 150, height: yOffset),
                    scale: 1.0,
                    angle: .zero,
                    annotations: [newAnnotation],
                    iconName: newAnnotation.iconName,
                    color: newAnnotation.color,
                    isFullWidth: false
                )
                canvasElements.append(.map(mapItem))
                selectedElementId = newId // ✅ now matches
            }
        }
        .sheet(item: $mapIdBeingEdited) { session in
            MapPickerView { newAnnotation in
                if let index = canvasElements.firstIndex(where: {
                    if case .map(let m) = $0 { return m.id == session.id }
                    return false
                }) {
                    if case .map(var existingMap) = canvasElements[index] {
                        existingMap.annotations.append(newAnnotation)

                        // 🔁 Update region to fit all annotations
                        let newRegion = boundingRegion(for: existingMap.annotations.map { $0.coordinate })
                        existingMap.coordinate = newRegion.center
                        existingMap.zoomLevel = newRegion.span.latitudeDelta

                        canvasElements[index] = .map(existingMap)
                    }
                }
                mapIdBeingEdited = nil
            }
        }
        /*
        .sheet(item: $selectedContactType) { type in
            AddContactDetailView(type: type, contactMethods: $contactMethods) {
                // Add to canvas when done
                let yOffset = maxElementBottom + 50
                let newItem = CanvasContactItem(
                    id: UUID(),
                    methods: [contactMethods.last!], // the newly added one
                    offset: CGSize(width: 50, height: yOffset),
                    scale: 1.0,
                    angle: .zero
                )
                canvasElements.append(.contact(newItem))
            }
        }
         */
        .onAppear {
            if let jsonString = UserDefaults.standard.string(forKey: "canvasTexts"),
               let jsonData = jsonString.data(using: .utf8),
               let items = try? JSONSerialization.jsonObject(with: jsonData, options: []) as? [[String: Any]] {

                let screen = UIScreen.main.bounds.size

                canvasElements = items.compactMap { dict in
                    guard
                        let type = dict["type"] as? String,
                        let idString = dict["id"] as? String,
                        let id = UUID(uuidString: idString),
                        let offsetDict = dict["offset"] as? [String: Double],
                        let scale = dict["scale"] as? Double,
                        let angle = dict["angle"] as? Double,
                        let savedScreenSize = dict["screenSize"] as? [String: Double],
                        let savedWidth = savedScreenSize["width"],
                        let savedHeight = savedScreenSize["height"]
                    else {
                        return nil
                    }

                    let offset = CGSize(
                        width: (offsetDict["width"] ?? 0) * (screen.width / savedWidth),
                        height: (offsetDict["height"] ?? 0) * (screen.height / savedHeight)
                    )

                    if type == "image",
                       let url = dict["url"] as? String {
                        let isFullWidth = dict["isFullWidth"] as? Bool ?? false
                        return .image(CanvasImageItem(
                            id: id,
                            imageURL: url,
                            offset: offset,
                            scale: scale,
                            angle: .degrees(angle),
                            isFullWidth: isFullWidth
                        ))
                    }
                    
                    if type == "contact" {
                        let label = dict["label"] as? String ?? ""
                           let value = dict["value"] as? String ?? ""
                           let iconName = dict["iconName"] as? String ?? "person.crop.circle"
                           let methodType = ContactMethodType.allCases.first(where: { $0.iconName == iconName }) ?? .custom

                           let method = ContactMethod(
                               type: methodType,
                               label: label,
                               value: value
                           )

                           return .contact(CanvasContactItem(
                               id: id,
                               method: method,
                               offset: offset,
                               scale: scale,
                               angle: .degrees(angle),
                               isFullWidth: true
                           ))
                       }
                    
                    if type == "map",
                       let annotationDicts = dict["annotations"] as? [[String: Any]] {

                        let annotations: [CanvasAnnotation] = annotationDicts.compactMap { a in
                            guard
                                let idStr = a["id"] as? String,
                                let id = UUID(uuidString: idStr),
                                let iconName = a["iconName"] as? String,
                                let colorHex = a["color"] as? String,
                                let coord = a["coordinate"] as? [String: Double],
                                let lat = coord["lat"], let lng = coord["lng"],
                                let zoom = a["zoomLevel"] as? Double
                            else { return nil }

                            return CanvasAnnotation(
                                id: id,
                                coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng),
                                title: a["title"] as? String,
                                iconName: iconName,
                                color: Color(UIColor(hex: colorHex)),
                                zoomLevel: zoom
                            )
                        }

                        return .map(CanvasMapItem(
                            id: id,
                            coordinate: annotations.first?.coordinate ?? .init(latitude: 0, longitude: 0),
                            zoomLevel: dict["zoomLevel"] as? Double ?? 0.01,
                            annotationTitle: annotations.first?.title,
                            offset: offset,
                            scale: scale,
                            angle: .degrees(angle),
                            annotations: annotations,
                            iconName: dict["iconName"] as? String ?? "mappin.circle.fill",
                            color: Color(UIColor(hex: dict["color"] as? String ?? "#FF0000")),
                            isFullWidth: dict["isFullWidth"] as? Bool ?? false
                        ))
                    }

                    if type == "text",
                       let rawContent = dict["content"] as? String,
                       let font = dict["font"] as? String,
                       let colorHex = dict["color"] as? String,
                       let alignmentStr = dict["alignment"] as? String {

                        let content = rawContent
                            .replacingOccurrences(of: "\\n", with: "\n")
                            .replacingOccurrences(of: "\\r", with: "")

                        let isBold = dict["isBold"] as? Bool ?? false

                        return .text(CanvasTextItem(
                            id: id,
                            content: content,
                            font: font,
                            color: Color(UIColor(hex: colorHex)),
                            alignment: TextAlignment(from: alignmentStr),
                            offset: offset,
                            scale: scale,
                            angle: .degrees(angle),
                            isBold: isBold  // ✅ here
                        ))
                    }

                    return nil
                }

            } else {
                print("❌ Failed to decode canvasTexts array")
            }
        }
      
    }
    
  
   
    func showContactDetailSheet(for type: ContactMethodType) {
        selectedContactType = type
    }
    
    var currentTextItem: CanvasTextItem? {
        if let id = selectedElementId,
           let element = canvasElements.first(where: { $0.id == id }),
           case .text(let t) = element {
            return t
        }
        return nil
    }
    
    struct DraggableSliderIndicator: View {
        @Binding var position: CGFloat
        @GestureState private var dragOffset: CGFloat = 0

        var body: some View {
            Circle()
                .fill(Color.primary)
                .shadow(radius: 3)
                .offset(y: position + dragOffset)
                .gesture(
                    DragGesture()
                        .updating($dragOffset) { value, state, _ in
                            state = value.translation.height
                        }
                        .onEnded { value in
                            position += value.translation.height
                        }
                )
        }
    }
    
  
    
    func addImageToCanvas(_ image: UIImage) {
        let yOffset = maxElementBottom + 50

        // Step 1: Generate filename
        let imageName = UUID().uuidString

        // Step 2: Append immediately to show local image
        let newId = UUID()
        let newImageItem = CanvasImageItem(
            id: newId,
            imageURL: "https://minitel.co.uk/images/uploads/\(imageName).png",
            localImage: image,
            offset: CGSize(width: UIScreen.main.bounds.width / 2 - (180 / 2), height: yOffset)
        )
        canvasElements.append(.image(newImageItem))
        selectedElementId = newId // ✅ immediately select
       

        // Step 3: Upload to server
        saveImageToServer(image: image, imageName: imageName) { result in
            switch result {
            case .success:
                print("✅ Image uploaded: \(imageName)")
            case .failure(let error):
                print("❌ Upload failed:", error.localizedDescription)
            }
        }
    }
    
    func fontPanel() -> some View {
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
                        UserDefaults.standard.set(font, forKey: "font")

                        // Apply to current editing text
                        if let id = selectedElementId,
                           let index = canvasElements.firstIndex(where: { $0.id == id }),
                           case .text(var t) = canvasElements[index] {
                            t.font = font
                            canvasElements[index] = .text(t)
                        }
                    }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(radius: 6)
    }

    func colorPickerPanel() -> some View {
        HStack(spacing: 12) {
            ForEach(colorOptions, id: \.self) { color in
                Circle()
                    .fill(color)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Circle()
                            .stroke(Color.black.opacity(selectedColor == color ? 1 : 0), lineWidth: 2)
                    )
                    .onTapGesture {
                        selectedColor = color

                        if let id = selectedElementId,
                           let index = canvasElements.firstIndex(where: { $0.id == id }),
                           case .text(var t) = canvasElements[index] {
                            t.color = color
                            canvasElements[index] = .text(t)
                        }
                    }
            }
            
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(radius: 6)
    }

    func menuButton(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 4) {
            Button(action: action) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundColor(.white)
                    .padding()
                    .background(Color.black.opacity(0.6))
                    .clipShape(Circle())
            }
            Text(title)
                .font(.caption)
                .foregroundColor(.primary)
        }
    }
    
    var maxElementBottom: CGFloat {
        canvasElements.map { element in
            switch element {
            case .text(let t):
                let height = estimatedTextHeight(t.content, font: t.font, scale: t.scale)
                return t.offset.height + height

            case .map(let m):
                let baseHeight: CGFloat = 300
                let height = baseHeight * m.scale
                return m.offset.height + height

            case .image(let i):
                let baseWidth: CGFloat = i.isFullWidth ? UIScreen.main.bounds.width : 180
                let imageHeight = baseWidth * 0.75 * i.scale
                return i.offset.height + imageHeight

            case .contact(let c):
                let baseHeight: CGFloat = 50 // contact row height
                let height = baseHeight * c.scale
                return c.offset.height + height
            }
        }.max() ?? 50
    }
    
    func nextAlignment(current: TextAlignment) -> TextAlignment {
        switch current {
        case .leading: return .center
        case .center: return .trailing
        case .trailing: return .leading
        default: return .center
        }
    }

    func alignmentIcon(for alignment: TextAlignment) -> String {
        switch alignment {
        case .leading: return "text.alignleft"
        case .center: return "text.aligncenter"
        case .trailing: return "text.alignright"
        default: return "text.aligncenter"
        }
    }
   
    
    
 
}

private struct DeleteCanvasItemKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var deleteCanvasItem: () -> Void {
        get { self[DeleteCanvasItemKey.self] }
        set { self[DeleteCanvasItemKey.self] = newValue }
    }
}

struct DraggableCanvasItem: View {
    @Binding var item: CanvasElement
    var isSelected: Bool
    @Environment(\.deleteCanvasItem) var deleteThisItem
    
    @GestureState private var dragOffset: CGSize = .zero
    @GestureState private var scale: CGFloat = 1.0
    @GestureState private var angle: Angle = .zero
    @FocusState.Binding var focusedTextId: UUID?
    var onMapAnnotationTap: ((CanvasMapItem) -> Void)? = nil
    @Binding var mapIdBeingEdited: MapEditSession?
    @Binding var selectedAnnotation: CanvasAnnotation?
    @State private var dynamicRegion: MKCoordinateRegion = .init()
    @AppStorage("font") private var currentFont: String = "System"
    var body: some View {
        content()
            .offset(
                x: isFullWidthImage ? 0 : currentOffset.width + (isSelected ? dragOffset.width : 0),
                y: currentOffset.height + (isSelected ? dragOffset.height : 0)
            )
            .rotationEffect(rotationForItem)
            .gesture(isSelected ? currentGesture : nil)
    }
    func customFont(name: String, size: CGFloat, isBold: Bool) -> Font {
        guard let baseFont = UIFont(name: name, size: size) else {
            return .system(size: size, weight: isBold ? .bold : .regular)
        }
        
        let traits = [UIFontDescriptor.TraitKey.weight: isBold ? UIFont.Weight.bold : UIFont.Weight.regular]
        let descriptor = baseFont.fontDescriptor.addingAttributes([.traits: traits])
        
        let finalUIFont = UIFont(descriptor: descriptor, size: size)
        return Font(finalUIFont)
    }
    @ViewBuilder
    private func content() -> some View {
        switch item {
        case .text(let text):
            ZStack(alignment: .topTrailing) {
                if text.isEditing {
                    TextEditor(text: Binding(
                        get: { text.content },
                        set: {
                            var updated = text
                            updated.content = $0
                            item = .text(updated)
                        }
                    ))
                    .font(
                        text.font == "System"
                        ? .system(size: 24 * text.scale * scale, weight: text.isBold ? .bold : .regular)
                        : customFont(name: text.font, size: 24 * text.scale * scale, isBold: text.isBold)
                    )
                    .foregroundColor(text.color)
                    .multilineTextAlignment(text.alignment)
                    .padding(.horizontal, text.alignment == .center ? 0 : 20) // ✅ add this
                    .frame(minHeight: estimatedTextHeight(text.content, font: text.font, scale: text.scale))
                    .offset(x: 0, y: 12)
                    .background(Color.clear)
                    .scrollContentBackground(.hidden)
                    .focused($focusedTextId, equals: text.id)
                    .onAppear {
                        focusedTextId = text.id
                        DispatchQueue.main.async {
                            if case .text(var updated) = item {
                                updated.font = text.font
                                updated.scale = text.scale
                                updated.color = text.color
                                updated.alignment = text.alignment
                                updated.isBold = text.isBold // ✅ ADD THIS
                                item = .text(updated)
                            }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(text.content.isEmpty ? "Tap to enter text..." : text.content)
                        .font(
                            text.font == "System"
                            ? .system(size: 24 * text.scale * scale, weight: text.isBold ? .bold : .regular)
                            : .custom(text.font, size: 24 * text.scale * scale)
                        )
                        .foregroundColor(text.content.isEmpty ? .gray : text.color)
                        .multilineTextAlignment(text.alignment)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(
                            maxWidth: UIScreen.main.bounds.width * 1.0,
                            alignment: {
                                switch text.alignment {
                                case .leading: return .leading
                                case .trailing: return .trailing
                                default: return .center
                                }
                            }()
                        )
                        .padding(.horizontal, text.alignment == .center ? 0 : 20)
                        .padding(.vertical, 20)
                        .background(Color.clear)
                        .contentShape(Rectangle()) // ✅ makes the full area interactive
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(style: StrokeStyle(lineWidth: 1, dash: [4]))
                                .foregroundColor(isSelected ? .black : .clear)
                        )
                }
                
                if isSelected {
                    HStack(spacing: 8) {
                        Button {
                            // RESET to full width and zero angle
                            if case .text(var t) = item {
                                let screenWidth = UIScreen.main.bounds.width
                                t.offset.width = 0
                                t.angle = .zero
                                item = .text(t)
                            }
                        } label: {
                            Image(systemName: "arrow.down.right.and.arrow.up.left") // match image button
                                .padding(6)
                                .foregroundColor(.black)
                                .background(Color.white)
                                .clipShape(Circle())
                                .shadow(radius: 3)
                        }
                        
                        Button {
                            deleteThisItem()
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.black)
                                .padding(6)
                                .background(Color.white)
                                .clipShape(Circle())
                                .shadow(radius: 3)
                        }
                    }
                    .offset(x: -10, y: 10)
                }
            }
        case .map(let mapItem):
            
            ZStack(alignment: .topTrailing) {
                Map(
                    coordinateRegion: $dynamicRegion,
                    interactionModes: []
                )
                .frame(width: UIScreen.main.bounds.width, height: 300)
                .background(Color.gray.opacity(0.1))
                .onAppear {
                    if case .map(let mapItem) = item {
                        dynamicRegion = computeBoundingRegion(for: mapItem.annotations)
                    }
                }
                .onChange(of: mapItem.annotations) { updated in
                    dynamicRegion = computeBoundingRegion(for: updated)
                }
                .overlay(
                    GeometryReader { geo in
                        ZStack {
                            ForEach(mapItem.annotations) { annotation in
                                if let projectedPoint = geoPoint(for: annotation.coordinate, in: geo.frame(in: .local).size, region: mapItem) {
                                    Button(action: {
                                        print("✅ Tapped annotation: \(annotation.title ?? "")")
                                        selectedAnnotation = annotation
                                    }) {
                                        Image(systemName: annotation.iconName)
                                            .font(.title)
                                            .foregroundColor(annotation.color)
                                            .frame(width: 44, height: 44)
                                    }
                                    .position(projectedPoint)
                                }
                            }
                        }
                    }
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4]))
                        .foregroundColor(isSelected ? .black : .clear)
                )
                .padding(.leading, -5)
                .scaleEffect(mapItem.scale)
                
                // ⚙️ Action buttons
                if isSelected {
                    HStack(spacing: 8) {
                        Button {
                            mapIdBeingEdited = MapEditSession(id: mapItem.id)
                        } label: {
                            Image(systemName: "plus")
                                .foregroundColor(.black)
                                .padding(6)
                                .background(Color.white)
                                .clipShape(Circle())
                                .shadow(radius: 3)
                        }
                        
                        Button {
                            if case .map(var m) = item {
                                m.isFullWidth.toggle()
                                m.offset.width = m.isFullWidth ? 0 : -65
                                m.scale = 1.0
                                m.angle = .zero
                                item = .map(m)
                            }
                        } label: {
                            Image(systemName: mapItem.isFullWidth
                                  ? "arrow.down.right.and.arrow.up.left"
                                  : "arrow.up.left.and.arrow.down.right")
                            .foregroundColor(.black)
                            .padding(6)
                            .background(Color.white)
                            .clipShape(Circle())
                            .shadow(radius: 3)
                        }
                        
                        Button {
                            deleteThisItem()
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.black)
                                .padding(6)
                                .background(Color.white)
                                .clipShape(Circle())
                                .shadow(radius: 3)
                        }
                    }
                    .padding(6)
                    .offset(x: -16, y: 16)
                }
            }
            .offset(x: mapItem.isFullWidth ? 5 : -65)
            
        case .contact(let contact):
            ZStack(alignment: .topTrailing) {
                HStack(spacing: 12) {
                    Image(systemName: contact.method.type.iconName)
                        .foregroundColor(.primary)
                    
                    Text(contact.method.value)
                        .foregroundColor(.primary)
                        .font(currentFont == "System" ? .system(size: 18) : .custom(currentFont, size: 18))
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .foregroundColor(.gray)
                }
                .padding()
                .onTapGesture {
                    openContactAction(for: contact.method)
                }
                .frame(
                    width: contact.isFullWidth ? UIScreen.main.bounds.width : nil, // ✅ full screen width if true
                    alignment: .leading
                )
                .background(Color.clear)
                .contentShape(Rectangle())
                .cornerRadius(12)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(style: StrokeStyle(lineWidth: 1, dash: [4]))
                        .foregroundColor(isSelected ? .black : .clear)
                )
                .scaleEffect(contact.scale)
            

                  if isSelected {
                      HStack(spacing: 8) {
                          Button {
                              if case .contact(var c) = item {
                                  c.offset.width = 0
                                  c.angle = .zero
                                  item = .contact(c)
                              }
                          } label: {
                              Image(systemName: "arrow.down.right.and.arrow.up.left")
                                  .padding(6)
                                  .foregroundColor(.black)
                                  .background(Color.white)
                                  .clipShape(Circle())
                                  .shadow(radius: 3)
                          }

                          Button {
                              deleteThisItem()
                          } label: {
                              Image(systemName: "trash")
                                  .foregroundColor(.black)
                                  .padding(6)
                                  .background(Color.white)
                                  .clipShape(Circle())
                                  .shadow(radius: 3)
                          }
                      }
                      .offset(x: -10, y: 10)
                  }
              
          }
        case .image(let imageItem):
            ZStack(alignment: .topTrailing) {
                let imageView: some View = {
                    if let local = imageItem.localImage {
                        return AnyView(
                            Image(uiImage: local)
                                .resizable()
                        )
                    } else {
                        return AnyView(
                            KFImage(URL(string: imageItem.imageURL))
                                .resizable()
                        )
                    }
                }()
                
                imageView
                    .scaledToFit()
                    .frame(width: imageItem.isFullWidth ? UIScreen.main.bounds.width : 180 * imageItem.scale * scale)
                    .padding(.horizontal, imageItem.isFullWidth ? 0 : 8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(style: StrokeStyle(lineWidth: 1, dash: [4]))
                            .foregroundColor(isSelected ? .black : .clear)
                    )
                
                if isSelected {
                    HStack(spacing: 8) {
                        Button {
                            toggleFullWidth()
                        } label: {
                            Image(systemName: imageItem.isFullWidth
                                  ? "arrow.down.right.and.arrow.up.left"
                                  : "arrow.up.left.and.arrow.down.right")
                            .padding(6)
                            .background(Color.white)
                            .clipShape(Circle())
                            .shadow(radius: 3)
                        }
                        
                        Button {
                            deleteThisItem()
                        } label: {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                                .padding(6)
                                .background(Color.white)
                                .clipShape(Circle())
                                .shadow(radius: 3)
                        }
                    }
                    .offset(x: -10, y: 10)
                }
            }
        }
    }
    
    func toggleFullWidth() {
        switch item {
        case .image(var i):
            i.isFullWidth.toggle()
            if i.isFullWidth {
                i.angle = .zero
                i.offset.width = 0
                i.scale = 1.0
            }
            item = .image(i)
            
        case .map(var m):
            m.isFullWidth.toggle()
            if m.isFullWidth {
                m.angle = .zero
                m.offset.width = 0
                m.scale = 1.0
            }
            item = .map(m)
            
        default:
            break
        }
    }
    
    
    
    private var rotationForItem: Angle {
        switch item {
        case .text, .image:
            return currentAngle + (isSelected ? angle : .zero)
        case .map:
            return .zero // disable rotation for maps
        case .contact:
            return currentAngle + (isSelected ? angle : .zero)
            // Or use `.zero` if you want to prevent contact rotation too
        }
    }
    
    private var currentGesture: AnyGesture<Void> {
        if isFullWidthImage {
            return AnyGesture(verticalDragOnly.map { _ in () })
        } else {
            return AnyGesture(combinedGesture.map { _ in () })
        }
    }
    
    private var verticalDragOnly: some Gesture {
        DragGesture()
            .updating($dragOffset) { value, state, _ in
                state = CGSize(width: 0, height: value.translation.height)
            }
            .onEnded { value in
                if case .image(var i) = item {
                    i.offset.height += value.translation.height
                    item = .image(i)
                }
            }
    }
    
    private var isFullWidthImage: Bool {
        if case .image(let i) = item {
            return i.isFullWidth
        }
        return false
    }
    
    private var currentOffset: CGSize {
        switch item {
        case .text(let t): return t.offset
        case .image(let i): return i.offset
        case .map(let m): return m.offset
        case .contact(let c): return c.offset
        }
    }

    private var currentAngle: Angle {
        switch item {
        case .text(let t): return t.angle
        case .image(let i): return i.angle
        case .map(let m): return m.angle
        case .contact(let c): return c.angle
        }
    }
    var combinedGesture: some Gesture {
        SimultaneousGesture(
            SimultaneousGesture(
                DragGesture()
                    .updating($dragOffset) { value, state, _ in
                        state = value.translation
                    }
                    .onEnded { value in
                        switch item {
                        case .text(var t):
                            t.offset.width += value.translation.width
                            t.offset.height += value.translation.height
                            item = .text(t)
                        case .image(var i):
                            i.offset.width += value.translation.width
                            i.offset.height += value.translation.height
                            item = .image(i)
                        case .map(var m):
                            m.offset.width += value.translation.width
                            m.offset.height += value.translation.height
                            item = .map(m)
                        case .contact(var c):
                            c.offset.width += value.translation.width
                            c.offset.height += value.translation.height
                            item = .contact(c)
                        }
                    },
                MagnificationGesture()
                    .updating($scale) { value, state, _ in
                        state = value
                    }
                    .onEnded { value in
                        switch item {
                        case .text(var t):
                            t.scale *= value
                            item = .text(t)
                        case .image(var i):
                            i.scale *= value
                            item = .image(i)
                        case .map(var m):
                            m.scale *= value
                            item = .map(m)
                        case .contact(var c):
                            c.scale *= value
                            item = .contact(c)
                        }
                    }
            ),
            RotationGesture()
                .updating($angle) { value, state, _ in
                    state = value
                }
                .onEnded { value in
                    switch item {
                    case .text(var t):
                        t.angle += value
                        item = .text(t)
                    case .image(var i):
                        i.angle += value
                        item = .image(i)
                    case .map(var m):
                        m.angle += value
                        item = .map(m)
                    case .contact(var c):
                        c.angle += value
                        item = .contact(c)
                    }
                }
        )
    }
}






struct MiniCanvasPreviewView: View {
    let imageURL: URL? = URL(string: "https://via.placeholder.com/300")
    let localImage: UIImage? = nil
    let title: String = "My MiniApp"
    let subtitle: String = "This is a quick preview of what your card will look like."

    var body: some View {
        VStack(spacing: 16) {
            // 👇 Card preview at top
            MiniAppClipCard(
                imageURL: imageURL,
                localImage: localImage,
                title: title,
                subtitle: subtitle,
                onOpenTapped: {
                    print("Open tapped")
                }
            )
            .padding(.horizontal)
            .padding(.top, 20)

            // 👇 Approval message
            Text("Your custom MINI card will go live within 24–48 hours once Apple approves it. Until then, a default card will be shown.")
                .font(.footnote)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()

            // 👇 Two side-by-side action buttons
            HStack(spacing: 12) {
                Button("Save Draft") {
                    print("Save Draft tapped")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Color.gray.opacity(0.2))
                .foregroundColor(.primary)
                .cornerRadius(12)

                Button("Share") {
                    print("Share tapped")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Color.accentColor)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
        .navigationTitle("New MINI")
        .navigationBarTitleDisplayMode(.inline)
    }
}





