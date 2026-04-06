import SwiftUI
import Charts

struct RevenueData: Identifiable {
    let id = UUID()
    let month: String
    let amount: Double
}

struct AnalyticsView: View {
    let revenueData = [
        RevenueData(month: "February", amount: 20372),
        RevenueData(month: "March", amount: 24463),
        RevenueData(month: "April", amount: 17932)
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {

                // Bar Chart with values above each bar
                Chart(revenueData) { item in
                    BarMark(
                        x: .value("Month", item.month),
                        y: .value("Revenue", item.amount)
                    )
                    .foregroundStyle(Color.green)
                    .annotation(position: .top) {
                        Text("£\(Int(item.amount))")
                            .font(.caption)
                            .foregroundColor(.green)
                            .fontWeight(.bold)
                    }
                }
                .frame(height: 200)
                .padding()
                .background(Color(hex: "#222222"))
                .cornerRadius(15)

                // Card 1: Revenue
                VStack(alignment: .leading, spacing: 12) {
                    Text("Revenue")
                        .font(.title3)
                        .foregroundColor(.white)

                    Divider()
                        .background(Color.white.opacity(0.3))

                    Text("Your revenue content goes here...")
                        .foregroundColor(.white)
                }
                .padding()
                .background(Color(hex: "#161618"))
                .cornerRadius(15)

                // Card 2: Performances
                VStack(alignment: .leading, spacing: 12) {
                    Text("Performances")
                        .font(.title3)
                        .foregroundColor(.white)

                    Divider()
                        .background(Color.white.opacity(0.3))

                    Text("Your performance stats / charts here...")
                        .foregroundColor(.white)
                }
                .padding()
                .background(Color(hex: "#161618"))
                .cornerRadius(15)

                // Card 3: Profit
                VStack(alignment: .leading, spacing: 12) {
                    Text("Profit")
                        .font(.title3)
                        .foregroundColor(.white)

                    Divider()
                        .background(Color.white.opacity(0.3))

                    Text("Your profit or margin details go here...")
                        .foregroundColor(.white)
                }
                .padding()
                .background(Color(hex: "#161618"))
                .cornerRadius(15)

            }
            .padding(.horizontal)
            .padding(.top, 16)
            .padding(.bottom, 40)
        }
        .navigationTitle("Analytics")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(.black, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .background(Color.black.ignoresSafeArea())
    }
}

