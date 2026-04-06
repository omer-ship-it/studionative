import SwiftUI

struct WildeMinitelGridMockup: View {
    @State private var selectedCuisine: String = "All"
    @State private var guestName: String = "Omer"
    @State private var selectedRestaurant: MiniRestaurant?
    @State private var basketCount: Int = 2
    @State private var basketTotal: Double = 31.50

    private let cuisines = ["All", "Top picks", "Breakfast", "Burgers", "Italian", "Asian", "Healthy", "Dessert"]

    private let restaurants: [MiniRestaurant] = [
        .init(
            name: "Pasta Atelier",
            subtitle: "Fresh pasta",
            cuisine: "Italian",
            eta: "18–24 min",
            fee: "£5.99",
            rating: "4.8",
            badge: "Top pick",
            imageURL: "https://picsum.photos/seed/pastaatelier/600/420",
            accent: "D8C3AD"
        ),
        .init(
            name: "Lucky Dumpling",
            subtitle: "Asian comfort",
            cuisine: "Asian",
            eta: "15–22 min",
            fee: "£5.99",
            rating: "4.9",
            badge: "Fastest",
            imageURL: "https://picsum.photos/seed/luckydumpling/600/420",
            accent: "D9C4AF"
        ),
        .init(
            name: "Morning Society",
            subtitle: "Breakfast & coffee",
            cuisine: "Breakfast",
            eta: "12–18 min",
            fee: "£4.99",
            rating: "4.7",
            badge: "Morning",
            imageURL: "https://picsum.photos/seed/morningsociety/600/420",
            accent: "E8DCCF"
        ),
        .init(
            name: "Patty Room",
            subtitle: "Smash burgers",
            cuisine: "Burgers",
            eta: "18–25 min",
            fee: "£5.99",
            rating: "4.6",
            badge: "Best seller",
            imageURL: "https://picsum.photos/seed/pattyroom/600/420",
            accent: "DCCAB8"
        ),
        .init(
            name: "Green Table",
            subtitle: "Bowls & salads",
            cuisine: "Healthy",
            eta: "14–20 min",
            fee: "£4.99",
            rating: "4.8",
            badge: "Healthy",
            imageURL: "https://picsum.photos/seed/greentable/600/420",
            accent: "EDE4D9"
        ),
        .init(
            name: "Pizza Sera",
            subtitle: "Wood-fired pizza",
            cuisine: "Italian",
            eta: "20–28 min",
            fee: "£5.99",
            rating: "4.7",
            badge: "For two",
            imageURL: "https://picsum.photos/seed/pizzasera/600/420",
            accent: "D7C0A7"
        ),
        .init(
            name: "Seoul Bites",
            subtitle: "Korean chicken",
            cuisine: "Asian",
            eta: "16–24 min",
            fee: "£5.99",
            rating: "4.8",
            badge: "Late-night",
            imageURL: "https://picsum.photos/seed/seoulbites/600/420",
            accent: "D1B79C"
        ),
        .init(
            name: "Sweet Corner",
            subtitle: "Desserts & cookies",
            cuisine: "Dessert",
            eta: "12–18 min",
            fee: "£4.99",
            rating: "4.7",
            badge: "Treat",
            imageURL: "https://picsum.photos/seed/sweetcorner/600/420",
            accent: "E7D7C7"
        ),
        .init(
            name: "Brew & Butter",
            subtitle: "Toasties & coffee",
            cuisine: "Breakfast",
            eta: "12–18 min",
            fee: "£4.99",
            rating: "4.6",
            badge: "Coffee run",
            imageURL: "https://picsum.photos/seed/brewbutter/600/420",
            accent: "E8D8C7"
        ),
        .init(
            name: "Levant Plate",
            subtitle: "Middle Eastern",
            cuisine: "Healthy",
            eta: "18–26 min",
            fee: "£5.99",
            rating: "4.9",
            badge: "Premium",
            imageURL: "https://picsum.photos/seed/levantplate/600/420",
            accent: "D8C6B4"
        )
    ]

    private var filteredRestaurants: [MiniRestaurant] {
        restaurants.filter { item in
            if selectedCuisine == "All" { return true }
            if selectedCuisine == "Top picks" {
                return item.badge == "Top pick" || item.badge == "Best seller" || item.badge == "Fastest" || item.badge == "Premium"
            }
            return item.cuisine == selectedCuisine
        }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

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
                        cuisineBar
                        remoteGridSection
                        Color.clear.frame(height: 95)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text("Wilde")
                            .font(.system(size: 19, weight: .semibold, design: .serif))
                            .foregroundStyle(Color(hex: "2E2739"))
                        Text("Room service")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.black.opacity(0.55))
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {} label: {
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
            .safeAreaInset(edge: .bottom) {
                basketBar
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
            }
            .sheet(item: $selectedRestaurant) { restaurant in
                restaurantSheet(restaurant)
            }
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
                .frame(height: 215)
                .overlay(alignment: .topTrailing) {
                    Text("Room 508")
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
                    Image(systemName: "fork.knife.circle.fill")
                    Text("Wilde room service")
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.82))

                Text("Good evening, \(guestName)")
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(.white)

