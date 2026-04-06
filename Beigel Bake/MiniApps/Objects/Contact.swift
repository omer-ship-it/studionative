import SwiftUI

// Step 1: Enum and Model

enum ContactMethodType: String, CaseIterable, Identifiable {
    case phone = "Phone"
    case email = "Email"
    case website = "Website"
    case whatsapp = "WhatsApp"
    case instagram = "Instagram"
    case address = "Address"
    case custom = "Custom"
    case exportCSV = "Export CSV" // ✅ New

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .phone: return "phone.fill"
        case .email: return "envelope.fill"
        case .website: return "globe"
        case .whatsapp: return "message.fill"
        case .instagram: return "camera"
        case .address: return "mappin.and.ellipse"
        case .custom: return "plus"
        case .exportCSV: return "square.and.arrow.up" // ✅ icon for export
        }
    }
}

struct ContactMethod: Identifiable {
    let id = UUID()
    var type: ContactMethodType
    var label: String
    var value: String
    var address: String? = nil
}

// Step 2: AddContactSelectorView (now using NavigationLink)

struct AddContactSelectorView: View {
    @Binding var contactMethods: [ContactMethod]
    @Binding var canvasElements: [CanvasElement]
    @Binding var isPresented: Bool
    @State private var exportURL: URL? = nil
    @State private var showShareSheet = false
    

    var body: some View {
        NavigationView {
            List(ContactMethodType.allCases) { method in
                if method == .exportCSV {
                    Button {
                        let csv = generateCSV(from: contactMethods)
                        if let url = saveCSVFile(csv) {
                            exportURL = url
                            showShareSheet = true
                        }
                    } label: {
                        HStack {
                            Image(systemName: method.iconName)
                                .foregroundColor(.blue)
                            Text(method.rawValue)
                            Spacer()
                        }
                        .frame(height: 50)
                    }
                } else {
                    NavigationLink(
                        destination: AddContactDetailView(
                            type: method,
                            contactMethods: $contactMethods,
                            canvasElements: $canvasElements,
                            dismissSheet: { isPresented = false }
                        )
                    ) {
                        HStack {
                            Image(systemName: method.iconName)
                                .foregroundColor(.blue)
                            Text(method.rawValue)
                            Spacer()
                        }
                        .frame(height: 50)
                    }
                }
            }
            .listStyle(.plain)
            .background(Color.white)
            .navigationTitle("Add Contact")
            .sheet(isPresented: $showShareSheet) {
                if let exportURL = exportURL {
                    ShareSheet(activityItems: [exportURL])
                }
            }
        }
    }
}
// Step 3: AddContactDetailView

struct AddContactDetailView: View {
    @Environment(\.dismiss) var dismiss
    let type: ContactMethodType
    @Binding var contactMethods: [ContactMethod]
    @Binding var canvasElements: [CanvasElement]
    let dismissSheet: () -> Void

    @State private var input = ""
    @State private var label = ""
    @State private var address = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if type == .custom {
                Text("Label")
                    .font(.caption)
                    .foregroundColor(.gray)
                TextField("e.g. TikTok", text: $label)
                    .padding(12)
                    .background(Color(.systemGray6))
                    .cornerRadius(10)
                    .frame(height: 50)
            }

            Text("Enter \(type.rawValue)")
                .font(.caption)
                .foregroundColor(.gray)

            TextField(placeholderText(for: type), text: $input)
                .padding(12)
                .background(Color(.systemGray6))
                .cornerRadius(10)

           

            Button(action: {
                let method = ContactMethod(
                    type: type,
                    label: type == .custom ? label : type.rawValue,
                    value: input,
                    address: address.isEmpty ? nil : address
                )
                contactMethods.append(method)

                let contactItem = CanvasContactItem(
                    id: UUID(),
                    method: method,
                    offset: CGSize(width: 0, height: maxElementBottom + 5), // ✅ start from left
                    scale: 1.0,
                    angle: .zero,
                    isFullWidth: true // ✅ explicitly set
                )
                canvasElements.append(.contact(contactItem))

                dismissSheet()
            }) {
                Text("Add Contact")
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .font(.headline)
                    .foregroundColor(.white)
                    .background(Color.accentColor)
                    .cornerRadius(10)
            }
            .disabled(input.isEmpty || (type == .custom && label.isEmpty))

