import SwiftUI
#if !APPCLIP
import GoogleSignIn
#endif
import Combine

class LoginManager: ObservableObject {
    @Published var isLoggedIn = false
    @Published var profileImageURL: URL?
    @Published var isHistoryViewActive = false

    var shopModel: ShopModel?
    var appState: AppState?
    private var cancellables = Set<AnyCancellable>()

    init(shopModel: ShopModel? = nil, appState: AppState? = nil) {
        self.shopModel = shopModel
        self.appState = appState
        setupBindings()
        checkUserDefaults()
    }

    private func setupBindings() {
        guard let shopModel = shopModel else { return }
        $isLoggedIn
            .receive(on: RunLoop.main)
            .assign(to: \.isLoggedIn, on: shopModel)
            .store(in: &cancellables)

        $profileImageURL
            .receive(on: RunLoop.main)
            .assign(to: \.profileImageURL, on: shopModel)
            .store(in: &cancellables)
    }

    func handleSignInButton(completion: @escaping (Bool) -> Void) {
        guard let rootViewController = UIApplication.shared.windows.first?.rootViewController else {
            print("Root view controller not found")
            completion(false)
            return
        }
        performRegularSignIn(with: rootViewController, completion: completion)
    }

    func saveUserDefaults(name: String?, email: String?, profileImageURL: URL?) {
        if let name = name {
            UserDefaults.standard.set(name, forKey: "uName")
        }
        if let email = email {
            UserDefaults.standard.set(email, forKey: "uEmail")
        }
        if let profileImageURL = profileImageURL {
            UserDefaults.standard.set(profileImageURL.absoluteString, forKey: "profileImageURL")
        }
    }

    func performRegularSignIn(with rootViewController: UIViewController, completion: @escaping (Bool) -> Void) {
#if !APPCLIP
        GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController) { signInResult, error in
            guard let result = signInResult else {
                if let error = error {
                    print("Sign-in error: \(error.localizedDescription)")
                }
                completion(false)
                return
            }
            sendLogMessage(message: "loged in with Google")

            let user = result.user
            self.profileImageURL = user.profile?.imageURL(withDimension: 100)
            self.saveUserDefaults(
                name: user.profile?.name,
                email: user.profile?.email,
                profileImageURL: self.profileImageURL
            )
            self.isLoggedIn = true
            self.shopModel?.isLoggedIn = true

            if let email = user.profile?.email,
               let orderId = UserDefaults.standard.string(forKey: "oid") {
                self.sendLoginRequest(email: email, orderId: orderId)
            }

            completion(true)
        }
    #endif
    }

    func logOut() {
#if !APPCLIP
        GIDSignIn.sharedInstance.signOut()
#endif
        
        UserDefaults.standard.removeObject(forKey: "admin")
        self.isLoggedIn = false
        shopModel?.isLoggedIn = false
    }

    func checkUserDefaults() {
        if let email = UserDefaults.standard.string(forKey: "uEmail"),
           let profileImageURLString = UserDefaults.standard.string(forKey: "profileImageURL"),
           let url = URL(string: profileImageURLString) {
            print("User data found: \(email), \(url)")
        } else {
            print("No user data found in UserDefaults.")
        }
    }

    func sendLoginRequest(email: String, orderId: String) {
        guard let url = URL(string: "https://minitel.co.uk/https/request?command=login&email=\(email)&orderid=\(orderId)")
        else {
            print("Invalid URL for login request")
            return
        }

        let task = URLSession.shared.dataTask(with: url) { data, _, error in
            if let error = error {
                print("HTTP request error: \(error.localizedDescription)")
                return
            }
            guard let data = data,
                  let responseString = String(data: data, encoding: .utf8)
            else {
                print("No data or unable to decode response")
                return
            }
            self.handleLoginResponse(responseString, orderId: orderId)
        }
        task.resume()
    }

    private func handleLoginResponse(_ response: String, orderId: String) {
        let components = response.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard components.count > 1 else {
            print("Unexpected response format: \(response)")
            return
        }

        let cid = components[1]
        let admin = components[2]
        userId = cid
        sendLogMessage(message: "loged in with Google")

        if admin.count < 3 && !admin.isEmpty {
            UserDefaults.standard.set("shop", forKey: "admin")
        } else {
            UserDefaults.standard.set(admin, forKey: "admin")
        }

        if !admin.isEmpty {
            UserDefaults.standard.set(admin, forKey: "adminType")
            UserDefaults.standard.set(components[safe: 3], forKey: "adminId")
            UserDefaults.standard.set(components[safe: 4], forKey: "placeFee")
            DispatchQueue.main.async {
                self.appState?.rootView = .admin
            }
        }

        userId = cid
        UserDefaults.standard.set(cid, forKey: "cid")
        self.shopModel?.fetchProducts(oid: orderId, shopId: shopId, uid: cid)
    }
}



