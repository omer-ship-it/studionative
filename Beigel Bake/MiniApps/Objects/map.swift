import SwiftUI
import MapKit

struct MapPin: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
}

class SearchCompleterDelegateWrapper: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var suggestions: [MKLocalSearchCompletion] = []

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        DispatchQueue.main.async {
            self.suggestions = completer.results
        }
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        print("❌ Search completer failed: \(error.localizedDescription)")
    }
}

struct MapPickerView: View {
    @Environment(\.dismiss) var dismiss

    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 51.5014, longitude: -0.1419), // Buckingham Palace
        span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
    )

    @State private var annotationTitle = "👑 Buckingham Palace"

    @State private var searchText = ""
   
   
    @State private var selectedIcon: String = "mappin.circle.fill"

    @StateObject private var completerDelegate = SearchCompleterDelegateWrapper()
    @State private var completer = MKLocalSearchCompleter()
    @State private var selectedColor: Color = .black
    var onConfirm: (CanvasAnnotation) -> Void
    @State private var zoomLevel: Double = 0.02 // initial zoom
    @State private var selectedSuggestion: MKLocalSearchCompletion? = nil

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                searchBar
                suggestionsList
                annotationTitleField
                iconPicker
                zoomSlider
                mapView
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Add") {
                        let annotation = CanvasAnnotation(
                            id: UUID(),
                            coordinate: region.center,
                            title: annotationTitle,
                            iconName: selectedIcon,
                            color: selectedColor,
                            zoomLevel: region.span.latitudeDelta
                        )
                        onConfirm(annotation)
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            completer.delegate = completerDelegate
        }
        .onChange(of: searchText) { newValue in
            completer.queryFragment = newValue
        }
    }

    private var searchBar: some View {
        TextField("Search for a place", text: $searchText)
            .padding(12)
            .background(Color(.systemGray6))
            .cornerRadius(8)
            .padding()
    }

    private var suggestionsList: some View {
        List(completerDelegate.suggestions, id: \.self) { suggestion in
            VStack(alignment: .leading) {
                Text(suggestion.title).fontWeight(.semibold)
                if !suggestion.subtitle.isEmpty {
                    Text(suggestion.subtitle).font(.caption).foregroundColor(.gray)
                }
            }
            .onTapGesture {
                selectedSuggestion = suggestion
                searchText = suggestion.title

                // Hide keyboard right away for better UX
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)

                // Perform the actual search, then clear suggestions
                searchForLocation(completion: suggestion) {
                    completerDelegate.suggestions = []
                }
            }
        }
        .listStyle(PlainListStyle())
        .frame(height: completerDelegate.suggestions.isEmpty ? 0 : 150)
    }

    private var annotationTitleField: some View {
        TextField("Annotation title", text: $annotationTitle)
            .textFieldStyle(RoundedBorderTextFieldStyle())
            .padding(.horizontal)
    }

 

    private var iconPicker: some View {
        HStack(spacing: 16) {
            ForEach(["mappin", "mappin.circle.fill", "star.fill", "flag.fill"], id: \.self) { icon in
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(selectedColor)
                    .padding(6)
                    .background(
                        Circle()
                            .strokeBorder(selectedIcon == icon ? selectedColor : .clear, lineWidth: 2)
                    )
                    .onTapGesture {
                        selectedIcon = icon
                    }
            }

            // Color picker at the end
            ColorPicker("", selection: $selectedColor, supportsOpacity: false)
                .labelsHidden()
                .frame(width: 30, height: 30)
                .clipShape(Circle())
        }
        .padding()
    }

    private var zoomSlider: some View {
        HStack {
           
            Slider(value: $zoomLevel, in: 0.002...0.1, step: 0.001)
                .padding(.horizontal)
                .onChange(of: zoomLevel) { newZoom in
                    region.span = MKCoordinateSpan(latitudeDelta: newZoom, longitudeDelta: newZoom)
                }
        }
        .padding()
    }

    private var mapView: some View {
        Map(
            coordinateRegion: $region,
            interactionModes: [.all],
            annotationItems: [MapPin(coordinate: region.center)]
        ) { pin in
            MapAnnotation(coordinate: pin.coordinate) {
                Image(systemName: selectedIcon)
                    .font(.title)
                    .foregroundColor(selectedColor)
            }
        }
       
        .edgesIgnoringSafeArea(.bottom)
    }
    func searchForLocation(completion: MKLocalSearchCompletion, onComplete: @escaping () -> Void = {}) {
        let request = MKLocalSearch.Request(completion: completion)
        MKLocalSearch(request: request).start { response, _ in
            if let coordinate = response?.mapItems.first?.placemark.coordinate {
                region.center = coordinate
                annotationTitle = completion.title
                zoomLevel = 0.02
                region.span = MKCoordinateSpan(latitudeDelta: zoomLevel, longitudeDelta: zoomLevel)
            }

            // Now that location is handled, call completion
            onComplete()
        }
    }
}

enum MapStyleOption: String, CaseIterable, Hashable {
    case standard
    case imagery
    case hybrid

    var style: MapStyle {
        switch self {
        case .standard: return .standard
        case .imagery: return .imagery
        case .hybrid: return .hybrid
        }
    }

    var title: String {
        switch self {
        case .standard: return "Standard"
        case .imagery: return "Satellite"
        case .hybrid: return "Hybrid"
        }
    }
}

struct CanvasMapItem: Identifiable {
    let id: UUID
    var coordinate: CLLocationCoordinate2D
    var zoomLevel: Double
    var annotationTitle: String?
    var offset: CGSize
    var scale: CGFloat
    var angle: Angle
    var annotations: [CanvasAnnotation]
    var iconName: String = "mappin.circle.fill"
    var color: Color = .red
    var isFullWidth: Bool = false
}