            Spacer()
        }
        .padding()
        .navigationTitle("Add \(type.rawValue)")
    }

    var maxElementBottom: CGFloat {
        canvasElements.map { element in
            switch element {
            case .text(let t):
                return t.offset.height + (40 * t.scale)
            case .image(let i):
                return i.offset.height + (180 * 0.75 * i.scale)
            case .map(let m):
                return m.offset.height + (300 * m.scale)
            case .contact(let c):
                return c.offset.height + (50 * c.scale)
            }
        }.max() ?? 0
    }

    func placeholderText(for type: ContactMethodType) -> String {
        switch type {
        case .phone: return "+44 1234 567890"
        case .email: return "name@example.com"
        case .website: return "https://example.com"
        case .whatsapp: return "+44 1234 567890"
        case .instagram: return "@username"
        case .custom: return "Enter value"
        case .address: return "123 Baker Street, London"
        case .exportCSV: return "" // ✅ No input needed
        }
    }
}

func placeholderText(for type: ContactMethodType) -> String {
    switch type {
    case .phone: return "+44 1234 567890"
    case .email: return "name@example.com"
    case .website: return "https://example.com"
    case .whatsapp: return "+44 1234 567890"
    case .instagram: return "@username"
    case .address: return "123 Baker Street, London"
    case .custom: return "Enter value"
    case .exportCSV: return "" // ✅ No placeholder needed
    }
}

enum CanvasElement: Identifiable {
    case text(CanvasTextItem)
    case image(CanvasImageItem)
    case map(CanvasMapItem)
    case contact(CanvasContactItem)

    var id: UUID {
        switch self {
        case .text(let t): return t.id
        case .image(let i): return i.id
        case .map(let m): return m.id
        case .contact(let c): return c.id
        }
    }
}

struct CanvasContactItem: Identifiable {
    let id: UUID
    var method: ContactMethod
    var offset: CGSize
    var scale: CGFloat
    var angle: Angle
    var isFullWidth: Bool = true
}

func openContactAction(for method: ContactMethod) {
    let value = method.value.trimmingCharacters(in: .whitespacesAndNewlines)
    
    switch method.type {
    case .phone, .whatsapp:
        if let url = URL(string: "tel://\(value.filter { $0.isNumber })") {
            UIApplication.shared.open(url)
        }

    case .email:
        if let url = URL(string: "mailto:\(value)") {
            UIApplication.shared.open(url)
        }

    case .website:
        let cleanURL = value.lowercased().hasPrefix("http") ? value : "https://\(value)"
        if let url = URL(string: cleanURL) {
            UIApplication.shared.open(url)
        }

    case .address:
        let query = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let appleURL = URL(string: "http://maps.apple.com/?q=\(query)")
        let googleURL = URL(string: "comgooglemaps://?q=\(query)")
        
        if let googleURL = googleURL, UIApplication.shared.canOpenURL(googleURL) {
            UIApplication.shared.open(googleURL)
        } else if let appleURL = appleURL {
            UIApplication.shared.open(appleURL)
        }

    case .instagram:
        let username = value.replacingOccurrences(of: "@", with: "")
        if let url = URL(string: "https://instagram.com/\(username)") {
            UIApplication.shared.open(url)
        }

    case .exportCSV:
        // This type is meant to be handled manually in selector, not tapped in canvas
        break

    case .custom:
        // Custom types may be extended later
        break
    }
}

func generateCSV(from methods: [ContactMethod]) -> String {
    var csv = "Type,Label,Value,Address\n"
    for method in methods {
        let type = method.type.rawValue
        let label = method.label
        let value = method.value.replacingOccurrences(of: ",", with: " ")
        let address = (method.address ?? "").replacingOccurrences(of: ",", with: " ")
        csv += "\"\(type)\",\"\(label)\",\"\(value)\",\"\(address)\"\n"
    }
    return csv
}

func saveCSVFile(_ content: String) -> URL? {
    let filename = "Contacts-\(UUID().uuidString.prefix(6)).csv"
    let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
    do {
        try content.write(to: tempURL, atomically: true, encoding: .utf8)
        return tempURL
    } catch {
        print("❌ Failed to save CSV:", error)
        return nil
    }
}
