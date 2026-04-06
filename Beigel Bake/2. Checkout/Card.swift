import SwiftUI
import StripePaymentsUI
import Foundation


struct CardView: View {
    @StateObject private var viewModel: CardViewModel
    @Environment(\.presentationMode) var presentationMode
    @State private var selectedLanguage: String = UserDefaults.standard.string(forKey: "selectedLanguage") ?? "EN"
    @Environment(\.colorScheme) var colorScheme
    
    init(onSave: @escaping (Payment) -> Void) {
        _viewModel = StateObject(wrappedValue: CardViewModel(onSave: onSave))
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack {
                    CardTextFieldWrapper(cardDetails: $viewModel.cardDetails)
                        .frame(height: 50)
                        .padding()
                    HStack {
                        Button(action: {
                            if minitel {
                                sendLogMessage(message: "updated card")
                            }
                            // Trigger the loading state in your viewModel
                            viewModel.createPaymentMethod {
                                presentationMode.wrappedValue.dismiss()
                            }
                        }) {
                            ZStack {
                                // -- The text label --
                                Text("Save")
                                    .appFont(size: 16, weight: .bold)
                                    .foregroundColor(
                                        colorScheme == .dark
                                            ? Color(hex: "#242523")
                                            : getColor(forKey: "buttonTextColor", defaultColor: .white)
                                    )
                                    // When loading, fade out the text (rather than removing it)
                                    .opacity(viewModel.isLoading ? 0 : 1)

                                // -- The custom spinner --
                                if viewModel.isLoading {
                                    CustomSpinner()
                                }
                            }
                            // Constrain the overall button size
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(getDarkMode() ? .blue : getColor(forKey: "buttonColor", defaultColor: .black))
                            .cornerRadius(8)
                            .padding(.horizontal)
                            // Don’t let it be clickable if loading
                            .disabled(viewModel.isLoading)
                        }
                    }
                    Spacer()
                }
            }
            .toolbarBackground(.clear, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .navigationTitle("")
            .navigationViewStyle(StackNavigationViewStyle())
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        presentationMode.wrappedValue.dismiss()
                    }) {
                        Image(systemName: "arrow.left")
                            .foregroundColor(.primary)
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text("Add card")
                        .appFont(size: 18, weight: .bold)
                }
            }
            .tint(.black)
        }
    }
}

struct CardTextFieldWrapper: UIViewRepresentable {
    @Binding var cardDetails: STPCardParams?

    func makeUIView(context: Context) -> STPPaymentCardTextField {
        let cardTextField = STPPaymentCardTextField()
        cardTextField.delegate = context.coordinator

        if UITraitCollection.current.userInterfaceStyle == .dark {
            cardTextField.tintColor = .white
        } else {
            cardTextField.tintColor = .black
        }
        
        return cardTextField
    }

    func updateUIView(_ uiView: STPPaymentCardTextField, context: Context) {
        if UITraitCollection.current.userInterfaceStyle == .dark {
            uiView.tintColor = .white
        } else {
            uiView.tintColor = .black
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, STPPaymentCardTextFieldDelegate {
        var parent: CardTextFieldWrapper

        init(_ parent: CardTextFieldWrapper) {
            self.parent = parent
        }

        func paymentCardTextFieldDidChange(_ textField: STPPaymentCardTextField) {
            var cardParams = STPCardParams()
            cardParams.number = textField.cardNumber
            cardParams.expMonth = UInt(textField.expirationMonth)
            cardParams.expYear = UInt(textField.expirationYear)
            cardParams.cvc = textField.cvc
            parent.cardDetails = cardParams
        }
    }
}


class CardViewModel: ObservableObject {
    @Published var cardDetails: STPCardParams?
    @Published var isLoading: Bool = false
    @Published var customerId = ""
    var onSave: (Payment) -> Void
    
    init(onSave: @escaping (Payment) -> Void) {
        self.onSave = onSave
        StripeAPI.defaultPublishableKey = "pk_live_51H5URzFZIwZSNufssK4R7BjLhpqxHVcfmEZVH8Tg74MAHMA20RfkYhIfbwFjDWJ55KzHWkOhEcqVWhIO2VShjOcU00Tslmi1XT"
    }
    
    func createPaymentMethod(onDismiss: @escaping () -> Void) {
        guard let card = cardDetails else {
            print("No card details entered.")
            return
        }

        let cardParams = STPPaymentMethodCardParams()
        cardParams.number = card.number
        cardParams.expMonth = NSNumber(value: card.expMonth)
        cardParams.expYear = NSNumber(value: card.expYear)
        cardParams.cvc = card.cvc

        let paymentMethodParams = STPPaymentMethodParams(card: cardParams, billingDetails: nil, metadata: nil)
        isLoading = true

        STPAPIClient.shared.createPaymentMethod(with: paymentMethodParams) { paymentMethod, error in
            self.isLoading = false
            if let error = error {
                print("Error creating PaymentMethod: \(error.localizedDescription)")
                return
            }

            guard let paymentMethod = paymentMethod else {
                print("No paymentMethod available.")
                return
            }

            let newPayment = Payment(
                id: paymentMethod.stripeId,
                brand: STPCard.string(from: paymentMethod.card?.brand ?? .unknown),
                last4: paymentMethod.card?.last4 ?? ""
            )

            self.onSave(newPayment)
            self.sendTokenToBackend(id: "1111", token: paymentMethod.stripeId, last4: newPayment.last4, brand: newPayment.brand)
            onDismiss()
        }
    }
    
    func sendTokenToBackend(id: String, token: String, last4: String, brand: String) {
        let userId = UserDefaults.standard.string(forKey: "cid") ?? ""
        let urlString = "https://minitel.co.uk/https/request?command=saveCard&id=\(userId)&token=\(token)&last4=\(last4)&brand=\(brand)"
        guard let url = URL(string: urlString) else {
            print("Invalid URL")
            return
        }
        print(urlString)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("Error: \(error)")
                return
            }

            if let data = data, let responseBody = String(data: data, encoding: .utf8) {
                print("Response: \(responseBody)")
                sendLogMessage(message: "saved card at \(getShopName()) (ios)")
            }
        }.resume()
    }
}
