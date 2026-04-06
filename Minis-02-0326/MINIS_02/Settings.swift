import SwiftUI

 struct DevicesModuleView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var devices: [PairedDevice] = [
        .init(name: "iPad Front Counter", status: .online, lastSeen: Date().addingTimeInterval(-25), pairingCode: PairCode.make()),
        .init(name: "iPad Entrance",      status: .online, lastSeen: Date().addingTimeInterval(-120), pairingCode: PairCode.make()),
        .init(name: "iPad Patio",         status: .offline, lastSeen: Date().addingTimeInterval(-3600), pairingCode: PairCode.make())
    ]

    @State private var editingIndex: Int? = nil
    @State private var showDeviceSheet = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black.opacity(0.98), Color.black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 14) {

                    topBar
                    header

                    GlassCard(corner: 22) {
                        VStack(alignment: .leading, spacing: 10) {

                            HStack {
                                Text("Devices")
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.85))
                                Spacer()
                                Text("\(devices.count)")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.55))
                            }

                            ForEach(Array(devices.enumerated()), id: \.element.id) { idx, d in
                                DevicesRow(device: d) {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    editingIndex = idx
                                    showDeviceSheet = true
                                }
                            }

                            if devices.isEmpty {
                                Text("No devices yet. Tap + to add one.")
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .padding(.vertical, 8)
                            }
                        }
                    }

                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showDeviceSheet) {
            DeviceEditPairSheet(
                // If editingIndex is nil => new device
                initialName: editingIndex.map { devices[$0].name } ?? "",
                initialCode: editingIndex.map { devices[$0].pairingCode } ?? PairCode.make(),
                onSave: { name, code in
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }

                    if let idx = editingIndex {
                        devices[idx].name = trimmed
                        devices[idx].pairingCode = code
                    } else {
                        devices.insert(
                            PairedDevice(
                                name: trimmed,
                                status: .offline,
                                lastSeen: Date(),
                                pairingCode: code
                            ),
                            at: 0
                        )
                    }

                    editingIndex = nil
                    showDeviceSheet = false
                },
                onDelete: {
                    if let idx = editingIndex {
                        devices.remove(at: idx)
                    }
                    editingIndex = nil
                    showDeviceSheet = false
                }
            )
            .presentationDetents([.height(520), .large])
            .presentationDragIndicator(.visible)
            .onDisappear {
                // reset draft context if user swipes down
                editingIndex = nil
            }
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            Text("Devices")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.88))

            Spacer()

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                editingIndex = nil // ✅ new device
                showDeviceSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Pair iPads")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)

            Text("Any iPad can be Cashpoint or Self Service.")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }
}

private struct PairedDevice: Identifiable {
    let id = UUID()
    var name: String
    var status: PairedDeviceStatus
    var lastSeen: Date
    var pairingCode: String
}

private enum PairedDeviceStatus {
    case online, offline
}

// MARK: - Pair code generator
private enum PairCode {
    static func make() -> String {
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<6).compactMap { _ in chars.randomElement() })
    }
}
private struct GlassCard<Content: View>: View {
    var corner: CGFloat = 22
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .stroke(.white.opacity(0.08), lineWidth: 1)
                    )
            )
    }
}

private struct DevicesRow: View {
    let device: PairedDevice
    let onTap: () -> Void

    private func relativeTime(from date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }

    private var dot: Color {
        switch device.status {
        case .online: return .green
        case .offline: return .white.opacity(0.35)
        }
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Circle().fill(dot).frame(width: 10, height: 10)

                VStack(alignment: .leading, spacing: 2) {
                    Text(device.name)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))