struct CanvasAnnotation: Identifiable, Equatable {
    let id: UUID
    let coordinate: CLLocationCoordinate2D
    var title: String?
    var iconName: String
    var color: Color
    var zoomLevel: Double

    static func == (lhs: CanvasAnnotation, rhs: CanvasAnnotation) -> Bool {
        lhs.id == rhs.id
    }
}

extension CanvasMapItem: Equatable {
    static func == (lhs: CanvasMapItem, rhs: CanvasMapItem) -> Bool {
        lhs.id == rhs.id
    }
}
struct MapEditSession: Identifiable {
    let id: UUID
}

func computeBoundingRegion(for annotations: [CanvasAnnotation]) -> MKCoordinateRegion {
    guard !annotations.isEmpty else {
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 51.5014, longitude: -0.1419),
            span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
        )
    }

    let latitudes = annotations.map { $0.coordinate.latitude }
    let longitudes = annotations.map { $0.coordinate.longitude }

    let minLat = latitudes.min() ?? 0
    let maxLat = latitudes.max() ?? 0
    let minLng = longitudes.min() ?? 0
    let maxLng = longitudes.max() ?? 0

    let latDelta = max(maxLat - minLat, 0.005) * 1.5
    let lngDelta = max(maxLng - minLng, 0.005) * 1.5

    // ✅ Shift center latitude UP by ~15% of the span to create top padding
    let center = CLLocationCoordinate2D(
        latitude: (minLat + maxLat) / 2 + (latDelta * 0.15),
        longitude: (minLng + maxLng) / 2
    )

    return MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lngDelta))
}

func geoPoint(for coordinate: CLLocationCoordinate2D, in size: CGSize, region: CanvasMapItem) -> CGPoint? {
    let center = region.coordinate
    let span = region.zoomLevel
    
    let x = (coordinate.longitude - center.longitude) / span * Double(size.width) + Double(size.width) / 2
    let y = (center.latitude - coordinate.latitude) / span * Double(size.height) + Double(size.height) / 2
    
    return CGPoint(x: x, y: y)
}

func boundingRegion(for annotations: [CanvasAnnotation]) -> MKCoordinateRegion {
    guard !annotations.isEmpty else {
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 51.5014, longitude: -0.1419),
            span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
        )
    }

    let latitudes = annotations.map { $0.coordinate.latitude }
    let longitudes = annotations.map { $0.coordinate.longitude }

    let minLat = latitudes.min() ?? 0
    let maxLat = latitudes.max() ?? 0
    let minLng = longitudes.min() ?? 0
    let maxLng = longitudes.max() ?? 0

    let center = CLLocationCoordinate2D(
        latitude: (minLat + maxLat) / 2,
        longitude: (minLng + maxLng) / 2
    )

    let span = MKCoordinateSpan(
        latitudeDelta: max(maxLat - minLat, 0.005) * 1.5,
        longitudeDelta: max(maxLng - minLng, 0.005) * 1.5
    )

    return MKCoordinateRegion(center: center, span: span)
}

struct AnnotationEditorView: View {
    let annotation: CanvasAnnotation
    var onClose: () -> Void

    @State private var title: String
    @State private var subtitle: String = ""
    @State private var getDirections: Bool = true // ✅ default checked
    @State private var showMapOptions: Bool = false

    init(annotation: CanvasAnnotation, onClose: @escaping () -> Void) {
        self.annotation = annotation
        self.onClose = onClose
        _title = State(initialValue: annotation.title ?? "Lat: \(annotation.coordinate.latitude), Lon: \(annotation.coordinate.longitude)")
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .appFont(size: 18, weight: .regular)
                        .foregroundColor(.primary)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color.white)
                .cornerRadius(12)
                Spacer()
            }
            .padding(.horizontal)

            // Checkbox
            HStack {
                Button(action: {
                    getDirections.toggle()
                }) {
                    HStack {
                        Image(systemName: getDirections ? "checkmark.square.fill" : "square")
                        Text("Directions")
                        .appFont(size: 16, weight: .regular)
                    }
                    .foregroundColor(getDirections ? .primary : .gray)
                    .padding(10)
                    .background(getDirections ? Color(.systemBackground) : Color.clear)
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.horizontal)

            // Show Location Row
            Button {
                if getDirections {
                    showMapOptions = true
                }
            } label: {
                HStack {
                    Text("Show Location")
                    .appFont(size: 16, weight: .regular)
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .padding()
                .background(getDirections ? Color(.systemBackground) : Color.clear)
                .foregroundColor(getDirections ? .primary : .gray)
                .cornerRadius(10)
            }
            .padding(.horizontal)

            
            .font(.footnote)
            .foregroundColor(.secondary)

           
        }
        .frame(maxWidth: .infinity)
        .frame(height: 300) // ✅ consistent sheet height
        .padding()
        .confirmationDialog("Open Location In", isPresented: $showMapOptions, titleVisibility: .visible) {
            Button("Open in Apple Maps") {
                openInAppleMaps()
            }
            Button("Open in Google Maps") {
                openInGoogleMaps()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Map Links
    func openInGoogleMaps() {
        let lat = annotation.coordinate.latitude
        let lng = annotation.coordinate.longitude
        let url = URL(string: "comgooglemaps://?q=\(lat),\(lng)&zoom=14")
        let fallback = URL(string: "https://www.google.com/maps?q=\(lat),\(lng)")
        if let url = url, UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else if let fallback = fallback {
            UIApplication.shared.open(fallback)
        }
    }

    func openInAppleMaps() {
        let placemark = MKPlacemark(coordinate: annotation.coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = title
        mapItem.openInMaps()
    }
}
