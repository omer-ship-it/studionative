import SwiftUI

struct Tesla3: View {
    let embedded: Bool
    init(embedded: Bool = false) { self.embedded = embedded }

    @State private var showCreateShopFlow = false
    @State private var showCashpoint = false
    @State private var showMenu = false
    @State private var showSettings = false
    @Environment(\.dismiss) private var dismiss
    @State private var page: Int = 0
    @AppStorage("dashboard.showSetupFromOnboarding")
    private var showSetupFromOnboarding: Bool = false
    @State private var showAnalytics = false
    
    var body: some View {
        Group {
            if embedded {
                content
                    .navigationBarBackButtonHidden(true)
                    .navigationDestination(isPresented: $showSettings) {
                        SettingsView()
                            .preferredColorScheme(.dark)
                    }
            } else {
                NavigationStack {
                    content
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(isPresented: $showSettings) {
                            SettingsView()
                                .preferredColorScheme(.dark)
                        }
                }
            }
        }
    }

    private var content: some View {
        ZStack {
            RestaurantControlCenterMock(
                onOpenMenu: { showMenu = true },
                onOpenCashpoint: { showCashpoint = true },
                onCreateShop: { showCreateShopFlow = true },
                onOpenAnalytics: { showAnalytics = true },
                showSetupFromOnboarding: showSetupFromOnboarding,
                onDismissSetup: { showSetupFromOnboarding = false }
            )
            .preferredColorScheme(.dark)
            .padding(.top, embedded ? 60 : 0)
            NavigationLink(
                destination: AnalyticsV1View()
                    .preferredColorScheme(.dark),
                isActive: $showAnalytics
            ) { EmptyView() }
            .hidden()
            
            NavigationLink(
                destination: CashPointPushWrapper().preferredColorScheme(.dark),
                isActive: $showCashpoint
            ) { EmptyView() }
            .hidden()

            NavigationLink(
                destination: menuView()
                    .preferredColorScheme(.dark)
                    .toolbar(.hidden, for: .navigationBar),
                isActive: $showMenu
            ) { EmptyView() }
            .hidden()

            NavigationLink(
                destination: FastlaneOnboardingMock {
                    showCreateShopFlow = false
                }
                .preferredColorScheme(.dark)
                .toolbar(.hidden, for: .navigationBar),
                isActive: $showCreateShopFlow
            ) { EmptyView() }
            .hidden()

            // Top overlay buttons
            VStack {
                HStack {
                    if embedded {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.9))
                                .frame(width: 44, height: 44)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    if page == 0 {
                        Button {
                            showSettings = true
                        } label: {
                            Image(systemName: "line.3.horizontal")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(.ultraThinMaterial)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                Spacer()
            }
            .zIndex(9999)
        }
    }
}

// MARK: - Root Dashboard

struct RestaurantControlCenterMock: View {
    let onOpenMenu: () -> Void
    let onOpenCashpoint: () -> Void
    let onCreateShop: () -> Void
    let onOpenAnalytics: () -> Void

    let showSetupFromOnboarding: Bool
    let onDismissSetup: () -> Void
    
    @State private var showAnalytics = false
  
    @Namespace private var magic
    @StateObject private var vm = DashboardVM()

    @State private var shops: [ShopOption] = []
    @State private var selectedShop: ShopOption = .init(id: 12, name: "Beit Haam")
   

    
    var body: some View {
        ZStack {
           

            LinearGradient(
                colors: [Color.black.opacity(0.45), .clear],
                startPoint: .top,
                endPoint: .center
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
          

            ExecutiveBriefMock(
                onTapMenu: onOpenMenu,
                onTapCashpoint: onOpenCashpoint,
                onTapAnalytics: onOpenAnalytics,
                showSetupFromOnboarding: showSetupFromOnboarding,
                onDismissSetup: onDismissSetup,
                onCreateShop: onCreateShop,
                magic: magic,
                selfOrderingPct: vm.selfOrderingPctOfOrders,
                selfOrderingSubtitle: "Self orders",
                turnover: vm.turnover,
                orders: vm.orders,
                aov: vm.aov,
                lastUpdatedAt: vm.lastUpdatedAt,
                deltaText: vm.turnoverDeltaText,
                selectedShop: $selectedShop,
                shops: shops
            )
           
        }
       
        .onAppear {
            let loadedOwner = OwnerShopsStore.load()

            let loaded: [ShopOption] = loadedOwner.enumerated().map { idx, s in
                ShopOption(id: 12 + idx, name: s.name)
            }

            if loaded.isEmpty {
                let created = OwnerShopsStore.addShop(name: "Beit Haam")
                shops = [ShopOption(id: 12, name: created.name)]
                selectedShop = shops[0]
            } else {
                shops = loaded
                if let match = loaded.first(where: { $0.name == selectedShop.name }) {
                    selectedShop = match
                } else {
                    selectedShop = loaded[0]
                }
            }

            vm.startPolling(miniAppId: selectedShop.id)
        }
        .onChange(of: selectedShop.id) { newId in
            vm.startPolling(miniAppId: newId)
        }
        .onDisappear {
            vm.stopPolling()
        }
    }
}

// MARK: - Executive Brief

private struct ExecutiveBriefMock: View {
    let onTapMenu: () -> Void
    let onTapCashpoint: () -> Void
    let onTapAnalytics: () -> Void
    let showSetupFromOnboarding: Bool
    let onDismissSetup: () -> Void
    let onCreateShop: () -> Void

    let magic: Namespace.ID
    let selfOrderingPct: Double
    let selfOrderingSubtitle: String

    let turnover: Int
    let orders: Int
    let aov: Double
    let lastUpdatedAt: Date?
    let deltaText: String
    @Binding var selectedShop: ShopOption
    let shops: [ShopOption]

    private let secondary = Color.white.opacity(0.86)

    private var metaLine: String {
        let aovInt = Int(aov.rounded(.toNearestOrAwayFromZero))
        let oph = ordersPerHourSince8amIsrael(orders: orders)
        return "\(orders) orders · ₪\(aovInt) Avg · \(String(format: "%.0f", oph))/hr"
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 18) {
                ShopTopBar(
                    selectedShop: $selectedShop,
                    shops: shops,
                    onCreateShop: onCreateShop
                )

                if showSetupFromOnboarding {
                    GlassCard(corner: 26) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Finish setup")
                                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.92))

                                    Text("Step 1 — Add your products")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.70))
                                }