                    Text("Tap to pair • \(relativeTime(from: device.lastSeen))")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.25))
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.08), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct DeviceEditPairSheet: View {
    @Environment(\.dismiss) private var dismiss

    let initialName: String
    let initialCode: String
    let onSave: (String, String) -> Void
    let onDelete: () -> Void

    @State private var name: String = ""
    @State private var code: String = ""
    @State private var method: Method = .qr

    @FocusState private var focusName: Bool

    enum Method: String, CaseIterable, Identifiable {
        case qr = "QR"
        case code = "Code"
        var id: String { rawValue }
    }

    private var isEditingExisting: Bool { !initialName.isEmpty }

    var body: some View {
        ZStack {
            Color.black.opacity(0.94).ignoresSafeArea()

            VStack(spacing: 14) {

                // Top bar
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 40, height: 40)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text(isEditingExisting ? "Device" : "Add device")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))

                    Spacer()

                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        onSave(name, code)
                    } label: {
                        Text("Save")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .background(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.white.opacity(0.25) : Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                GlassCard(corner: 18) {
                    VStack(alignment: .leading, spacing: 12) {

                        Text("Name")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.70))

                        DevicesNameField(text: $name)
                            .focused($focusName)

                        Divider().background(Color.white.opacity(0.08)).padding(.vertical, 6)

                        Text("Pairing")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.70))

                        PairingSegment(method: $method)

                        if method == .qr {
                            QRBox(code: code)
                        } else {
                            CodeBox(
                                code: code,
                                onCopy: {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    UIPasteboard.general.string = code
                                },
                                onRegenerate: {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    code = PairCode.make()
                                }
                            )
                        }

                        if isEditingExisting {
                            Divider().background(Color.white.opacity(0.08)).padding(.vertical, 6)

                            Button {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                onDelete()
                            } label: {
                                Text("Remove device")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(Color.red.opacity(0.25))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(Color.red.opacity(0.35), lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)

                Spacer()
            }
        }
        .onAppear {
            name = initialName.isEmpty ? "" : initialName
            code = initialCode.isEmpty ? PairCode.make() : initialCode
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { focusName = !isEditingExisting }
        }
    }
}

private struct DevicesNameField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "ipad")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.65))

            TextField("Device name (e.g. iPad Front Counter)", text: $text)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled(true)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(.white.opacity(0.06))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct PairingSegment: View {
    @Binding var method: DeviceEditPairSheet.Method

    var body: some View {
        HStack(spacing: 10) {
            ForEach(DeviceEditPairSheet.Method.allCases) { m in
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    method = m
                } label: {
                    Text(m.rawValue)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(method == m ? .black : .white.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(method == m ? Color.white : Color.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.white.opacity(0.10), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct QRBox: View {
    let code: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(.white.opacity(0.10), lineWidth: 1)
                    )

                VStack(spacing: 10) {
                    Image(systemName: "qrcode")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))

                    Text(code)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            .frame(width: 150, height: 150)

            VStack(alignment: .leading, spacing: 8) {
                Text("Scan to pair")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))

                Text("On the iPad: Fastlane → Pair Device → Scan.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)

                Text("If camera is blocked, use Code.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
            }

            Spacer()
        }
        .padding(.top, 2)
    }
}

private struct CodeBox: View {
    let code: String
    let onCopy: () -> Void
    let onRegenerate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {

            HStack(spacing: 10) {
                Text(code)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(.white.opacity(0.10), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Button(action: onCopy) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(.white.opacity(0.10), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: onRegenerate) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(.white.opacity(0.10), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Text("Enter this code on the iPad to pair.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.top, 2)
    }
}



struct TeamModuleView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("miniAppId") private var miniAppId: Int = 12

    @StateObject private var api = TeamApiModel()

    @State private var editingIndex: Int? = nil
    @State private var showSheet = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black.opacity(0.98), Color.black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 14) {
                    topBar
                    header

                    GlassCard(corner: 22) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Team")
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.85))

                                Spacer()

                                if api.isLoading {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                        .tint(.white.opacity(0.7))
                                } else {
                                    Text("\(api.members.count)")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.55))
                                }
                            }

                            if let error = api.errorMessage {
                                Text(error)
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundStyle(.red.opacity(0.9))
                                    .padding(.vertical, 6)
                            }

                            if api.members.isEmpty && !api.isLoading && api.errorMessage == nil {
                                Text("No team members yet. Tap + to invite.")
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .padding(.vertical, 8)
                            } else {
                                ForEach(Array(api.members.enumerated()), id: \.element.id) { idx, member in
                                    TeamRow(member: member) {
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                        editingIndex = idx
                                        showSheet = true
                                    }
                                }
                            }
                        }
                    }

                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showSheet) {
            TeamInviteSheet(
                initialName: editingIndex.flatMap { api.members.indices.contains($0) ? api.members[$0].fullName ?? api.members[$0].phone : nil } ?? "",
                initialPhone: editingIndex.flatMap { api.members.indices.contains($0) ? api.members[$0].phone : nil } ?? "",
                initialRole: editingIndex.flatMap { api.members.indices.contains($0) ? api.members[$0].role : nil } ?? .employee,
                initialStatus: editingIndex.flatMap { api.members.indices.contains($0) ? api.members[$0].status : nil } ?? .active,
                isEditing: editingIndex != nil,
                onSave: { name, phone, role, status in
                    // for now local close + reload later after your upsert hookup
                    showSheet = false
                    editingIndex = nil
                    api.load(miniAppId: miniAppId)
                },
                onDelete: {
                    // hook real disable/delete endpoint later
                    showSheet = false
                    editingIndex = nil
                },
                onSendSMS: { name, phone, role in
                    // hook your real SMS logic later
                    UIPasteboard.general.string =
                    """
                    Fastlane invite

                    \(name), you were invited as \(role.title).

                    Open Fastlane to continue.
                    """
                },
                onShowQR: { _, _, _ in }
            )
            .presentationDetents([.height(650), .large])
            .presentationDragIndicator(.visible)
            .onDisappear {
                editingIndex = nil
            }
        }
        .onAppear {
            api.load(miniAppId: miniAppId)
        }
    }

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            Text("Team")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.88))

            Spacer()

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                editingIndex = nil
                showSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Invite by phone")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)

            Text("Identity is linked to the member’s phone. Invite by SMS.")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }
}

