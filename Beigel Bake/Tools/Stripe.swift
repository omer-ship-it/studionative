import StripeApplePay
import PassKit
import UIKit
import StripeCore

class Stripe: UIViewController, ApplePayContextDelegate {
    var paymentStatusCallback: ((STPApplePayContext.PaymentStatus, Error?) -> Void)?
    var viewModel: CheckoutViewModel?

    private let applePayButton: PKPaymentButton = {
        let button = PKPaymentButton(paymentButtonType: .plain, paymentButtonStyle: .black)
        button.layer.cornerRadius = 10
        button.clipsToBounds = true
        return button
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        setupApplePayButton()
    }

    private func setupApplePayButton() {
        applePayButton.isHidden = !StripeAPI.deviceSupportsApplePay()
        applePayButton.addTarget(
            self,
            action: #selector(fallbackApplePayTapped),
            for: .touchUpInside
        )
        view.addSubview(applePayButton)
        
        applePayButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            applePayButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            applePayButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20)
        ])
    }

    /// Typically you'd call this to get the PaymentIntent from your server:
    func getPi(amount: Double,
               shopName: String,
               orderId: String,
               customerName: String,
               completion: @escaping (String?) -> Void) {
        var comps = URLComponents(string: "https://minitel.co.uk/https/stripe")!
        comps.queryItems = [
            URLQueryItem(name: "action", value: "getpi"),
            URLQueryItem(name: "amount", value: "\(Int(amount * 100))"),
            URLQueryItem(name: "shopname", value: shopName),
            URLQueryItem(name: "name", value: customerName),
            URLQueryItem(name: "orderId", value: orderId)
        ]

        URLSession.shared.dataTask(with: comps.url!) { data, _, _ in
            guard let data = data else {
                completion(nil)
                return
            }
            struct PIResponse: Decodable { let clientSecret: String }
            if let decoded = try? JSONDecoder().decode(PIResponse.self, from: data) {
                DispatchQueue.main.async {
                    completion(decoded.clientSecret) // ✅ String
                }
            } else {
                completion(nil)
            }
        }.resume()
    }
    /// This is the direct fallback for the Apple Pay button in UIKit
    @objc func fallbackApplePayTapped() {
        handleApplePayButtonTapped(
            amount: 0,
            shopName: "Unknown",
            orderId: "Unknown",
            customerName: "Guest"
        )
    }

    /// Call this from SwiftUI with real parameters for the order's total, etc.
    func handleApplePayButtonTapped(amount: Double, shopName: String, orderId: String, customerName: String) {
        getPi(amount: amount, shopName: shopName, orderId: orderId, customerName: customerName) { clientSecret in
            StripePiManager.shared.stripePi = clientSecret   // used in delegate

            let merchantIdentifier = "merchant.minis.live"     // EXACT match (e.g., merchant.hood.co.uk)
            let pr = StripeAPI.paymentRequest(withMerchantIdentifier: merchantIdentifier, country: "GB", currency: "GBP")
            pr.merchantCapabilities = .capability3DS
            pr.supportedNetworks = [.visa, .masterCard, .amex, .maestro]

            let cents = Int((amount * 100).rounded())
            pr.paymentSummaryItems = [ PKPaymentSummaryItem(label: shopName,
                             amount: NSDecimalNumber(value: cents).dividing(by: 100)) ]  // amount parity!

            guard StripeAPI.canSubmitPaymentRequest(pr),
                  let ctx = STPApplePayContext(paymentRequest: pr, delegate: self) else { return }
            ctx.presentApplePay(on: self)
        }
    }

    // MARK: - ApplePayContextDelegate

    func applePayContext(
        _ context: STPApplePayContext,
        didCreatePaymentMethod paymentMethod: StripeAPI.PaymentMethod,
        paymentInformation: PKPayment,
        completion: @escaping STPIntentClientSecretCompletionBlock
    ) {
        completion(StripePiManager.shared.stripePi, nil)
    }

    func applePayContext(
        _ context: STPApplePayContext,
        didCompleteWith status: STPApplePayContext.PaymentStatus,
        error: Error?
    ) {
        paymentStatusCallback?(status, error)
        
        switch status {
        case .success:
            viewModel?.isLoading = true
            viewModel?.sendCompleteOrderRequest()
            print("Apple Pay Payment Succeeded.")
        case .error:
            print("Apple Pay Payment Failed:", error?.localizedDescription ?? "Unknown error")
        case .userCancellation:
            print("User canceled Apple Pay Payment.")
        @unknown default:
            fatalError("Unhandled STPApplePayContext.PaymentStatus case.")
        }
    }
}

class StripePiManager {
    static let shared = StripePiManager()
    var stripePi: String?
}
