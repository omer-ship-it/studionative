import SwiftUI
import CoreLocation
import Combine

struct AddressView: View {
    @Environment(\.dismiss) var dismiss
    @FocusState private var focusedField: Field?
    @ObservedObject var viewModel: AddressViewModel
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        NavigationView {
            VStack {
                // Postcode / Address Input
                InputView(
                    label: "Postcode or Address ",
                    text: $viewModel.postcode,
                    focused: $focusedField,
                    equals: .postcode
                )
                .onChange(of: viewModel.postcode) { newValue in
                    if viewModel.didSelectResult {
                        viewModel.didSelectResult = false
                    } else if newValue.isEmpty {
                        viewModel.searchResults = []
                    } else {
                        viewModel.searchForAddress()
                    }
                }
                .autocapitalization(.allCharacters)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 5)
                
                // Continue button if user has selected a result
               
                
                // Hidden NavigationLink to address details
                NavigationLink(
                    destination: AddressDetails(viewModel: viewModel),
                    isActive: $viewModel.navigateToAddress2
                ) {
                    EmptyView()
                }
                
                // Show autocomplete results if user hasn't confirmed a result yet
                if !viewModel.didSelectResult {
                    searchResultsView
                        .padding(.top, 10)
                }
                
                Spacer()
            }
            .padding()
            .toolbarBackground(.white, for: .navigationBar)
            .navigationBarTitle("", displayMode: .inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Enter your postcode ")
                        .appFont(size: 18, weight: .semibold)
                        .foregroundColor(getColor(forKey: "textColor", defaultColor: .black))
                }
            }
            .navigationBarItems(
                leading: Button(action: { dismiss() }) {
                    Image(systemName: "chevron.left")
                        .foregroundColor(.primary)
                }
            )
            .navigationBarBackButtonHidden(true)
            .onAppear { setNavigationBarAppearance() }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(colorScheme == .dark ? .white : .black)
    }
    
    // Customize nav bar for a transparent background
    private func setNavigationBarAppearance() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
        UINavigationBar.appearance().standardAppearance = appearance
    }

    // Autocomplete list
    private var searchResultsView: some View {
        VStack(spacing: 10) {
            ForEach(viewModel.searchResults, id: \.self) { result in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color(UIColor.systemBackground))
                    
                    HStack {
                        Image(systemName: "location.fill")
                            .foregroundColor(getColor(forKey: "textColor", defaultColor: .black))
                            .padding(.trailing, 5)
                        
                        Text(result.description
                            .replacingOccurrences(of: ", UK", with: "")
                            .replacingOccurrences(of: "London ", with: "")
                            .replacingOccurrences(of: ", London", with: "")
                        )
                            .foregroundColor(getColor(forKey: "textColor", defaultColor: .black))
                    }
                    .padding(.horizontal)
                }
                .frame(height: 40)
                .onTapGesture {
                    viewModel.handleSearchResultTap(result)
                }
            }
        }
        .alert(isPresented: $viewModel.showAlert) {
            Alert(
                title: Text("Location Out of Range"),
                message: Text(viewModel.alertMessage),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}

struct AddressDetails: View {
    @FocusState private var focusedField: Field?
    @Environment(\.presentationMode) var presentationMode
    @ObservedObject var viewModel: AddressViewModel
    @State private var selectedLanguage = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
    @Environment(\.colorScheme) var colorScheme
    let hidePostcode: Bool = (shopId == "47")
    
    var body: some View {
        Group {
            ZStack(alignment: .bottom) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 12) {
                        
                        // MARK: - Section Title
                        SectionTitle(text: minitel ? "Room details" : "Delivery details")
                        
                        // If not in minitel mode, show Postcode & Street fields
                        if !minitel {
                            if !hidePostcode {
                                InputView(
                                    label: "Postcode",
                                    text: $viewModel.postcode,
                                    focused: $focusedField,
                                    equals: .postcode
                                )
                                .disabled(true)
                                .padding(.horizontal, 5)
                            }
                            
                            InputView(
                                label: "Street",
                                text: $viewModel.street,
                                focused: $focusedField,
                                equals: .street,
                                showError: binding(for: .street)
                            )
                            .padding(.horizontal, 5)
                        }
                        
                        InputView(
                            label: minitel ? "Room number" : "Building name / number",
                            text: $viewModel.building,
                            focused: $focusedField,
                            equals: .building,
                            showError: binding(for: .building)
                        )
                        .padding(.horizontal, 5)
                        
                        // MARK: - Contact details
                        SectionTitle(text: "Contact details")
                        
                        contactInputs
                            .padding(.horizontal, 5)
                        
                        // If not in minitel mode, show optional floor / instructions
                        if !minitel {
                            SectionTitle(text: "Optional")
                                .padding(.top, 10)
                            
                            HStack(spacing: 10) {
                                InputView(
                                    label: "Floor",
                                    text: $viewModel.floor,
                                    focused: $focusedField,
                                    equals: .floor
                                )
                                .padding(.horizontal, 5)
                                
                                InputView(
                                    label: "Apartment",
                                    text: $viewModel.apartment,
                                    focused: $focusedField,
                                    equals: .apartment
                                )
                                .padding(.horizontal, 5)
                            }
                            
                            InputView(
                                label: "Other instructions for the courier",
                                text: $viewModel.instructions,
                                focused: $focusedField,
                                equals: .instructions
                            )
                            .padding(.horizontal, 5)
                        }
                    }
                    .padding(.horizontal)
                    .onAppear(perform: setupViewModel)
                    .modifier(ShakeEffect(animatableData: viewModel.shakeTrigger))
                }
                .padding(.bottom, 100)
                
                saveButton
            }
            .accentColor(getDarkMode() ? .white : .black)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(toolbarTitle)
                        .appFont(size: 18, weight: .semibold)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.white, for: .navigationBar)
        }
    }
    
    // MARK: - Title in Navigation Bar
    private var toolbarTitle: String {
        minitel ? "Add room detail" : "\(viewModel.postcode) "
    }
    
    struct ShakeEffect: GeometryEffect {
        var amount: CGFloat = 10
        var shakesPerUnit = 3
        var animatableData: CGFloat

        func effectValue(size: CGSize) -> ProjectionTransform {
            ProjectionTransform(
                CGAffineTransform(translationX:
                    amount * sin(animatableData * .pi * CGFloat(shakesPerUnit)),
                    y: 0)
            )
        }
    }
    
    // MARK: - Contact Inputs
    private var contactInputs: some View {
        Group {
            InputView(
                label: "Name",
                text: $viewModel.name,
                focused: $focusedField,
                equals: .name,
                showError: binding(for: .name)
            )
            InputView(
                label: "Phone",
                text: $viewModel.phone,
                focused: $focusedField,
                equals: .phone,
                showError: binding(for: .phone)
            )
            .keyboardType(.phonePad)
            
            // If user has no stored email, or an unrecognized email, show email field
            let userEmail = UserDefaults.standard.string(forKey: "uEmail")
            if userEmail == nil || (userEmail?.count ?? 0) > 20 {
                InputView(
                    label: "Email",
                    text: $viewModel.email,
                    focused: $focusedField,
                    equals: .email,
                    showError: binding(for: .email)
                )
                .keyboardType(.emailAddress)
                .autocapitalization(.none)
                .disableAutocorrection(true)
            }
        }
    }
    
    // MARK: - Save Button
    private var saveButton: some View {
        Button(action: { saveAddress() }) {
            ZStack {
                Text(minitel ? "Update" : "Save address ")
                    .appFont(size: 16, weight: .bold)
                    .frame(maxWidth: .infinity)
                    .opacity(viewModel.isLoading ? 0 : 1)
                
                if viewModel.isLoading {
                    CustomSpinner()
                }
            }
            .frame(height: 60)
            .background(getDarkMode() ? Color.blue : getColor(forKey: "buttonColor", defaultColor: .black))
            .foregroundColor(
                colorScheme == .dark
                ? Color(hex: "#242523")
                : getColor(forKey: "buttonTextColor", defaultColor: .white)
            )
            .cornerRadius(8)
            .padding(.horizontal)
            .padding(.bottom, 10)
        }
        .disabled(viewModel.isLoading)
    }
    
    // MARK: - Save Logic
    private func saveAddress() {
        viewModel.fieldErrors = [:]

        // Validate mandatory fields
        if viewModel.street.isEmpty { viewModel.fieldErrors[.street] = true }
        if viewModel.name.isEmpty { viewModel.fieldErrors[.name] = true }
        if viewModel.phone.count < 9 { viewModel.fieldErrors[.phone] = true }
        if !hidePostcode && viewModel.postcode.isEmpty {
            viewModel.fieldErrors[.postcode] = true
        }
        // Validate email if not stored
        if UserDefaults.standard.string(forKey: "uEmail") == nil, viewModel.email.isEmpty {
            viewModel.fieldErrors[.email] = true
        }

        // If validation fails, trigger shake and stop here
        guard viewModel.fieldErrors.isEmpty else {
            withAnimation(.default) {
                viewModel.shakeTrigger += 1
              
            }
            return
        }

        // If validation passes, proceed
       
        viewModel.saveAddress()
    }
    
    // MARK: - Helpers
    private func setupViewModel() {
        if minitel {
            viewModel.postcode = getPostcode()
            viewModel.street = getAddress()
        }
    }
    
    private func binding(for field: Field) -> Binding<Bool> {
        Binding(
            get: { viewModel.fieldErrors[field] ?? false },
            set: { viewModel.fieldErrors[field] = $0 }
        )
    }
}