struct LoginView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var viewModel = LoginViewModel()
    @FocusState private var focusedField: Field?
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) var colorScheme

    @State private var showPasswordField = false
    @State private var showNameField = false
    @State private var showAlert = false
    @State private var alertMessage = ""

    var body: some View {
        NavigationView {
            VStack(alignment: .leading) {
                topBar
                titleTexts
                emailField
                if showPasswordField { passwordField }
                if showNameField { nameField }
                actionButton
                Spacer()
            }
            .accentColor(.primary)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .background(colorScheme == .dark ? Color.black : getBgColor())
            .edgesIgnoringSafeArea(.all)
            .alert(isPresented: $showAlert) {
                Alert(
                    title: Text("Error"),
                    message: Text(alertMessage),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button(action: { dismiss() }) {
                Image(systemName: "arrow.left")
                    .resizable()
                    .frame(width: 15, height: 15)
                    .foregroundColor(colorScheme == .dark ? .white : .black)
            }
            .padding(.leading)
            .padding(.top, 50)
            Spacer()
        }
    }

    private var titleTexts: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Welcome")
                .fontWeight(.bold)
                .appFont(size: 30, weight: .bold)
                .padding(.horizontal)
            Text("Enter your email to continue")
                .appFont(size: 16, weight: .regular)
                .foregroundColor(.gray)
                .padding()
        }
        .padding(.top, 10)
    }

    private var emailField: some View {
        InputView(
            label: "Email",
            text: $viewModel.email,
            focused: $focusedField,
            equals: .email
        )
        .autocapitalization(.none)
        .textInputAutocapitalization(.never)       // iOS 15+ version of .autocapitalization(.none)
        .autocorrectionDisabled(true)              // Disables autocorrection
        .keyboardType(.emailAddress)
        .textContentType(.emailAddress)            // Helps the system treat input as an email
        .padding([.leading, .trailing])
        .shadow(color: .gray.opacity(0.2), radius: 10, x: 0, y: 5)
    }

    private var passwordField: some View {
        InputView(
            label: "Password",
            text: $viewModel.password,
            focused: $focusedField,
            equals: .password
        )
        .autocapitalization(.none)
        .keyboardType(.default)
        .padding([.leading, .trailing])
        .shadow(color: .gray.opacity(0.2), radius: 10, x: 0, y: 5)
        .transition(.slide)
    }

    private var nameField: some View {
        InputView(
            label: "Name",
            text: $viewModel.name,
            focused: $focusedField,
            equals: .name
        )
        .autocapitalization(.words)
        .keyboardType(.alphabet)
        .padding([.leading, .trailing])
        .shadow(color: .gray.opacity(0.2), radius: 10, x: 0, y: 5)
        .transition(.slide)
    }

    private var actionButton: some View {
        Button(action: handleActionButtonTap) {
            Text(
                showPasswordField
                ? "Continue"
                : showNameField
                    ? "Sign Up"
                    : "Next"
            )
            .padding()
            .frame(maxWidth: .infinity)
            .background(getColor(forKey: "buttonColor", defaultColor: .black))
            .foregroundColor(
                getDarkMode()
                    ? .white
                    : getColor(forKey: "buttonTextColor", defaultColor: .white)
            )
            .cornerRadius(10)
            .appFont(size: 16, weight: .bold)
        }
        .padding(.horizontal)
        .padding(.top, 10)
    }

    private func handleActionButtonTap() {
        if showPasswordField {
            // Existing user: verify password + login
            if viewModel.password == viewModel.fetchedPassword {
                viewModel.login { result in
                    DispatchQueue.main.async {
                        switch result {
                        case .success:
                            dismiss()
                        case .failure:
                            alertMessage = "Login failed. Please try again."
                            showAlert = true
                        }
                    }
                }
            } else {
                alertMessage = "Password is incorrect. Please try again or contact your admin."
                showAlert = true
            }
        }
        else if showNameField {
            // New user: store email and name, dismiss
            guard !viewModel.name.isEmpty else {
                alertMessage = "Please enter your name."
                showAlert = true
                return
            }
            UserDefaults.standard.set(viewModel.email, forKey: "uEmail")
            UserDefaults.standard.set(viewModel.name, forKey: "uName")
            dismiss()
        }
        else {
            // Check if the email exists
            viewModel.checkEmail { emailExists in
                DispatchQueue.main.async {
                    withAnimation {
                        if emailExists {
                            showPasswordField = true
                            viewModel.password = ""
                        } else {
                            showNameField = true
                        }
                    }
                }
            }
        }
    }
}


class LoginViewModel: ObservableObject {
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var fetchedPassword: String = ""
    @Published var isButtonDisabled = false
    @Published var emailValid = true
    @Published var isEmailExists = false
    @Published var hasSignedUp = false
    @Published var showConfirmationScreen = false
    @Published var name: String = ""
    
    var appState: AppState?
    
    init(appState: AppState? = nil) {
        self.appState = appState
    }
    