                                Spacer()

                                Button {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    onDismissSetup()
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white.opacity(0.75))
                                        .frame(width: 28, height: 28)
                                        .background(.white.opacity(0.06))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(.plain)
                            }

                            Text("Add 3–5 items and your Mini App + kiosks become ready.")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.72))

                            HStack(spacing: 12) {
                                Button {
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    onTapMenu()
                                    onDismissSetup()
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "menucard.fill")
                                            .font(.system(size: 14, weight: .bold))
                                        Text("Create Menu")
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                    }
                                    .foregroundStyle(.black)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    onTapCashpoint()
                                    onDismissSetup()
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "hand.point.up.braille.fill")
                                            .font(.system(size: 14, weight: .bold))
                                        Text("Cashpoint")
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                    }
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 48)
                                    .background(.white.opacity(0.10))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(.white.opacity(0.12), lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                FancyHeroHeader(
                    magic: magic,
                    turnover: turnover,
                    meta: metaLine,
                    selfOrderingPct: selfOrderingPct,
                    selfOrderingSubtitle: selfOrderingSubtitle
                )
                .padding(.top, 8)

                TeslaControlsRow(
                    onMenu: onTapMenu,
                    onCashpoint: onTapCashpoint,
                    onAnalytics: onTapAnalytics
                )
                .padding(.top, 6)
                
                ManagerDailySummaryCard()
                    .padding(.top, 20)

                InsightsCard()
                    .padding(.top, 20)

            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
        }
    }
}

// MARK: - Summary / Insights

private struct ManagerEntry {
    let badge: RowBadge
    let title: String
    let message: String
}

private struct ManagerDailySummaryCard: View {
    private let secondary = Color.white.opacity(0.86)
    private let titleColor = Color.white
    private let entries: [ManagerEntry] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("MANAGER SUMMARY")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(titleColor)

                Spacer()

                Text("Last 3 days")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondary)
            }

            if entries.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No summaries yet.")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))

                    Text("Daily manager insights will appear here automatically as your system runs.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .padding(.vertical, 8)
            } else {
                VStack(spacing: 10) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                        BriefRow(
                            badge: entry.badge,
                            title: entry.title,
                            message: entry.message,
                            rightLabel: "Read more ›"
                        )

                        if index < entries.count - 1 {
                            DividerHairline()
                        }
                    }
                }
            }
        }
    }
}

private struct AIInsight {
    let badge: RowBadge
    let title: String
    let message: String
}

private struct InsightsCard: View {
    private let secondary = Color.white.opacity(0.86)
    private let titleColor = Color.white
    private let insights: [AIInsight] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("AI INSIGHTS")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(titleColor)

                Spacer()

                Text("Newest 3")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondary)
            }

            if insights.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("System learning in progress.")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))

                    Text("AI insights will appear once enough activity is detected.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .padding(.vertical, 8)
            } else {
                VStack(spacing: 10) {
                    ForEach(Array(insights.enumerated()), id: \.offset) { index, insight in
                        BriefRow(
                            badge: insight.badge,
                            title: insight.title,
                            message: insight.message,
                            rightLabel: "Read more ›"
                        )

                        if index < insights.count - 1 {
                            DividerHairline()
                        }
                    }
                }
            }
        }
    }
}

private enum RowBadge {
    case neutral
    case accent
    case warning

    var color: Color {
        switch self {
        case .neutral: return .white.opacity(0.10)
        case .accent:  return MiniTint.accent.opacity(0.22)
        case .warning: return Color(red: 1.00, green: 0.75, blue: 0.30).opacity(0.22)
        }
    }