                Text("Choose from 10 curated kitchens and have room service delivered directly to your door.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                    .lineSpacing(2)

                HStack(spacing: 8) {
                    heroPill("10 kitchens", icon: "square.grid.2x2.fill")
                    heroPill("From 12 min", icon: "clock.fill")
                    heroPill("To room 508", icon: "bed.double.fill")
                }
            }
            .padding(22)
        }
    }

    private var cuisineBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(cuisines, id: \.self) { cat in
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            selectedCuisine = cat
                        }
                    } label: {
                        Text(cat)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(selectedCuisine == cat ? 1 : 0.85))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(
                                selectedCuisine == cat
                                ? AnyShapeStyle(Color(hex: "2E2739"))
                                : AnyShapeStyle(Color.white.opacity(0.18))
                            )
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(selectedCuisine == cat ? 0 : 0.22), lineWidth: 1)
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

    private var remoteGridSection: some View {
        VStack(spacing: 16) {
            infoCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        sectionTitle("Choose your room service")
                        Spacer()
                        Text("\(filteredRestaurants.count)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color(hex: "2E2739"))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.8))
                            .clipShape(Capsule())
                    }

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filteredRestaurants) { item in
                            Button {
                                selectedRestaurant = item
                            } label: {
                                remoteRestaurantTile(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func remoteRestaurantTile(_ item: MiniRestaurant) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topLeading) {
                restaurantImage(urlString: item.imageURL, accent: item.accent)
                    .frame(height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                Text(item.badge)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color(hex: "2E2739"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color(hex: "E8D8C7"))
                    .clipShape(Capsule())
                    .padding(10)
            }

            Text(item.name)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color(hex: "2E2739"))
                .lineLimit(1)

            Text(item.subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.black.opacity(0.58))
                .lineLimit(1)

            HStack(spacing: 6) {
                metaChip(item.eta, icon: "clock")
                metaChip(item.rating, icon: "star.fill")
            }

            Text("Room service \(item.fee)")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color(hex: "2E2739"))

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 220, alignment: .topLeading)
        .background(Color.white.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func restaurantImage(urlString: String, accent: String) -> some View {
        AsyncImage(url: URL(string: urlString)) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFill()

            case .failure(_):
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: accent), Color(hex: "F1E7DB")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "fork.knife.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Color(hex: "2E2739"))
                }

            case .empty:
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: accent), Color(hex: "F3EAE0")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    ProgressView()
                        .tint(Color(hex: "2E2739"))
                }

            @unknown default:
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: accent), Color(hex: "F1E7DB")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "fork.knife.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Color(hex: "2E2739"))
                }
            }
        }
    }

    private var basketBar: some View {
        Button {} label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.14))
                        .frame(width: 34, height: 34)
                    Text("\(basketCount)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("View room service")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                    Text("Delivered to room 508")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                }

                Spacer()

                Text(String(format: "£%.2f", basketTotal))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)
            .background(Color(hex: "2E2739"))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private func restaurantSheet(_ restaurant: MiniRestaurant) -> some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    restaurantImage(urlString: restaurant.imageURL, accent: restaurant.accent)
                        .frame(height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .padding(.horizontal, 20)
                        .padding(.top, 14)

                    VStack(alignment: .leading, spacing: 14) {
                        Text(restaurant.name)
                            .font(.system(size: 30, weight: .bold, design: .serif))
                            .foregroundStyle(Color(hex: "2E2739"))

                        Text(restaurant.subtitle)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.black.opacity(0.58))

                        HStack(spacing: 10) {
                            metaChip(restaurant.eta, icon: "clock")
                            metaChip(restaurant.rating, icon: "star.fill")
                            metaChip("Room service", icon: "bed.double.fill")
                        }

                        VStack(spacing: 12) {
                            dishRow(name: "Chef’s favourite", subtitle: "Most ordered tonight", price: "£18")
                            dishRow(name: "Something to share", subtitle: "Ideal for two guests", price: "£24")
                            dishRow(name: "Late-night comfort", subtitle: "Warm, quick and satisfying", price: "£16")
                        }

                        Button {} label: {
                            HStack {
                                Image(systemName: "fork.knife")
                                Text("Open room service menu")
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 15)
                            .frame(maxWidth: .infinity)
                            .background(Color(hex: "2E2739"))
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
                }
            }
            .background(Color(hex: "F7F2EC").ignoresSafeArea())
        }
        .presentationDetents([.large])
    }

    private func dishRow(name: String, subtitle: String, price: String) -> some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 18)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "D1B79C"), Color(hex: "F3EAE0")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 78, height: 78)
                .overlay {
                    Image(systemName: "fork.knife.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(Color(hex: "2E2739"))
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color(hex: "2E2739"))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.black.opacity(0.58))
                Text(price)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(hex: "2E2739"))
            }

            Spacer()

            Button {} label: {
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

    private func heroPill(_ text: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(text)
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(.white.opacity(0.92))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.12))
        .clipShape(Capsule())
    }

    private func metaChip(_ text: String, icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
            Text(text)
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(.black.opacity(0.58))
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.78))
        .clipShape(Capsule())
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
}

struct MiniRestaurant: Identifiable {
    let id = UUID()
    let name: String
    let subtitle: String
    let cuisine: String
    let eta: String
    let fee: String
    let rating: String
    let badge: String
    let imageURL: String
    let accent: String
}