private struct TeamRow: View {
    let member: TeamMember
    let onTap: () -> Void

    private func relativeTime(from date: Date?) -> String {
        guard let date else { return "—" }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }

    private var statusText: String {
        member.status == .active ? "Active" : "Disabled"
    }

    private var statusColor: Color {
        member.status == .active ? .green : .white.opacity(0.35)
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Image(systemName: member.role.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 34, height: 34)
                    .background(.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(member.name)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))

                    Text("\(member.role.title) • \(member.phone)")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 6, height: 6)

                        Text("\(statusText) • updated \(relativeTime(from: member.updatedDate))")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.5))
                            .lineLimit(1)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.25))
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.08), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct TeamInviteSheet: View {
    let initialName: String
    let initialPhone: String
    let initialRole: TeamRole
    let initialStatus: TeamMemberStatus
    let isEditing: Bool

    let onSave: (String, String, TeamRole, TeamMemberStatus) -> Void
    let onDelete: () -> Void
    let onSendSMS: (String, String, TeamRole) -> Void
    let onShowQR: (String, String, TeamRole) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage("miniAppId") private var miniAppId: Int = 12

    @State private var name: String = ""
    @State private var phone: String = ""
    @State private var role: TeamRole = .employee
    @State private var status: TeamMemberStatus = .invited

    @State private var showSentToast = false
    @State private var sentToastTitle = "Invite prepared"
    @State private var sentToastSubtitle = "SMS message copied and ready to send"
    @State private var showFullScreenQR = false

    @FocusState private var focusName: Bool

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var qrURLString: String {
        let cleanPhone = phone.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? phone
        return "https://minis.studio/team?phone=\(cleanPhone)&miniAppId=\(miniAppId)"
    }

    private var qrURL: URL {
        URL(string: qrURLString)!
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.94).ignoresSafeArea()

            VStack(spacing: 14) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 40, height: 40)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text(isEditing ? "Member" : "Invite member")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))

                    Spacer()

                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        onSave(name, phone, role, status)
                    } label: {
                        Text("Save")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .background(canSave ? Color.white : Color.white.opacity(0.25))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSave)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                ScrollView {
                    VStack(spacing: 14) {
                        GlassCard(corner: 18) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Name")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.70))

                                TeamTextField(
                                    icon: "person.fill",
                                    placeholder: "Full name",
                                    text: $name
                                )
                                .focused($focusName)

                                Divider()
                                    .background(Color.white.opacity(0.08))
                                    .padding(.vertical, 6)

                                Text("Phone")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.70))

                                TeamTextField(
                                    icon: "phone.fill",
                                    placeholder: "Phone number",
                                    text: $phone
                                )

                                Divider()
                                    .background(Color.white.opacity(0.08))
                                    .padding(.vertical, 6)

                                Text("Role")
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.70))

                                RoleChips(selected: $role)

                                Text(role.help)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                        }

                        GlassCard(corner: 18) {
                            VStack(spacing: 14) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("Scan to join")
                                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.92))

                                        Text("The member scans this QR on their phone and verifies by SMS.")
                                            .font(.system(size: 12, weight: .medium, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.55))
                                    }

                                    Spacer()
                                }

                                Button {
                                    guard canSave else { return }
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    showFullScreenQR = true
                                    onShowQR(name, phone, role)
                                } label: {
                                    DotQRView(
                                        text: qrURLString,
                                        overlayLabel: "TEAM",
                                        logoKnockoutFraction: 0.35
                                    )
                                    .frame(width: 220, height: 220)
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.plain)
                                .disabled(!canSave)
                                .opacity(canSave ? 1 : 0.45)

                                Text(canSave ? "https://minis.studio/team?phone=\(phone)" : "Enter name and phone to generate invite")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.40))
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)

                                Button {
                                    guard canSave else { return }
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    onSendSMS(name, phone, role)

                                    sentToastTitle = "Invite prepared"
                                    sentToastSubtitle = "SMS message copied and ready to send"

                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                                        showSentToast = true
                                    }

                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
                                            showSentToast = false
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: "message.fill")
                                            .font(.system(size: 14, weight: .bold))
                                        Text("Send by SMS instead")
                                            .font(.system(size: 14, weight: .bold, design: .rounded))
                                        Spacer()
                                    }
                                    .foregroundStyle(.white.opacity(0.92))
                                    .padding(.horizontal, 12)
                                    .frame(height: 44)
                                    .background(.white.opacity(0.08))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(.white.opacity(0.10), lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .disabled(!canSave)
                                .opacity(canSave ? 1 : 0.55)
                            }
                        }

                        if isEditing {
                            GlassCard(corner: 18) {
                                VStack(alignment: .leading, spacing: 12) {
                                    Button {
                                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                        onDelete()
                                    } label: {
                                        Text("Remove member")
                                            .font(.system(size: 14, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 44)
                                            .background(Color.red.opacity(0.25))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(Color.red.opacity(0.35), lineWidth: 1)
                                            )
                                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                }

                Spacer(minLength: 0)
            }
        }
        .overlay(alignment: .top) {
            if showSentToast {
                InviteToast(
                    title: sentToastTitle,
                    subtitle: sentToastSubtitle,
                    systemImage: "checkmark.circle.fill"
                )
                .padding(.top, 18)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(999)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.9), value: showSentToast)
        .sheet(isPresented: $showFullScreenQR) {
            QRShareSheet(url: qrURL, title: "Invite to Team")
        }
        .onAppear {
            name = initialName
            phone = initialPhone
            role = initialRole
            status = initialStatus
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                focusName = !isEditing
            }
        }
    }
}

