import SwiftUI

struct WildeHotelMiniAppMockup: View {
    @State private var selectedCategory: String = "All"
    private let debugCategories = ["All","Room Service","Housekeeping","Experiences","Transport","Spa"]
    @State private var selectedTab: HotelTab = .stay
    @State private var roomUnlocked = false
    @State private var showCheckInSheet = false
    @State private var showRoomServiceSheet = false
    @State private var showConciergeSheet = false
    @State private var guestName: String = "Omer"

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color(hex: "F5F1EB"), Color(hex: "E9DED0"), Color(hex: "D8C6B4")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        hero
                        if selectedTab == .stay { stayContent }
                        if selectedTab == .services { servicesContent }
                        if selectedTab == .discover { discoverContent }
                        if selectedTab == .offers { offersContent }
                        bottomSpacing
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 90)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text("Wilde")
                            .font(.system(size: 19, weight: .semibold, design: .serif))
                            .foregroundStyle(Color(hex: "2E2739"))
                        Text("Apartment freedom, hotel comforts")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.black.opacity(0.55))
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showConciergeSheet = true
                    } label: {
                        ZStack {
                            Circle().fill(.white.opacity(0.75))
                            Image(systemName: "sparkles")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color(hex: "2E2739"))
                        }
                        .frame(width: 34, height: 34)
                    }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                categoryDebugBar
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 8)
                    .background(.clear)
            }
            .safeAreaInset(edge: .bottom) {
                tabBar
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
            }
            .sheet(isPresented: $showCheckInSheet) { checkInSheet }
            .sheet(isPresented: $showRoomServiceSheet) { roomServiceSheet }
            .sheet(isPresented: $showConciergeSheet) { conciergeSheet }
        }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "2E2739"), Color(hex: "4A4257")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(height: 240)
                .overlay(alignment: .topTrailing) {
                    Text("Demo")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color(hex: "2E2739"))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(hex: "E8D8C7"))
                        .clipShape(Capsule())
                        .padding(16)
                }

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "building.2.crop.circle")
                    Text("Wilde London Covent Garden")
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.82))

                Text("Good afternoon, \(guestName)")
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(.white)

                Text("Your stay companion for check-in, room access, room service and local experiences.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                    .lineSpacing(2)

                HStack(spacing: 10) {
                    actionPill(title: roomUnlocked ? "Room unlocked" : "Open room", icon: roomUnlocked ? "checkmark.circle.fill" : "door.left.hand.open", dark: false) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                            roomUnlocked.toggle()
                        }
                    }

                    actionPill(title: "Check in", icon: "person.crop.rectangle", dark: true) {
                        showCheckInSheet = true
                    }
                }
            }
            .padding(22)
        }
    }

    private var stayContent: some View {
        VStack(spacing: 16) {
            infoCard {
                VStack(alignment: .leading, spacing: 14) {
                    sectionTitle("Your stay")
                    HStack(spacing: 12) {
                        statCard(title: "Room", value: "508", icon: "bed.double.fill")
                        statCard(title: "Check-out", value: "11:00", icon: "clock.fill")
                        statCard(title: "Nights", value: "3", icon: "moon.stars.fill")
                    }
                    HStack(spacing: 10) {
                        quickStayButton(title: "Wi-Fi", subtitle: "Wilde_Guest_5G", icon: "wifi")
                        quickStayButton(title: "Breakfast", subtitle: "7:00–10:30", icon: "cup.and.saucer.fill")
                    }
                }
            }

            infoCard {
                VStack(alignment: .leading, spacing: 14) {
                    sectionTitle("Quick actions")
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                        serviceTile(title: "Room service", subtitle: "Order to room", icon: "fork.knife", tint: Color(hex: "D9C4AF")) {
                            showRoomServiceSheet = true
                        }
                        serviceTile(title: "Housekeeping", subtitle: "Fresh towels & more", icon: "sparkles", tint: Color(hex: "E8DCCF")) {}
                        serviceTile(title: "Late checkout", subtitle: "Request extension", icon: "calendar.badge.clock", tint: Color(hex: "DCCAB8")) {}
                        serviceTile(title: "Reception", subtitle: "Chat or call", icon: "person.crop.square.fill", tint: Color(hex: "EDE4D9")) {
                            showConciergeSheet = true
                        }
                    }
                }
            }

            infoCard {
                VStack(alignment: .leading, spacing: 14) {
                    sectionTitle("Today at Wilde")
                    timelineRow(time: "16:00", title: "Priority self check-in", subtitle: "Skip reception and confirm your stay instantly")
                    timelineRow(time: "18:30", title: "Aperitif at the bar", subtitle: "Guests get 10% off signature cocktails tonight")
                    timelineRow(time: "20:00", title: "Table at nearby partner restaurant", subtitle: "Reserve in one tap from the Discover tab")
                }
            }
        }
    }

    private var servicesContent: some View {
        VStack(spacing: 16) {
            infoCard {
                VStack(alignment: .leading, spacing: 14) {
                    sectionTitle("Room service")
                    Text("Breakfast in bed, late-night bites, wine, coffee and in-room essentials.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.black.opacity(0.58))

                    VStack(spacing: 12) {
                        roomServiceHeroItem(name: "Signature breakfast", subtitle: "Fresh pastry, eggs, fruit, juice and coffee", eta: "15–20 min", price: "£22")
                        roomServiceHeroItem(name: "Late-night comfort", subtitle: "Club sandwich, fries and sparkling water", eta: "20–25 min", price: "£19")
                        roomServiceHeroItem(name: "Wine & cheese", subtitle: "A premium in-room evening setup for two", eta: "10 min", price: "£32")
                    }

                    Button {
                        showRoomServiceSheet = true
                    } label: {
                        HStack {
                            Image(systemName: "fork.knife")
                            Text("Open full room service menu")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .frame(maxWidth: .infinity)
                        .background(Color(hex: "2E2739"))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
            }

            infoCard {
                VStack(alignment: .leading, spacing: 14) {
                    sectionTitle("Guest services")
                    serviceListRow(icon: "key.fill", title: "Digital key", subtitle: "Open room and main entrance")
                    serviceListRow(icon: "shower.fill", title: "Housekeeping", subtitle: "Cleaning, towels, linen, amenities")
                    serviceListRow(icon: "fork.knife", title: "In-room dining", subtitle: "Breakfast, snacks, wine, late-night bites")
                    serviceListRow(icon: "car.fill", title: "Airport transfer", subtitle: "Arrange pickup and dropoff")
                    serviceListRow(icon: "wrench.and.screwdriver.fill", title: "Report an issue", subtitle: "AC, TV, noise or maintenance")
                }
            }

            infoCard {
                VStack(alignment: .leading, spacing: 14) {
                    sectionTitle("Wellness & hotel")
                    HStack(spacing: 12) {
                        featureBadge(title: "Fitness room", icon: "figure.strengthtraining.traditional")
                        featureBadge(title: "Laundry room", icon: "washer")
                        featureBadge(title: "24h reception", icon: "clock.badge.checkmark")
                    }
                }
            }
        }
    }

    private var discoverContent: some View {
        VStack(spacing: 16) {
            infoCard {
                VStack(alignment: .leading, spacing: 14) {
                    sectionTitle("Around the hotel")
                    discoverCard(title: "The Barbary", subtitle: "Mediterranean dinner • 7 min walk", badge: "Reserve")
                    discoverCard(title: "Royal Opera House", subtitle: "Tonight’s performance • Best seats available", badge: "Book")
                    discoverCard(title: "Private city tour", subtitle: "Morning & sunset departures", badge: "Explore")
                }
            }

            infoCard {
                VStack(alignment: .leading, spacing: 14) {
                    sectionTitle("Local essentials")
                    HStack(spacing: 12) {
                        miniIconCard(title: "Taxi", icon: "car.fill")
                        miniIconCard(title: "Metro", icon: "tram.fill")
                        miniIconCard(title: "Pharmacy", icon: "cross.case.fill")
                        miniIconCard(title: "Coffee", icon: "cup.and.saucer.fill")
                    }
                }
            }
        }
    }

    private var offersContent: some View {
        VStack(spacing: 16) {
            offerCard(title: "Late checkout until 2pm", subtitle: "Keep the room longer and enjoy a slower morning.", price: "£25")
            offerCard(title: "Breakfast bag to go", subtitle: "Fresh coffee, pastry, fruit and juice ready downstairs.", price: "£12")
            offerCard(title: "Suite upgrade tonight", subtitle: "Move to a larger studio with a city view.", price: "£49")
        }
    }

    private var categoryDebugBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(debugCategories, id: \.self) { cat in
                    Button {
                        selectedCategory = cat
                    } label: {
                        Text(cat)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(selectedCategory == cat ? .white : Color(hex: "2E2739"))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                selectedCategory == cat
                                ? AnyShapeStyle(Color(hex: "2E2739"))
                                : AnyShapeStyle(.thinMaterial)
                            )
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 6)
        }
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var tabBar: some View {
        HStack(spacing: 8) {
            ForEach(HotelTab.allCases) { tab in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 16, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(selectedTab == tab ? .white : Color(hex: "2E2739"))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(selectedTab == tab ? Color(hex: "2E2739") : .white.opacity(0.7))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        }
        .padding(8)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var checkInSheet: some View {
        NavigationStack {
            VStack(spacing: 18) {
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color(hex: "2E2739"))
                    .frame(height: 170)
                    .overlay {
                        VStack(spacing: 10) {
                            Image(systemName: "person.text.rectangle.fill")
                                .font(.system(size: 38))
                                .foregroundStyle(.white)
                            Text("Online check-in")
                                .font(.system(size: 24, weight: .bold, design: .serif))
                                .foregroundStyle(.white)
                            Text("Confirm your details, upload ID, and head straight to your room.")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.white.opacity(0.84))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 20)
                        }
                    }

                VStack(spacing: 12) {
                    formField(title: "Reservation", value: "WLD-204981")
                    formField(title: "Guest", value: "Omer Eilam")
                    formField(title: "Arrival", value: "Today • 15:00")
                }

                Button {
                } label: {
                    Text("Complete check-in")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color(hex: "2E2739"))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                Spacer()
            }
            .padding(20)
            .background(Color(hex: "F7F2EC").ignoresSafeArea())
        }
        .presentationDetents([.large])
    }

    private var roomServiceSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    roomServiceItem(name: "Wilde breakfast", subtitle: "Granola, yoghurt, berries, croissant", price: "£18")
                    roomServiceItem(name: "Club sandwich", subtitle: "Fries, salad, aioli", price: "£19")
                    roomServiceItem(name: "Cheese board & wine", subtitle: "Perfect for a quiet evening in", price: "£28")
                }
                .padding(20)
            }
            .navigationTitle("Room service")
            .toolbarColorScheme(.light, for: .navigationBar)
            .background(Color(hex: "F7F2EC").ignoresSafeArea())
        }
        .presentationDetents([.medium, .large])
    }

    private var conciergeSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Wilde Concierge")
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(Color(hex: "2E2739"))

                Text("How can we make your stay better?")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.black.opacity(0.6))

                conciergeBubble("Can you book me a table for two nearby?")
                conciergeBubble("I’d like a late checkout tomorrow.")
                conciergeBubble("Please send two extra towels to room 508.")

                Spacer()
            }
            .padding(20)
            .background(Color(hex: "F7F2EC").ignoresSafeArea())
        }
        .presentationDetents([.medium])
    }

    private var bottomSpacing: some View {
        Color.clear.frame(height: 20)
    }

    private func actionPill(title: String, icon: String, dark: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                Text(title)
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(dark ? Color(hex: "2E2739") : .white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(dark ? Color(hex: "E8D8C7") : Color.white.opacity(0.14))
            .clipShape(Capsule())
        }
    }

    private func infoCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.74))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.6), lineWidth: 1)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 20, weight: .bold, design: .serif))
            .foregroundStyle(Color(hex: "2E2739"))
    }

    private func statCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color(hex: "2E2739"))
            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color(hex: "2E2739"))
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.black.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white.opacity(0.8))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func quickStayButton(title: String, subtitle: String, icon: String) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(hex: "E7D7C7"))
                    .frame(width: 42, height: 42)
                Image(systemName: icon)
                    .foregroundStyle(Color(hex: "2E2739"))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.black.opacity(0.55))
            }
            Spacer()
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.8))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func serviceTile(title: String, subtitle: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(tint)
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color(hex: "2E2739"))
                }
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(hex: "2E2739"))
                    .multilineTextAlignment(.leading)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.black.opacity(0.58))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 136, alignment: .leading)
            .padding(14)
            .background(Color.white.opacity(0.82))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private func timelineRow(time: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(time)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color(hex: "2E2739"))
                .frame(width: 50, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.black.opacity(0.58))
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }

    private func serviceListRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color(hex: "E8D8C7"))
                Image(systemName: icon)
                    .foregroundStyle(Color(hex: "2E2739"))
            }
            .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.black.opacity(0.58))
            }
            Spacer()
        }
    }

    private func featureBadge(title: String, icon: String) -> some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(Color(hex: "E8D8C7"))
                Image(systemName: icon)
                    .foregroundStyle(Color(hex: "2E2739"))
            }
            .frame(width: 54, height: 54)
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(Color(hex: "2E2739"))
        }
        .frame(maxWidth: .infinity)
    }

    private func discoverCard(title: String, subtitle: String, badge: String) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 18)
                .fill(
                    LinearGradient(colors: [Color(hex: "D8C3AD"), Color(hex: "EFE4D8")], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: 76, height: 76)
                .overlay {
                    Image(systemName: "sparkles.tv")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Color(hex: "2E2739"))
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(hex: "2E2739"))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.black.opacity(0.58))
            }

            Spacer()

            Text(badge)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color(hex: "2E2739"))
                .clipShape(Capsule())
        }
        .padding(12)
        .background(Color.white.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func miniIconCard(title: String, icon: String) -> some View {
        VStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color.white.opacity(0.86))
                    .frame(height: 62)
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color(hex: "2E2739"))
            }
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(hex: "2E2739"))
        }
        .frame(maxWidth: .infinity)
    }

    private func offerCard(title: String, subtitle: String, price: String) -> some View {
        infoCard {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.system(size: 19, weight: .bold, design: .serif))
                        .foregroundStyle(Color(hex: "2E2739"))
                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.black.opacity(0.58))
                    Button {
                    } label: {
                        Text("Add to stay")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Color(hex: "2E2739"))
                            .clipShape(Capsule())
                    }
                }

                Spacer()

                Text(price)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Color(hex: "2E2739"))
            }
        }
    }

    private func formField(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.black.opacity(0.5))
            Text(value)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color(hex: "2E2739"))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func roomServiceHeroItem(name: String, subtitle: String, eta: String, price: String) -> some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 20)
                .fill(
                    LinearGradient(colors: [Color(hex: "D1B79C"), Color(hex: "F3EAE0")], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: 86, height: 86)
                .overlay {
                    Image(systemName: "fork.knife.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Color(hex: "2E2739"))
                }

            VStack(alignment: .leading, spacing: 5) {
                Text(name)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color(hex: "2E2739"))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.black.opacity(0.58))
                    .lineLimit(2)
                HStack(spacing: 8) {
                    Label(eta, systemImage: "clock")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.black.opacity(0.55))
                    Text(price)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: "2E2739"))
                }
            }

            Spacer()

            Button {
                showRoomServiceSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color(hex: "2E2739"))
                    .clipShape(Circle())
            }
        }
        .padding(14)
        .background(.white.opacity(0.84))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func roomServiceItem(name: String, subtitle: String, price: String) -> some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 20)
                .fill(
                    LinearGradient(colors: [Color(hex: "D7C0A7"), Color(hex: "F1E7DB")], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(width: 82, height: 82)
                .overlay {
                    Image(systemName: "fork.knife.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Color(hex: "2E2739"))
                }

            VStack(alignment: .leading, spacing: 5) {
                Text(name)
                    .font(.system(size: 16, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.black.opacity(0.58))
                Text(price)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(hex: "2E2739"))
            }

            Spacer()

            Button {
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color(hex: "2E2739"))
                    .clipShape(Circle())
            }
        }
        .padding(14)
        .background(.white.opacity(0.85))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func conciergeBubble(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color(hex: "2E2739"))
                .padding(14)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            Spacer()
        }
    }
}

enum HotelTab: CaseIterable, Identifiable {
    case stay, services, discover, offers

    var id: String { title }

    var title: String {
        switch self {
        case .stay: return "Stay"
        case .services: return "Services"
        case .discover: return "Discover"
        case .offers: return "Offers"
        }
    }

    var icon: String {
        switch self {
        case .stay: return "house.fill"
        case .services: return "bell.fill"
        case .discover: return "map.fill"
        case .offers: return "sparkles"
        }
    }
}