// MARK: - SectionTitle for clarity
struct SectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .foregroundColor(
                getDarkMode()
                ? Color.blue
                : getColor(forKey: "textColor", defaultColor: .black)
            )
            .appFont(size: 16, weight: .semibold)
            .padding(.top, 10)
    }
}

class AddressViewModel: ObservableObject {
    @Published var cancellables = Set<AnyCancellable>()
    @Published var didSelectResult = false
    @Published var street = ""
    @Published var postcode = ""
    @Published var building = ""
    @Published var name = ""
    @Published var phone = ""
    @Published var email = ""
    @Published var floor = ""
    @Published var apartment = ""
    @Published var instructions = ""
    @Published var searchResults: [Prediction] = []
    @Published var navigateToAddress2 = false
    @Published var addressCoordinate = CLLocation(latitude: 0.0, longitude: 0.0)
    @Published var coordinates: CLLocationCoordinate2D?
    @Published var fieldErrors: [Field: Bool] = [:]
    @Published var city = ""
    @Published var showAlert = false
    @Published var alertMessage = ""
    @Published var isLoading = false
    @Published var shakeTrigger: CGFloat = 0
    
    let userId = UserDefaults.standard.string(forKey: "cid") ?? ""
    var onSave: (Address) -> Void
    
    init(onSave: @escaping (Address) -> Void = { _ in }) {
        self.onSave = onSave
    }
    