private struct InviteToast: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.green)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 16)
    }
}

private struct TeamTextField: View {
    let icon: String
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.65))

            TextField(placeholder, text: $text)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled(true)
                .keyboardType(icon == "phone.fill" ? .phonePad : .default)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(.white.opacity(0.06))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}



struct TeamQRInviteBox: View {
    let phone: String
    let onTap: () -> Void

    var qrURL: String {
        "https://minis.studio/team?phone=\(phone)"
    }

    var body: some View {
        HStack(spacing: 12) {

            Image(uiImage: generateQRCode(from: qrURL))
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .frame(width: 150, height: 150)

            VStack(alignment: .leading, spacing: 8) {

                Text("Scan to join")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.75))

                Text("Open Fastlane and scan this code.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))

                Button("Show QR full screen") {
                    onTap()
                }
                .font(.system(size: 13, weight: .bold, design: .rounded))
            }

            Spacer()
        }
    }
}


private struct RoleChips: View {
    @Binding var selected: TeamRole

    var body: some View {
        HStack(spacing: 10) {
            ForEach(TeamRole.allCases) { role in
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    selected = role
                } label: {
                    Text(role.short)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(selected == role ? .black : .white.opacity(0.85))
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(selected == role ? Color.white : Color.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.white.opacity(0.10), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct TeamMember: Identifiable, Decodable {
    let Id: Int
    let MiniAppId: Int
    var Phone: String
    var FullName: String?
    var Role: TeamRole
    var IsActive: Bool
    var InvitedByPhone: String?
    var VerifiedAt: String?
    var CreatedAt: String?
    var UpdatedAt: String?

    var id: Int { Id }

    var name: String {
        let trimmed = (FullName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Phone : trimmed
    }
    
    var updatedDate: Date? {
        guard let UpdatedAt else { return nil }
        return ISO8601DateFormatter().date(from: UpdatedAt)
    }

    var phone: String { Phone }
    var fullName: String? { FullName }
    var role: TeamRole { Role }
    var isActive: Bool { IsActive }
    var invitedByPhone: String? { InvitedByPhone }
    var verifiedAt: String? { VerifiedAt }
    var createdAt: String? { CreatedAt }
    var updatedAt: String? { UpdatedAt }

    var status: TeamMemberStatus {
        IsActive ? .active : .disabled
    }
}

 enum TeamMemberStatus {
     case invited
    case active
    case disabled
}

 enum TeamRole: String, CaseIterable, Identifiable, Decodable {
    case admin
    case manager
    case employee

    var id: String { rawValue }

    var title: String {
        switch self {
        case .admin: return "Admin"
        case .manager: return "Manager"
        case .employee: return "Employee"
        }
    }

    var short: String {
        switch self {
        case .admin: return "Admin"
        case .manager: return "Manager"
        case .employee: return "Employee"
        }
    }

    var icon: String {
        switch self {
        case .admin: return "sparkles"
        case .manager: return "briefcase.fill"
        case .employee: return "person.fill"
        }
    }

    var help: String {
        switch self {
        case .admin:
            return "Can change settings, invite team members, and manage devices."
        case .manager:
            return "Can run shifts, operate Cashpoint, and manage day-to-day operations."
        case .employee:
            return "Can use assigned work modes with limited access."
        }
    }
}


private struct TeamCodeBox: View {
    let code: String
    let onCopy: () -> Void
    let onRegenerate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(code)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(.white.opacity(0.10), lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Button(action: onCopy) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(.white.opacity(0.10), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: onRegenerate) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(.white.opacity(0.10), lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Text("Enter this code to join as \(codeRoleHint).")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.top, 2)
    }

    private var codeRoleHint: String { "team" }
}

// MARK: - Models



// MARK: - Invite code generator
private enum TeamInviteCode {
    static func make() -> String {
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<6).compactMap { _ in chars.randomElement() })
    }
}

 struct ModuleRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let onTap: () -> Void

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            onTap()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(width: 34, height: 34)
                    .background(.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))

                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.30))
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .background(.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.08), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

import SwiftUI

struct InviteLoginView: View {