    var stroke: Color {
        switch self {
        case .neutral: return .white.opacity(0.10)
        case .accent:  return MiniTint.accent.opacity(0.30)
        case .warning: return Color(red: 1.00, green: 0.75, blue: 0.30).opacity(0.30)
        }
    }
}

private struct BriefRow: View {
    let badge: RowBadge
    let title: String
    let message: String
    let rightLabel: String

    private let secondary = Color.white.opacity(0.86)
    private let bodyColor = Color.white.opacity(0.78)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondary)

                Spacer()

                Text(rightLabel)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(secondary)
            }

            Text(message)
                .font(.system(size: 13, weight: .regular, design: .rounded))
                .foregroundStyle(bodyColor)
                .lineLimit(3)
        }
    }
}

// MARK: - CashPoint wrapper

struct CashPointPushWrapper: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("cashpoint.pushMode") private var cashpointPushMode: Bool = false

    var body: some View {
        ZStack {
            CashPointView()
                .preferredColorScheme(.dark)

            VStack {
                HStack {
                    Button(action: {
                        cashpointPushMode = false
                        dismiss()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.86))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    Spacer()
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
        }
        .onAppear { cashpointPushMode = true }
        .onDisappear { cashpointPushMode = false }
    }
}

// MARK: - Shared UI

private struct ShopTopBar: View {
    @Binding var selectedShop: ShopOption
    let shops: [ShopOption]
    let onCreateShop: () -> Void

    private let secondary = Color.white.opacity(0.86)

    var body: some View {
        HStack(alignment: .center) {
            Menu {
                ForEach(shops) { shop in
                    Button {
                        selectedShop = shop
                    } label: {
                        Text(shop.name)
                    }
                }

                Divider()

                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    onCreateShop()
                } label: {
                    Label("Create a shop", systemImage: "plus")
                }
            } label: {
                HStack(spacing: 6) {
                    Text("Beit Haam today")
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundStyle(secondary)

                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
    }
}

private struct FancyHeroHeader: View {
    let magic: Namespace.ID
    let turnover: Int
    let meta: String
    let selfOrderingPct: Double
    let selfOrderingSubtitle: String

    private let secondary = Color.white.opacity(0.86)
    private let bodySoft = Color.white.opacity(0.74)

    private var pctText: String {
        "\(Int(selfOrderingPct.rounded()))%"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(turnover, format: .number)
                .font(.system(size: 66, weight: .regular, design: .rounded))
                .monospacedDigit()
                .tracking(-0.9)
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.25), value: turnover)

            Text(meta)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(secondary)

            Text(pctText)
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundStyle(.green)
                .monospacedDigit()
                .padding(.top, 10)
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.25), value: selfOrderingPct)

            HStack(spacing: 20) {
                Text(selfOrderingSubtitle)
            }
            .font(.system(size: 14, weight: .medium, design: .rounded))
            .foregroundStyle(secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}


private struct TeslaControlsRow: View {
    let onMenu: () -> Void
    let onCashpoint: () -> Void
    let onAnalytics: () -> Void

    var body: some View {
        HStack(spacing: 26) {
            TeslaControlButton(title: "MENU", systemImage: "menucard.fill", action: onMenu)
            TeslaControlButton(title: "CASHPOINT", systemImage: "hand.point.up.braille.fill", action: onCashpoint)
            TeslaControlButton(title: "ANALYTICS", systemImage: "chart.xyaxis.line", action: onAnalytics)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

private struct TeslaControlButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .tracking(1.0)

                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.05))

                    Circle()
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)

                    Image(systemName: systemImage)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
                .frame(width: 56, height: 56)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct GlassCard<Content: View>: View {
    var corner: CGFloat = 24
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

private struct DividerHairline: View {
    var body: some View {
        Rectangle()
            .fill(.white.opacity(0.10))
            .frame(height: 1)
            .padding(.vertical, 2)
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var showDevices = false
    @State private var showTeam = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.black.opacity(0.98), Color.black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 16) {
                    topBar
                    header
                    settingsList
                    Spacer(minLength: 24)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
            }

            NavigationLink(
                destination: DevicesModuleView().preferredColorScheme(.dark),
                isActive: $showDevices
            ) { EmptyView() }
            .hidden()

            NavigationLink(
                destination: TeamModuleView().preferredColorScheme(.dark),
                isActive: $showTeam
            ) { EmptyView() }
            .hidden()
        }
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(.dark)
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

            Text("Settings")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.88))

            Spacer()

            Image(systemName: "gearshape.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
                .frame(width: 44, height: 44)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Settings")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)

            Text("Manage paired devices and team access.")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.62))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }

    private var settingsList: some View {
        VStack(spacing: 10) {
            ModuleRow(
                title: "Devices",
                subtitle: "Pair iPads and manage kiosk devices",
                icon: "ipad.and.iphone"
            ) {
                showDevices = true
            }

            ModuleRow(
                title: "Team",
                subtitle: "Admins, managers and staff access",
                icon: "person.3.fill"
            ) {
                showTeam = true
            }
        }
        .padding(.top, 8)
    }
}