    // MARK: - Google Places Types

    struct GooglePlacesResponse: Decodable {
        let predictions: [Prediction]
    }

    struct Prediction: Decodable, Hashable {
        let description: String
        let place_id: String
    }

    struct GooglePlaceDetailsResponse: Decodable {
        let result: PlaceResult?
    }

    struct PlaceResult: Decodable {
        let address_components: [AddressComponent]?
        let geometry: Geometry?
    }

    struct AddressComponent: Decodable {
        let long_name: String
        let types: [String]
    }

    struct Geometry: Decodable {
        let location: Location
    }

    struct Location: Decodable {
        let lat: Double
        let lng: Double
    }

    // MARK: - Searching
    
    /// Called when user types a postcode or partial address
    func searchForAddress() {
        let query = postcode.replacingOccurrences(of: " ", with: "+")
        let urlString = """
        https://maps.googleapis.com/maps/api/place/autocomplete/json?input=\(query)&location=32.0853,34.7818&radius=50000&key=AIzaSyCRMAfQhTSj3SdwTs_npaciMPom7zsEAwo
        """
        guard let url = URL(string: urlString) else { return }

        URLSession.shared.dataTaskPublisher(for: url)
            .map(\.data)
            .decode(type: GooglePlacesResponse.self, decoder: JSONDecoder())
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { _ in
                // If there's an error, you could handle it here if needed
            }, receiveValue: { response in
                self.searchResults = response.predictions
            })
            .store(in: &cancellables)
    }

    /// Called when user taps a search result from the autocomplete list
    func handleSearchResultTap(_ result: Prediction) {
        let urlString = """
            https://maps.googleapis.com/maps/api/place/details/json?place_id=\(result.place_id)&key=AIzaSyCRMAfQhTSj3SdwTs_npaciMPom7zsEAwo
            """
        guard let url = URL(string: urlString) else { return }
        
        let maxDistanceString = UserDefaults.standard.string(forKey: "maxDistance") ?? "20"
        let maxDistance = Double(maxDistanceString) ?? 20.0

        URLSession.shared.dataTaskPublisher(for: url)
            .map(\.data)
            .decode(type: GooglePlaceDetailsResponse.self, decoder: JSONDecoder())
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { _ in
                // If there's an error, handle it or log it here
            }, receiveValue: { details in
                if let addressComponents = details.result?.address_components,
                   let location = details.result?.geometry?.location {
                    
                    let distance = self.calculateDistanceInMiles(
                        lat1: getLat(), lon1: getLng(),
                        lat2: location.lat, lon2: location.lng
                    )
                    
                    // If the chosen place is out of range, show an alert
                    if distance > maxDistance {
                        self.alertMessage = "We currently offer service within a \(maxDistanceString)-mile radius. Please choose a closer location."
                        self.showAlert = true
                    } else {
                        // Extract relevant components
                        self.postcode = addressComponents
                            .first(where: { $0.types.contains("postal_code") })?
                            .long_name ?? ""
                        self.street = addressComponents
                            .first(where: { $0.types.contains("route") })?
                            .long_name ?? ""
                        self.city = addressComponents
                            .first(where: { $0.types.contains("locality") })?
                            .long_name ?? ""
                        self.coordinates = CLLocationCoordinate2D(latitude: location.lat, longitude: location.lng)
                        self.addressCoordinate = CLLocation(latitude: location.lat, longitude: location.lng)
                        
                        // Save lat/lng in user defaults if needed
                        UserDefaults.standard.set("\(location.lat)", forKey: "lat")
                        UserDefaults.standard.set("\(location.lng)", forKey: "lng")
                        
                        self.didSelectResult = true
                        self.searchResults = []

                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            self.navigateToAddress2 = true
                        }
                    }
                }
            })
            .store(in: &self.cancellables)
    }
    
    // MARK: - Validation/Save
    
    /// Called when user taps "Save address" or "Update" in AddressDetails
    func saveAddress() {
        isLoading = true
        
        let address = Address(
            street: street,
            building: building,
            postcode: postcode.replacingOccurrences(of: "London ", with: ""),
            name: name,
            phone: phone,
            email: email,
            lat: addressCoordinate.coordinate.latitude,
            lng: addressCoordinate.coordinate.longitude
        )
        
        sendAddressToServer(address) {
            self.onSave(address)
        }
        
        // Simulate a short delay to show any spinners
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            self.isLoading = false
        }
    }

    /// Actually sends the address to your backend, then calls onDismiss
    private func sendAddressToServer(_ address: Address, onDismiss: @escaping () -> Void) {
        guard let baseUrl = URL(string: "https://minitel.co.uk/https/request") else {
            print("Invalid base URL for saving address.")
            return
        }
        
        var components = URLComponents(url: baseUrl, resolvingAgainstBaseURL: false)!
        var queryItems = [
            URLQueryItem(name: "command",  value: "saveAddress"),
            URLQueryItem(name: "cid",      value: userId),
            URLQueryItem(name: "name",     value: address.name),
            URLQueryItem(name: "phone",    value: address.phone),
            URLQueryItem(name: "email",    value: address.email),
            URLQueryItem(name: "postcode", value: address.postcode),
            URLQueryItem(name: "lat",      value: "\(address.lat)"),
            URLQueryItem(name: "long",     value: "\(address.lng)")
        ]
        
        // Update user defaults with name/email
        UserDefaults.standard.set(address.name, forKey: "uName")
        if !address.email.isEmpty {
            UserDefaults.standard.set(address.email, forKey: "uEmail")
        }
        
        var instructionsText = instructions
        if !floor.isEmpty {
            instructionsText += " Floor \(floor)"
        }
        if !apartment.isEmpty {
            instructionsText += " Apt \(apartment)"
        }
        
        queryItems.append(
            URLQueryItem(name: "dir", value: instructionsText)
        )
        
        queryItems.append(
            URLQueryItem(name: "address", value: "\(address.street) \(address.building)")
        )
        
        components.queryItems = queryItems
        guard let fullURL = components.url else { return }
        
        var request = URLRequest(url: fullURL)
        request.httpMethod = "GET"

        URLSession.shared.dataTask(with: request) { data, _, error in
            if let error = error {
                print("Error saving data: \(error.localizedDescription)")
                return
            }
            if let data = data,
               let responseString = String(data: data, encoding: .utf8),
               responseString.contains("Ok") {
                
                UserDefaults.standard.set(true, forKey: "addressSaved")
                
                DispatchQueue.main.async {
                    onDismiss()
                }
                
                // Log message
                let logMessage = """
                \(address.name) \(address.phone) saved address \(address.street) \
                \(address.building) \(address.postcode) \(instructionsText) at \(getShopName()) (ios)
                """
                sendLogMessage(message: logMessage)
                
            }
        }
        .resume()
    }
    
    // MARK: - Helpers
    
    /// Example function to check if email is valid
    func validateEmail(_ email: String) -> Bool {
        let regex = "^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}$"
        return NSPredicate(format: "SELF MATCHES %@", regex).evaluate(with: email)
    }

    /// Basic distance in miles
    func calculateDistanceInMiles(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let loc1 = CLLocation(latitude: lat1, longitude: lon1)
        let loc2 = CLLocation(latitude: lat2, longitude: lon2)
        let distanceMeters = loc1.distance(from: loc2)
        return distanceMeters * 0.000621371 // convert meters to miles
    }
}