    let inviterName: String
    let role: String
    let shopName: String
    let phone: String

    @Environment(\.dismiss) private var dismiss

    @State private var isSendingCode = false
    @State private var showCodeScreen = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black.opacity(0.98), Color.black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {

                // Back button
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 44, height: 44)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }

                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)

                // Title
                VStack(alignment: .leading, spacing: 10) {

                    Text("\(inviterName) invited you")
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)

                    Text("to join as a \(role)")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))

                    Text("in \(shopName)")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))

                    Text("Verify your phone number to continue.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, 24)

                // Phone card
                GlassCard(corner: 24) {

                    VStack(alignment: .leading, spacing: 14) {

                        Text("Phone")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.70))

                        Text(phone)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                            .frame(height: 48)
                            .background(.white.opacity(0.06))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(.white.opacity(0.10))
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 16))

                        Button {
                            guard !isSendingCode else { return }

                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            isSendingCode = true

                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                isSendingCode = false
                                showCodeScreen = true
                            }

                        } label: {

                            HStack(spacing: 10) {

                                if isSendingCode {
                                    ProgressView()
                                        .tint(.black)
                                } else {
                                    Image(systemName: "arrow.right")
                                }

                                Text(isSendingCode ? "Sending code..." : "Send verification code")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))

                                Spacer()
                            }
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .frame(height: 48)
                            .background(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 18)

                Spacer()
            }

            NavigationLink(
                destination: AdminCodeVerificationView(phone: phone)
                    .preferredColorScheme(.dark),
                isActive: $showCodeScreen
            ) { EmptyView() }
            .hidden()
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}
private struct LoginPhoneField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "phone.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.65))

            TextField("Phone number", text: $text)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .keyboardType(.phonePad)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
        }
        .padding(.horizontal, 12)
        .frame(height: 48)
        .background(.white.opacity(0.06))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}



