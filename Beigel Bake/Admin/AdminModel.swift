import SwiftUI
import Combine
import AudioToolbox
import AVFoundation

class AdminModel: ObservableObject {
    @Published var selectedOrder: Order?
    @Published var todayOrders: [Order] = []
    @Published var searchText: String = ""
    @Published var currentAdminType: AdminType = .admin
    
    private var previouslyFetchedOrderIDs = Set<String>()
    private var audioPlayer: AVAudioPlayer?
    private var cancellables = Set<AnyCancellable>()

    var todayTotalPrice: Double {
        todayOrders.reduce(0) { $0 + $1.total }
    }

    var filteredOrders: [Order] {
        let filtered = searchText.isEmpty ? todayOrders : todayOrders.filter {
            $0.id.lowercased().contains(searchText.lowercased()) ||
            $0.customerName.lowercased().contains(searchText.lowercased()) ||
            $0.postcode.lowercased().contains(searchText.lowercased())
        }
        return filtered.sorted { order1, order2 in
            let date1 = parseDate(from: order1.deliveryTime)
            let date2 = parseDate(from: order2.deliveryTime)
            if let date1 = date1, let date2 = date2 {
                return date1 < date2
            } else {
                return date1 != nil
            }
        }
    }

    func fetchOrders(forDate date: String, completion: @escaping (Result<[Order], Error>) -> Void) {
        shopId = Bundle.main.object(forInfoDictionaryKey: "SHOP_ID") as? String ?? "0"

        let urlString: String
        switch currentAdminType {
        case .admin:
            let adminId = Int(UserDefaults.standard.string(forKey: "adminId") ?? "1") ?? 1
            urlString = "https://minitel.co.uk/https/request?command=getOrders&shop=0&date=\(date)"
            print("Admin ID: \(adminId)") // for debugging
        case .shop, .hotel, .driverAdmin:
            urlString = "https://minitel.co.uk/https/request?command=getOrders&shop=\(shopId)&date=\(date)"
        case .driver:
            urlString = "https://minitel.co.uk/https/request?command=getOrders&courierId=\(userId)&date=\(date)"
        default:
            urlString = "https://minitel.co.uk/https/request?command=getOrders&shop=\(shopId)&date=\(date)"
        }
        
        print(urlString)

        guard let encoded = urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: encoded) else {
            completion(.failure(NSError(domain: "", code: 0, userInfo: [NSLocalizedDescriptionKey: "Invalid URL."])))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.cachePolicy = .reloadIgnoringLocalCacheData

        URLSession.shared.dataTaskPublisher(for: request)
            .tryMap { output -> Data in
                guard let httpResponse = output.response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                    throw URLError(.badServerResponse)
                }
                return output.data
            }
            .sink(receiveCompletion: { completionState in
                if case let .failure(error) = completionState {
                    completion(.failure(error))
                }
            }, receiveValue: { data in
                if let result = String(data: data, encoding: .utf8) {
                    let ordersArray = result.components(separatedBy: "$")
                    let parsedOrders = self.parseOrders(from: ordersArray)

                    DispatchQueue.main.async {
                        self.updateOrders(with: parsedOrders)
                        let currentIDs = Set(parsedOrders.map(\.id))
                        let newlyArrivedIDs = currentIDs.subtracting(self.previouslyFetchedOrderIDs)

                        if !newlyArrivedIDs.isEmpty {
                            self.playAlertSound()
                        }
                        self.previouslyFetchedOrderIDs = currentIDs
                        completion(.success(parsedOrders))
                    }
                } else {
                    completion(.failure(NSError(domain: "", code: 0, userInfo: [
                        NSLocalizedDescriptionKey: "Failed to decode data."
                    ])))
                }
            })
            .store(in: &cancellables)
    }

    private func parseDate(from dateString: String?) -> Date? {
        guard let dateString = dateString else { return nil }
        let formatter = DateFormatter()
        formatter.dateFormat = "dd-MM-yyyy HH:mm"
        return formatter.date(from: dateString)
    }

    private func updateOrders(with orders: [Order]) {
        self.todayOrders = orders
    }

    private func parseOrders(from array: [String]) -> [Order] {
        array.compactMap { entry -> Order? in
            let components = entry.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard components.count >= 9 else { return nil }

            return Order(
                orderId: components[6],
                customerName: decodeHTMLEntities(components[1]),
                postcode: components[7],
                address: decodeHTMLEntities(components[8]),
                pickupTime: "",
                deliveryTime: components[4],
                status: Int(components[0]) ?? 0,
                packed: 0,
                phone: components[3],
                total: Double(components[5]) ?? 0.0,
                icon: components[16],
                pickupImageUrl: nil,
                deliveryImageUrl: nil,
                allocatedTime: "",
                pickupETA: "",
                courierId: "",
                courierName: components[14],
                courierPhone: components[15],
                lifecycle: "",
                deliveryFee: Double(components[9]) ?? 0.0,
                pod: components[10],
                pod2: components[11],
                pickup: components[safe: 22] ?? "",
                shopAddress: components[safe: 17] ?? "",
                shopPostcode: components[safe: 18] ?? "",
                isGophr: components[safe: 20],
                isPrint: components[safe: 21],
                dir: components[2]
            )
        }
    }

    private func playAlertSound() {
        configureAudioSessionIfNeeded()
        guard let url = Bundle.main.url(forResource: "bell", withExtension: "mp4") else {
            print("Could not find bell.mp4 in the app bundle.")
            return
        }
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.play()
        } catch {
            print("Error playing bell.mp4: \(error.localizedDescription)")
        }
    }

    private func configureAudioSessionIfNeeded() {
        do {
            let session = AVAudioSession.sharedInstance()
            if session.category != .playback {
                try session.setCategory(.playback, mode: .default, options: [])
                try session.setActive(true, options: [])
            }
        } catch {
            print("AudioSession setup error: \(error.localizedDescription)")
        }
    }
}

/// Safe subscript to avoid index out of range errors
extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