    func login(completion: @escaping (Result<Void, Error>) -> Void) {
        isButtonDisabled = false
        guard isValidEmail(email) else {
            emailValid = false
            completion(.failure(NSError(domain: "", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "Invalid email address"
            ])))
            return
        }
        if isEmailExists {
            signup(email: email, password: password) { [weak self] result in
                guard let self = self else { return }
                completion(result)
            }
        } else {
            guard !name.isEmpty else {
                completion(.failure(NSError(domain: "", code: 0, userInfo: [
                    NSLocalizedDescriptionKey: "Please enter your name."
                ])))
                return
            }
            UserDefaults.standard.set(email, forKey: "uEmail")
            UserDefaults.standard.set(name, forKey: "uName")
            completion(.success(()))
        }
    }
    
    func signup(email: String, password: String, name: String? = nil, completion: @escaping (Result<Void, Error>) -> Void) {
        var validatedEmail = email
        if !validatedEmail.contains("@") {
            validatedEmail += "@apple.com"
            UserDefaults.standard.set("", forKey: "email")
        }
        var components = URLComponents(string: "https://minitel.co.uk/https/request")
        var queryItems = [
            URLQueryItem(name: "command", value: "checkLogin"),
            URLQueryItem(name: "email", value: validatedEmail),
            URLQueryItem(name: "password", value: password)
        ]
        if let userName = name, !userName.isEmpty {
            queryItems.append(URLQueryItem(name: "name", value: userName))
        }
        components?.queryItems = queryItems
        
        guard let url = components?.url else {
            completion(.failure(NSError(domain: "", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "URL creation failed"
            ])))
            return
        }
        
        URLSession.shared.dataTask(with: url) { data, _, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            guard let data = data,
                  let responseString = String(data: data, encoding: .utf8) else {
                completion(.failure(NSError(domain: "", code: 0, userInfo: [
                    NSLocalizedDescriptionKey: "Invalid data received"
                ])))
                return
            }
            let resultsArray = responseString.components(separatedBy: "|")
            if resultsArray.count > 3 {
                UserDefaults.standard.set(resultsArray[1], forKey: "cid")
                UserDefaults.standard.set(resultsArray[2], forKey: "uName")
                UserDefaults.standard.set(
                    resultsArray[3].count < 3 ? "shop" : resultsArray[3],
                    forKey: "admin"
                )
                UserDefaults.standard.set(resultsArray[3], forKey: "adminType")
                UserDefaults.standard.set(resultsArray[4], forKey: "adminId")
                UserDefaults.standard.set(resultsArray[5], forKey: "placeFee")
                UserDefaults.standard.set(email, forKey: "uEmail")
                DispatchQueue.main.async {
                    self.appState?.rootView = .admin
                }
                completion(.success(()))
            } else {
                completion(.failure(NSError(domain: "", code: 0, userInfo: [
                    NSLocalizedDescriptionKey: "Invalid email or password. Please try again."
                ])))
            }
        }.resume()
    }
    
    func isValidEmail(_ email: String) -> Bool {
        let emailFormat = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        return NSPredicate(format: "SELF MATCHES %@", emailFormat).evaluate(with: email)
    }
    
    var isFormValid: Bool {
        !email.isEmpty && !password.isEmpty
    }
    
    func parseAndFilterResultsString(_ resultsString: String) -> [Admin] {
        let rows = resultsString.components(separatedBy: "$").filter { !$0.isEmpty }
        var adminArray: [Admin] = []
        for row in rows {
            let elements = row.components(separatedBy: "|")
            if elements.count >= 4, elements[2] != "nil" {
                let admin = Admin(id: elements[1], name: elements[3])
                if !adminArray.contains(where: { $0.id == admin.id }) {
                    adminArray.append(admin)
                }
            }
        }
        return adminArray
    }
    
    func checkEmail(completion: @escaping (Bool) -> Void) {
        var components = URLComponents(string: "https://minitel.co.uk/https/request")
        components?.queryItems = [
            URLQueryItem(name: "command", value: "checkLogin"),
            URLQueryItem(name: "email", value: email),
            URLQueryItem(name: "password", value: "")
        ]
        guard let url = components?.url else {
            completion(false)
            return
        }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            guard let self = self else { return }
            if let error = error {
                print("Error: \(error.localizedDescription)")
                DispatchQueue.main.async {
                    self.isEmailExists = false
                    completion(false)
                }
                return
            }
            guard let data = data,
                  let responseString = String(data: data, encoding: .utf8) else {
                print("Invalid response data")
                DispatchQueue.main.async {
                    self.isEmailExists = false
                    completion(false)
                }
                return
            }
            let resultsArray = responseString.components(separatedBy: "|")
            DispatchQueue.main.async {
                if resultsArray.count > 6, !resultsArray[6].isEmpty {
                    self.isEmailExists = true
                    self.fetchedPassword = resultsArray[6]
                    completion(true)
                } else {
                    self.isEmailExists = false
                    completion(false)
                }
            }
        }.resume()
    }
}