struct AdminCodeVerificationView: View {
    let phone: String
    @Environment(\.dismiss) private var dismiss

    @State private var code: String = ""
    @FocusState private var focusCode: Bool

    private var canVerify: Bool {
        code.trimmingCharacters(in: .whitespacesAndNewlines).count >= 4
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black.opacity(0.98), Color.black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {

                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 44, height: 44)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)

                VStack(alignment: .leading, spacing: 10) {
                    Text("Enter verification code")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)

                    Text("We sent a code to \(phone).")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.62))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, 24)

                GlassCard(corner: 24) {
                    VStack(alignment: .leading, spacing: 14) {

                        TextField("Code", text: $code)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .keyboardType(.numberPad)
                            .focused($focusCode)

                        Button {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        } label: {
                            Text("Verify")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                                .background(canVerify ? Color.white : Color.white.opacity(0.25))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(!canVerify)
                    }
                }
                .padding(.horizontal, 18)

                Spacer()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(.dark)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                focusCode = true
            }
        }
    }
}


struct DeviceAccessQRView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black.opacity(0.98), Color.black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 44, height: 44)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)

                Spacer()

                VStack(spacing: 10) {
                    Text("Scan with your phone")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Open Fastlane on your phone and scan this QR to access this device.")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.62))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .stroke(.white.opacity(0.10), lineWidth: 1)
                        )

                    VStack(spacing: 12) {
                        Image(systemName: "qrcode")
                            .font(.system(size: 74, weight: .regular))
                            .foregroundStyle(.white.opacity(0.92))

                        Text("DEVICE-ACCESS")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                .frame(width: 260, height: 260)

                Text("This QR will later be linked to a real access session.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.50))

                Spacer()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(.dark)
    }
}

import SwiftUI

final class TeamApiModel: ObservableObject {
    @Published var members: [TeamMember] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func load(miniAppId: Int) {
        guard let url = URL(string: "https://minis.studio/api/team/get?miniAppId=\(miniAppId)") else {
            self.errorMessage = "Bad URL"
            return
        }

        isLoading = true
        errorMessage = nil

        URLSession.shared.dataTask(with: url) { data, response, error in
            DispatchQueue.main.async {
                self.isLoading = false
            }

            if let error = error {
                DispatchQueue.main.async {
                    self.errorMessage = error.localizedDescription
                }
                return
            }

            guard let data = data else {
                DispatchQueue.main.async {
                    self.errorMessage = "No data returned"
                }
                return
            }

            do {
                
                let decoded = try JSONDecoder.teamDecoder.decode(TeamGetResponse.self, from: data)
                DispatchQueue.main.async {
                    self.members = decoded.rows
                    self.errorMessage = nil
                }
            } catch {
                DispatchQueue.main.async {
                    self.errorMessage = error.localizedDescription
                }
            }
        }.resume()
    }
}

struct TeamGetResponse: Decodable {
    let ok: Bool
    let rows: [TeamMember]
}

private extension JSONDecoder {
    static var teamDecoder: JSONDecoder {
        JSONDecoder()
    }
}


func generateQRCode(from string: String) -> UIImage {
    let context = CIContext()
    let filter = CIFilter.qrCodeGenerator()
    
    filter.setValue(Data(string.utf8), forKey: "inputMessage")

    if let outputImage = filter.outputImage {
        let transform = CGAffineTransform(scaleX: 10, y: 10)
        let scaledImage = outputImage.transformed(by: transform)

        if let cgimg = context.createCGImage(scaledImage, from: scaledImage.extent) {
            return UIImage(cgImage: cgimg)
        }
    }

    return UIImage()
}
