import Foundation
import SwiftUI
import Combine

// MARK: - Small shared models used by Analytics view

struct ShopOption: Identifiable, Equatable {
    let id: Int
    let name: String
}

struct SalesLine: Identifiable, Codable, Equatable {
    var id: String { name }
    let name: String
    let amount: Double
    let qty: Int
}

enum MiniTint {
    static let accent = Color(red: 0.50, green: 0.93, blue: 1.00)

    static func delta(_ text: String) -> Color {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("-") { return Color(red: 1.00, green: 0.40, blue: 0.40) }
        if t.hasPrefix("+") { return Color(red: 0.45, green: 0.95, blue: 0.72) }
        return .white
    }
}

// MARK: - Today dashboard polling (optional, kept minimal)
struct ChannelBreakdown: Codable {
    let cashpoint: Int?
    let selfService: Int?
    let miniApp: Int?
    let app: Int?
}

struct TodayDashboardDTO: Decodable {
    let ok: Bool
    let miniAppId: Int
    let turnover: Double
    let orders: Int
    let aov: Double
    let channels: TodayDashboardChannels?
    let selfOrderingPct: Double?
}

struct TodayDashboardChannels: Decodable {
    let cashpoint: Int
    let selfOrders: Int
}

@MainActor
final class DashboardVM: ObservableObject {
    @Published var turnover: Int = 0
    @Published var orders: Int = 0
    @Published var aov: Double = 0

    @Published var lastUpdatedAt: Date? = nil
    @Published var isLoading: Bool = false
    @Published var lastError: String? = nil
    @Published var previousTurnover: Int = 0
    @Published var selfOrderingPctOfOrders: Double = 0
    @Published var selfOrderingHeroSubtitle: String = "0 self orders out of 0"

    @Published var store: DashboardStore

    private var pollTask: Task<Void, Never>?

    @MainActor
    init(store: DashboardStore) {
        self.store = store
    }

    @MainActor
    convenience init() {
        self.init(store: DashboardStore())
    }
    var selfOrderingOrders: Int {
        channelsSnapshot.selfOrders
    }

  
    var channelsSnapshot: (selfPct: Double, selfOrders: Int, totalOrders: Int) {
        var cashpoint = 0
        var selfService = 0
        var miniApp = 0
        var app = 0

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL

        let interval = todayInterval(cal: cal)

        for r in store.reports {
            let date =
                AnalyticsDate.parseDayIL(r.businessDay) ??
                AnalyticsDate.parseISODate(r.rangeFrom) ??
                AnalyticsDate.parseISODate(r.createdAt)

            guard let d = date else { continue }

            let day = cal.startOfDay(for: d)
            guard day >= interval.start, day < interval.end else { continue }

            guard let ch = r.parsedChannels() else { continue }

            cashpoint += ch.cashpoint
            selfService += ch.selfService
            miniApp += ch.miniApp
            app += ch.app
        }

        let selfOrders = selfService + miniApp + app
        let totalOrders = cashpoint + selfService + miniApp + app
        let selfPct = totalOrders > 0 ? (Double(selfOrders) / Double(totalOrders)) * 100.0 : 0

        return (selfPct, selfOrders, totalOrders)
    }

    private func todayInterval(cal: Calendar) -> DateInterval {
        let dayStart = latestClosedBusinessDayStartIL(cal: cal) ?? cal.startOfDay(for: Date())
        let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart)!
        return DateInterval(start: dayStart, end: dayEnd)
    }

    private func latestClosedBusinessDayStartIL(cal: Calendar) -> Date? {
        var best: Date? = nil

        for r in store.reports {
            let d =
                AnalyticsDate.parseDayIL(r.businessDay) ??
                AnalyticsDate.parseISODate(r.rangeFrom) ??
                AnalyticsDate.parseISODate(r.createdAt)

            guard let dd = d else { continue }
            let start = cal.startOfDay(for: dd)

            if best == nil || start > best! {
                best = start
            }
        }

        return best
    }
    func startPolling(miniAppId: Int) {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            guard let self else { return }

            store.loadCached()
            await store.syncSince(miniAppId: miniAppId)
            await fetch(miniAppId: miniAppId)

            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30 * 1_000_000_000)
                if Task.isCancelled { break }

                await store.syncSince(miniAppId: miniAppId)
                await fetch(miniAppId: miniAppId)
            }
        }
    }
    var turnoverDeltaPct: Double {
        guard previousTurnover > 0 else { return 0 }
        return ((Double(turnover) - Double(previousTurnover)) / Double(previousTurnover)) * 100
    }

    var turnoverDeltaText: String {
        let current = lastCompletedWeekTurnover
        let previous = previousCompletedWeekTurnover

      
        guard previous > 0 else { return "0%" }

        let pct = ((Double(current - previous) / Double(previous)) * 100.0)
        let rounded = Int(pct.rounded())

        return rounded >= 0 ? "+\(rounded)%" : "\(rounded)%"
    }
    private var lastCompletedWeekTurnover: Int {
        turnoverForWeek(offsetFromCurrentWeek: -1)
    }

    private var previousCompletedWeekTurnover: Int {
        turnoverForWeek(offsetFromCurrentWeek: -2)
    }
    
    private func turnoverForWeek(offsetFromCurrentWeek: Int) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let now = Date()

        guard
            let weekInterval = cal.dateInterval(of: .weekOfYear, for: now),
            let targetStart = cal.date(byAdding: .weekOfYear, value: offsetFromCurrentWeek, to: weekInterval.start),
            let targetInterval = cal.dateInterval(of: .weekOfYear, for: targetStart)
        else {
            return 0
        }

        let total = store.reports
            .filter { report in
                guard let date = reportDate(report) else { return false }
                return date >= targetInterval.start && date < targetInterval.end
            }
            .reduce(0.0) { partial, report in
                partial + report.grossTotal + report.tipsTotal
            }
           

        return Int(total.rounded())
    }
    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }
    private func reportDate(_ report: ZReportDashboard) -> Date? {
        AnalyticsDate.parseDayIL(report.businessDay)
        ?? AnalyticsDate.parseISODate(report.rangeFrom)
        ?? AnalyticsDate.parseISODate(report.createdAt)
    }
    func fetch(miniAppId: Int) async {
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        do {
            var comps = URLComponents(string: "https://minis.studio/api/dashboard/today")!
            comps.queryItems = [.init(name: "miniAppId", value: String(miniAppId))]
            let url = comps.url!

            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.timeoutInterval = 12
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.setValue("application/json", forHTTPHeaderField: "Accept")

            let (data, resp) = try await URLSession.shared.data(for: req)

            guard let http = resp as? HTTPURLResponse else {
                throw NSError(
                    domain: "DashboardVM",
                    code: -1,
                    userInfo: [NSLocalizedDescriptionKey: "No HTTP response"]
                )
            }

            guard (200...299).contains(http.statusCode) else {
                let body = String(data: data, encoding: .utf8) ?? ""
                throw NSError(
                    domain: "DashboardVM",
                    code: http.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode) \(body)"]
                )
            }

            let decoded = try JSONDecoder().decode(TodayDashboardDTO.self, from: data)
            guard decoded.ok else {
                throw NSError(
                    domain: "DashboardVM",
                    code: -2,
                    userInfo: [NSLocalizedDescriptionKey: "API ok=false"]
                )
            }

            let selfOrders = decoded.channels?.selfOrders ?? 0
            let totalOrders = decoded.orders

            let pct: Double
            if let serverPct = decoded.selfOrderingPct {
                pct = serverPct
            } else if totalOrders > 0 {
                pct = (Double(selfOrders) / Double(totalOrders)) * 100.0
            } else {
                pct = 0
            }

            withAnimation(.easeInOut(duration: 0.35)) {
                turnover = Int(decoded.turnover.rounded(.toNearestOrAwayFromZero))
                orders = decoded.orders
                aov = decoded.aov
                selfOrderingPctOfOrders = pct
                selfOrderingHeroSubtitle = "\(selfOrders) self orders out of \(totalOrders)"
            }

            lastUpdatedAt = Date()
        } catch {
            lastError = (error as NSError).localizedDescription
        }
    }
}

// MARK: - Shared helper

func ordersPerHourSince8amIsrael(orders: Int, now: Date = Date()) -> Double {
    let tz = TimeZone(identifier: "Asia/Jerusalem") ?? .current
    let cal = Calendar(identifier: .gregorian)

    let comps = cal.dateComponents(in: tz, from: now)

    var openComps = DateComponents()
    openComps.year = comps.year
    openComps.month = comps.month
    openComps.day = comps.day
    openComps.hour = 8
    openComps.minute = 0
    openComps.second = 0
    openComps.timeZone = tz

    let openDate = cal.date(from: openComps) ?? now
    let elapsed = now.timeIntervalSince(openDate)
    let hours = max(0.0, elapsed / 3600.0)
    let safeHours = max(0.5, hours)
    return Double(orders) / safeHours
}

// MARK: - Analytics shared models

enum AnalyticsRange: String, CaseIterable, Identifiable {
    case d = "D", w = "W", m = "M", y = "Y"
    var id: String { rawValue }
}

enum AnalyticsChannel: String, CaseIterable, Identifiable {
    case cashpoint = "Cashpoint"
    case selfService = "Self Service"
    case miniApp = "MiniApp"
    case app = "App"

    var id: String { rawValue }

    var short: String {
        switch self {
        case .cashpoint: return "COUNTER"
        case .selfService: return "KIOSK"
        case .miniApp: return "MINIAPP"
        case .app: return "APP"
        }
    }
}

struct ChannelMetric: Identifiable {
    var id: String { channel.rawValue }
    let channel: AnalyticsChannel
    let orders: Int
}

struct ChannelMetricPct: Identifiable {
    var id: String { channel.rawValue }
    let channel: AnalyticsChannel
    let orders: Int
    let pct: Double
}

struct HourPoint: Identifiable {
    let id = UUID()
    let h: Int
    let v: Double
}

enum AnalyticsFormat {
    static func int(_ v: Double) -> String {
        let i = Int(v.rounded(.toNearestOrAwayFromZero))
        return NumberFormatter.localizedString(from: NSNumber(value: i), number: .decimal)
    }

    static func delta(_ pct: Double) -> String {
        let s = String(format: "%.0f", abs(pct))
        return (pct >= 0 ? "+" : "-") + s + "%"
    }
}

enum AnalyticsDate {
    static let tzIL = TimeZone(identifier: "Asia/Jerusalem") ?? .current

    static func dayKeyIL(_ date: Date) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tzIL

        let d = cal.startOfDay(for: date)

        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = tzIL
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    static func parseDayIL(_ s: String?) -> Date? {
        let raw = (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }

        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = tzIL
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: String(raw.prefix(10)))
    }

    static func parseISODate(_ s: String?) -> Date? {
        let raw = (s ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }

        let iso = ISO8601DateFormatter()
        if let d = iso.date(from: raw) { return d }
        return parseDayIL(String(raw.prefix(10)))
    }
}

// MARK: - Dashboard Store

@MainActor
final class DashboardStore: ObservableObject {
    @Published var reports: [ZReportDashboard] = []
    @Published var isLoading = false
    @Published var error: String?
    @Published var liveToday: ZReportsSinceResponseDashboard.TodayLive?
    @Published var refreshStamp = UUID()
    @Published private(set) var parsedAggByDay: [String: ParsedAggDay] = [:]

    private let baseURL = "https://minis.studio"
    private let cacheKeyReports = "zreports_cache_v3"
    private let cacheKeyAgg = "zreports_agg_cache_v1"

    func loadCached() {
        if let data = UserDefaults.standard.data(forKey: cacheKeyReports),
           let decoded = try? JSONDecoder().decode([ZReportDashboard].self, from: data) {
            self.reports = decoded
        }

        if let data = UserDefaults.standard.data(forKey: cacheKeyAgg),
           let decoded = try? JSONDecoder().decode([String: ParsedAggDay].self, from: data) {
            self.parsedAggByDay = decoded
        } else {
            rebuildParsedAggCache()
        }

        self.refreshStamp = UUID()
    }

    private func saveCachedReports() {
        guard let data = try? JSONEncoder().encode(reports) else { return }
        UserDefaults.standard.set(data, forKey: cacheKeyReports)
    }

    private func saveCachedAgg() {
        guard let data = try? JSONEncoder().encode(parsedAggByDay) else { return }
        UserDefaults.standard.set(data, forKey: cacheKeyAgg)
    }

    func topForDay(_ dayKey: String) -> (categories: [SalesLine], items: [SalesLine]) {
        let k = normalizeDayKey(dayKey)
        guard let agg = parsedAggByDay[k] else { return ([], []) }
        return (agg.categories.map { $0.toSalesLine() }, agg.items.map { $0.toSalesLine() })
    }

    func availableBusinessDays() -> [String] {
        parsedAggByDay.keys.sorted()
    }

    private func newestBusinessDayKey(cal: Calendar) -> String? {
        reports
            .compactMap { $0.businessDayDate }
            .map { ZDateUtil.dayKey($0, cal: cal) }
            .max()
    }

    func fromDateStringForSync(minDays: Int = 120) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Jerusalem") ?? .current

        if reports.count < minDays {
            let d = cal.date(byAdding: .day, value: -365, to: Date())!
            return ZDateUtil.dayKey(d, cal: cal)
        }

        if let lastKey = newestBusinessDayKey(cal: cal) {
            return lastKey
        } else {
            let d = cal.date(byAdding: .day, value: -365, to: Date())!
            return ZDateUtil.dayKey(d, cal: cal)
        }
    }

    func syncSince(miniAppId: Int) async {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            let from = fromDateStringForSync(minDays: 120)

            var comps = URLComponents(string: baseURL + "/api/zreports/since")!
            comps.queryItems = [
                .init(name: "miniAppId", value: String(miniAppId)),
                .init(name: "from", value: from),
                .init(name: "includeHeavy", value: "false")
            ]

            guard let url = comps.url else {
                throw NSError(domain: "url", code: -1, userInfo: ["body": "Failed to build URL"])
            }

            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.setValue("application/json", forHTTPHeaderField: "Accept")

            let (data, resp) = try await URLSession.shared.data(for: req)

            guard let http = resp as? HTTPURLResponse else {
                throw NSError(domain: "http", code: -1, userInfo: ["body": "No HTTPURLResponse"])
            }

            if !(200..<300).contains(http.statusCode) {
                let body = String(data: data, encoding: .utf8) ?? "<no body>"
                throw NSError(domain: "http", code: http.statusCode, userInfo: ["body": body])
            }

            let decoded = try JSONDecoder().decode(ZReportsSinceResponseDashboard.self, from: data)
            guard decoded.ok else {
                throw NSError(domain: "api", code: -2, userInfo: ["body": "ok=false"])
            }

            self.reports = decoded.reports
            self.liveToday = decoded.today

            rebuildParsedAggCache()

            self.refreshStamp = UUID()
            saveCachedReports()
            saveCachedAgg()
        } catch {
            if let ns = error as NSError?,
               let body = ns.userInfo["body"] as? String {
                self.error = "HTTP \(ns.code)\n\(body)"
            } else {
                self.error = "\(error)"
            }
        }
    }

    private func normalizeDayKey(_ s: String) -> String {
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(trimmed.prefix(10))
    }

    private func rebuildParsedAggCache() {
        var dayToCatMap: [String: [String: (amount: Double, qty: Int)]] = [:]
        var dayToItemMap: [String: [String: (amount: Double, qty: Int)]] = [:]

        for r in reports {
            let dayKey = normalizeDayKey(r.businessDay ?? String(r.rangeFrom.prefix(10)))
            let top = r.parsedTop()

            var cm = dayToCatMap[dayKey] ?? [:]
            for c in top.categories {
                let cur = cm[c.name] ?? (0, 0)
                cm[c.name] = (cur.amount + c.amount, cur.qty + c.qty)
            }
            dayToCatMap[dayKey] = cm

            var im = dayToItemMap[dayKey] ?? [:]
            for it in top.items {
                let cur = im[it.name] ?? (0, 0)
                im[it.name] = (cur.amount + it.amount, cur.qty + it.qty)
            }
            dayToItemMap[dayKey] = im
        }

        var out: [String: ParsedAggDay] = [:]

        for dayKey in Set(dayToCatMap.keys).union(dayToItemMap.keys) {
            let catsMap = dayToCatMap[dayKey] ?? [:]
            let itemsMap = dayToItemMap[dayKey] ?? [:]

            let cats = catsMap
                .map { ParsedLine(name: $0.key, amount: $0.value.amount, qty: $0.value.qty) }
                .sorted { $0.amount > $1.amount }

            let items = itemsMap
                .map { ParsedLine(name: $0.key, amount: $0.value.amount, qty: $0.value.qty) }
                .sorted { $0.amount > $1.amount }

            out[dayKey] = ParsedAggDay(categories: cats, items: items)
        }

        self.parsedAggByDay = out
    }

    func aggregatedTop(from subset: [ZReportDashboard]) -> (categories: [SalesLine], items: [SalesLine]) {
        var catMap: [String: (amount: Double, qty: Int)] = [:]
        var itemMap: [String: (amount: Double, qty: Int)] = [:]

        for r in subset {
            let top = r.parsedTop()

            for c in top.categories {
                let cur = catMap[c.name] ?? (0, 0)
                catMap[c.name] = (cur.amount + c.amount, cur.qty + c.qty)
            }

            for it in top.items {
                let cur = itemMap[it.name] ?? (0, 0)
                itemMap[it.name] = (cur.amount + it.amount, cur.qty + it.qty)
            }
        }

        let cats = catMap
            .map { SalesLine(name: $0.key, amount: $0.value.amount, qty: $0.value.qty) }
            .sorted { $0.amount > $1.amount }

        let items = itemMap
            .map { SalesLine(name: $0.key, amount: $0.value.amount, qty: $0.value.qty) }
            .sorted { $0.amount > $1.amount }

        return (cats, items)
    }
}

// MARK: - Parsed cache structures

struct ParsedAggDay: Codable {
    let categories: [ParsedLine]
    let items: [ParsedLine]
}

struct ParsedLine: Codable {
    let name: String
    let amount: Double
    let qty: Int

    func toSalesLine() -> SalesLine {
        SalesLine(name: name, amount: amount, qty: qty)
    }
}

// MARK: - DTOs

struct ZReportsSinceResponseDashboard: Decodable {
    let ok: Bool
    let count: Int
    let reports: [ZReportDashboard]
    let today: TodayLive?

    struct TodayLive: Decodable {
        let date: String
        let gross: Double
        let net: Double
        let vat: Double
        let tips: Double
        let cash: Double
        let card: Double
        let orders: Int
        let openOrders: Int?
        let missingPaymentCount: Int
        let discounts: Double?
        let cancellations: Double?
        let other: Double?
        let hourly: Hourly?
        let team: Team?
        let top: Top?

        struct Team: Decodable {
            let managers: Double?
            let kitchen: Double?
            let patisserie: Double?
            let floor: Double?
        }

        struct Top: Decodable {
            let items: [TopLine]?
            let categories: [TopLine]?

            struct TopLine: Decodable, Identifiable {
                var id: String { name }
                let name: String
                let amount: Double
                let qty: Int
            }
        }
    }
}

struct ZReportDashboard: Codable, Identifiable {
    let id: Int
    let miniAppId: Int
    let businessDay: String?
    let rangeFrom: String
    let rangeTo: String
    let grossTotal: Double
    let netTotal: Double
    let vatTotal: Double
    let vatRate: Double
    let cashCount: Int
    let cashTotal: Double
    let cardCount: Int
    let cardTotal: Double
    let paymentsTotal: Double
    let tipsTotal: Double
    let cashTipsTotal: Double
    let cardTipsTotal: Double
    let ordersCount: Int
    let missingPaymentCount: Int
    let channels: ChannelBreakdown?
    let jsonData: String?
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case miniAppId = "MiniAppId"
        case businessDay = "BusinessDay"
        case businessDate = "BusinessDate"
        case rangeFrom = "RangeFrom"
        case rangeTo = "RangeTo"
        case grossTotal = "GrossTotal"
        case netTotal = "NetTotal"
        case vatTotal = "VatTotal"
        case vatRate = "VatRate"
        case cashCount = "CashCount"
        case cashTotal = "CashTotal"
        case cardCount = "CardCount"
        case cardTotal = "CardTotal"
        case paymentsTotal = "PaymentsTotal"
        case tipsTotal = "TipsTotal"
        case cashTipsTotal = "CashTipsTotal"
        case cardTipsTotal = "CardTipsTotal"
        case ordersCount = "OrdersCount"
        case missingPaymentCount = "MissingPaymentCount"
        case channels = "Channels"
        case jsonData = "JsonData"
        case createdAt = "CreatedAt"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)

        id = try c.decode(Int.self, forKey: .id)
        miniAppId = try c.decode(Int.self, forKey: .miniAppId)
        businessDay =
            try c.decodeIfPresent(String.self, forKey: .businessDate) ??
            c.decodeIfPresent(String.self, forKey: .businessDay)

        rangeFrom = try c.decode(String.self, forKey: .rangeFrom)
        rangeTo = try c.decode(String.self, forKey: .rangeTo)
        grossTotal = try c.decode(Double.self, forKey: .grossTotal)
        netTotal = try c.decode(Double.self, forKey: .netTotal)
        vatTotal = try c.decode(Double.self, forKey: .vatTotal)
        vatRate = try c.decode(Double.self, forKey: .vatRate)
        cashCount = try c.decode(Int.self, forKey: .cashCount)
        cashTotal = try c.decode(Double.self, forKey: .cashTotal)
        cardCount = try c.decode(Int.self, forKey: .cardCount)
        cardTotal = try c.decode(Double.self, forKey: .cardTotal)
        paymentsTotal = try c.decode(Double.self, forKey: .paymentsTotal)
        tipsTotal = try c.decode(Double.self, forKey: .tipsTotal)
        cashTipsTotal = try c.decode(Double.self, forKey: .cashTipsTotal)
        cardTipsTotal = try c.decode(Double.self, forKey: .cardTipsTotal)
        ordersCount = try c.decode(Int.self, forKey: .ordersCount)
        missingPaymentCount = try c.decode(Int.self, forKey: .missingPaymentCount)
        channels = try c.decodeIfPresent(ChannelBreakdown.self, forKey: .channels)
        jsonData = try c.decodeIfPresent(String.self, forKey: .jsonData)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)

        try c.encode(id, forKey: .id)
        try c.encode(miniAppId, forKey: .miniAppId)
        try c.encodeIfPresent(businessDay, forKey: .businessDay)
        try c.encodeIfPresent(businessDay, forKey: .businessDate)
        try c.encode(rangeFrom, forKey: .rangeFrom)
        try c.encode(rangeTo, forKey: .rangeTo)
        try c.encode(grossTotal, forKey: .grossTotal)
        try c.encode(netTotal, forKey: .netTotal)
        try c.encode(vatTotal, forKey: .vatTotal)
        try c.encode(vatRate, forKey: .vatRate)
        try c.encode(cashCount, forKey: .cashCount)
        try c.encode(cashTotal, forKey: .cashTotal)
        try c.encode(cardCount, forKey: .cardCount)
        try c.encode(cardTotal, forKey: .cardTotal)
        try c.encode(paymentsTotal, forKey: .paymentsTotal)
        try c.encode(tipsTotal, forKey: .tipsTotal)
        try c.encode(cashTipsTotal, forKey: .cashTipsTotal)
        try c.encode(cardTipsTotal, forKey: .cardTipsTotal)
        try c.encode(ordersCount, forKey: .ordersCount)
        try c.encode(missingPaymentCount, forKey: .missingPaymentCount)
        try c.encodeIfPresent(channels, forKey: .channels)
        try c.encodeIfPresent(jsonData, forKey: .jsonData)
        try c.encodeIfPresent(createdAt, forKey: .createdAt)
    }
}

// MARK: - report.jsonData parsing
struct ZReportChannels: Decodable {
    let cashpoint: Int
    let selfService: Int
    let miniApp: Int
    let app: Int
}

private struct ZReportDashboardJson: Decodable {
    let top: Block?
    let all: Block?
    let channels: String?

    struct Block: Decodable {
        let categories: [Line]?
        let items: [Line]?
    }

    struct Line: Decodable {
        let productId: Int?
        let name: String?
        let amount: Double?
        let qty: Int?
    }
}

extension ZReportDashboard {
    func parsedBlock(useAll: Bool) -> (categories: [SalesLine], items: [SalesLine]) {
        guard let s = jsonData, !s.isEmpty, let data = s.data(using: .utf8) else {
            return ([], [])
        }

        do {
            let payload = try JSONDecoder().decode(ZReportDashboardJson.self, from: data)
            let block = useAll ? payload.all : payload.top

            let cats: [SalesLine] = (block?.categories ?? []).compactMap { t in
                let name = (t.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return nil }
                return SalesLine(name: name, amount: t.amount ?? 0, qty: t.qty ?? 0)
            }

            let items: [SalesLine] = (block?.items ?? []).compactMap { t in
                let name = (t.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return nil }
                return SalesLine(name: name, amount: t.amount ?? 0, qty: t.qty ?? 0)
            }

            return (cats, items)
        } catch {
            return ([], [])
        }
    }

    func parsedTop() -> (categories: [SalesLine], items: [SalesLine]) {
        let top = parsedBlock(useAll: false)
        if !top.categories.isEmpty || !top.items.isEmpty {
            return top
        }
        return parsedBlock(useAll: true)
    }

    func parsedAll() -> (categories: [SalesLine], items: [SalesLine]) {
        parsedBlock(useAll: true)
    }
}

// MARK: - Hourly models

struct Hourly: Decodable {
    let tz: String
    let buckets: [HourBucket]
}

struct HourBucket: Decodable, Identifiable {
    var id: Int { h }

    let h: Int
    let gross: Double
    let orders: Int
    let cash: Double
    let card: Double
    let tips: Double
    let discounts: Double
    let cancellations: Double
    let other: Double
    let topItems: [TopItem]

    enum CodingKeys: String, CodingKey {
        case h, gross, orders, cash, card, tips
        case discounts, cancellations, other
        case topItems
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)

        h = try c.decode(Int.self, forKey: .h)
        gross = try c.decodeIfPresent(Double.self, forKey: .gross) ?? 0
        orders = try c.decodeIfPresent(Int.self, forKey: .orders) ?? 0
        cash = try c.decodeIfPresent(Double.self, forKey: .cash) ?? 0
        card = try c.decodeIfPresent(Double.self, forKey: .card) ?? 0
        tips = try c.decodeIfPresent(Double.self, forKey: .tips) ?? 0
        discounts = try c.decodeIfPresent(Double.self, forKey: .discounts) ?? 0
        cancellations = try c.decodeIfPresent(Double.self, forKey: .cancellations) ?? 0
        other = try c.decodeIfPresent(Double.self, forKey: .other) ?? 0
        topItems = try c.decodeIfPresent([TopItem].self, forKey: .topItems) ?? []
    }
}

struct TopItem: Decodable, Identifiable {
    var id: String { "\(name)|\(category)" }
    let name: String
    let category: String
    let amount: Double
    let qty: Int
}

// MARK: - Date helpers

private enum ZDateUtil {
    static func parseDayKey(_ s: String, tz: TimeZone) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = tz
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: String(s.prefix(10)))
    }

    static func dayKey(_ d: Date, cal: Calendar) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = cal.timeZone
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: cal.startOfDay(for: d))
    }
}

private extension ZReportDashboard {
    var businessDayDate: Date? {
        guard let bd = businessDay, !bd.isEmpty else { return nil }
        return ZDateUtil.parseDayKey(bd, tz: TimeZone(identifier: "Asia/Jerusalem") ?? .current)
    }
}

extension Array where Element == ZReportDashboard {
    func sortedByBusinessDateDescIL() -> [ZReportDashboard] {
        self.sorted { a, b in
            let da = AnalyticsDate.parseDayIL(a.businessDay) ?? AnalyticsDate.parseISODate(a.rangeFrom) ?? Date.distantPast
            let db = AnalyticsDate.parseDayIL(b.businessDay) ?? AnalyticsDate.parseISODate(b.rangeFrom) ?? Date.distantPast
            return da > db
        }
    }

    func sumMapDailyGrossIL() -> [String: Double] {
        var out: [String: Double] = [:]
        for r in self {
            let date =
                AnalyticsDate.parseDayIL(r.businessDay) ??
                AnalyticsDate.parseISODate(r.rangeFrom) ??
                AnalyticsDate.parseISODate(r.createdAt)

            guard let d = date else { continue }
            out[AnalyticsDate.dayKeyIL(d), default: 0] += r.grossTotal
        }
        return out
    }

    func sumGrossIL(in interval: DateInterval) -> Double {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL

        let s = cal.startOfDay(for: interval.start)
        let e = cal.startOfDay(for: interval.end)

        var total: Double = 0
        for r in self {
            let date =
                AnalyticsDate.parseDayIL(r.businessDay) ??
                AnalyticsDate.parseISODate(r.rangeFrom) ??
                AnalyticsDate.parseISODate(r.createdAt)

            guard let d = date else { continue }
            let day = cal.startOfDay(for: d)
            if day >= s && day < e { total += r.grossTotal }
        }
        return total
    }

    func sumOrdersIL(in interval: DateInterval) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL

        let s = cal.startOfDay(for: interval.start)
        let e = cal.startOfDay(for: interval.end)

        var total = 0
        for r in self {
            let date =
                AnalyticsDate.parseDayIL(r.businessDay) ??
                AnalyticsDate.parseISODate(r.rangeFrom) ??
                AnalyticsDate.parseISODate(r.createdAt)

            guard let d = date else { continue }
            let day = cal.startOfDay(for: d)
            if day >= s && day < e { total += r.ordersCount }
        }
        return total
    }
}

// MARK: - Analytics VM

@MainActor
final class AnalyticsV1VM: ObservableObject {
    @Published var range: AnalyticsRange = .d
    @Published var useCustomRange: Bool = false
    @Published var customStart: Date? = nil
    @Published var customEnd: Date? = nil
    @Published var store: DashboardStore

    @MainActor
    init(store: DashboardStore) {
        self.store = store
    }

    @MainActor
    convenience init() {
        self.init(store: DashboardStore())
    }

    struct TopProduct: Identifiable {
        let id = UUID()
        let name: String
        let qty: Int
        let revenue: Double
    }

    func loadCached() {
        store.loadCached()
    }

    func sync(miniAppId: Int) async {
        await store.syncSince(miniAppId: miniAppId)
    }

    func clearCustom() {
        useCustomRange = false
        customStart = nil
        customEnd = nil
    }

    func applyCustom(start: Date, end: Date) {
        customStart = start
        customEnd = end
        useCustomRange = true
    }

    var errorText: String? {
        let e = store.error ?? ""
        return e.isEmpty ? nil : e
    }

    func latestClosedReport() -> ZReportDashboard? {
        store.reports.sortedByBusinessDateDescIL().first
    }

    func latestClosedDayKeyIL() -> String {
        guard let d = latestClosedDayStartIL() else { return "—" }
        return AnalyticsDate.dayKeyIL(d)
    }

    func headerSubtitle() -> String {
        if useCustomRange { return "Custom" }
        if range == .d { return "\(latestClosedDayKeyIL()) • Hours" }
        return "Scoreboard • \(range.rawValue)"
    }

    func total(miniAppId: Int) -> Double {
        let fallback = latestClosedReport()?.grossTotal ?? 0
        guard !store.reports.isEmpty else { return fallback }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL
        return store.reports.sumGrossIL(in: selectedInterval(cal: cal))
    }

    func orders(miniAppId: Int) -> Int {
        let fallback = latestClosedReport()?.ordersCount ?? 0
        guard !store.reports.isEmpty else { return fallback }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL
        return store.reports.sumOrdersIL(in: selectedInterval(cal: cal))
    }

    func aov(total: Double, orders: Int) -> Double {
        orders > 0 ? (total / Double(orders)) : 0
    }

    func deltaPct() -> Double {
        guard !store.reports.isEmpty else { return 0 }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL

        let cur = selectedInterval(cal: cal)
        let prev = DateInterval(start: cur.start.addingTimeInterval(-cur.duration), end: cur.start)

        let curSum = store.reports.sumGrossIL(in: cur)
        let prevSum = store.reports.sumGrossIL(in: prev)

        guard prevSum > 0 else { return 0 }
        return ((curSum - prevSum) / prevSum) * 100.0
    }

    func ordersPerHour(orders: Int) -> Double {
        guard orders > 0 else { return 0 }

        if range == .d, let latest = latestClosedReport() {
            let day =
                AnalyticsDate.parseDayIL(latest.businessDay) ??
                AnalyticsDate.parseISODate(latest.rangeFrom) ??
                AnalyticsDate.parseISODate(latest.createdAt)

            if let day {
                let h = openHours(for: day)
                return Double(orders) / max(1.0, h)
            }
        }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL
        let interval = selectedInterval(cal: cal)
        let days = businessDayStartsInInterval(interval: interval, cal: cal)
        let totalOpenHours = days.reduce(0.0) { $0 + openHours(for: $1) }

        return Double(orders) / max(1.0, totalOpenHours)
    }

    func hourlyPointsForDay() -> [HourPoint] {
        let latest = latestClosedReport()
        let hourly = hourlyFromReportJson(latest?.jsonData)

        if let b = hourly?.buckets, !b.isEmpty {
            let sorted = b.sorted { $0.h < $1.h }
            return sorted.map { HourPoint(h: $0.h, v: max(0, $0.gross)) }
        }

        let hours = Array(8...20)
        let vals = pseudoHourShape(count: hours.count)
        return zip(hours, vals).map { HourPoint(h: $0.0, v: $0.1) }
    }

    func sparkValuesForRange() -> [Double] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL

        let interval = selectedInterval(cal: cal)
        let daily = store.reports.sumMapDailyGrossIL()

        var out: [Double] = []
        var d = cal.startOfDay(for: interval.start)
        let end = cal.startOfDay(for: interval.end)

        while d < end {
            out.append(max(0, daily[AnalyticsDate.dayKeyIL(d)] ?? 0))
            d = cal.date(byAdding: .day, value: 1, to: d)!
        }

        return downsample(out, maxPoints: 14)
    }

    func topProducts(limit: Int = 5) -> [TopProduct] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL

        let interval = selectedInterval(cal: cal)
        var merged: [String: (qty: Int, revenue: Double)] = [:]

        for dayKey in store.availableBusinessDays() {
            guard let d = AnalyticsDate.parseDayIL(dayKey) else { continue }
            let dayStart = cal.startOfDay(for: d)

            guard dayStart >= cal.startOfDay(for: interval.start),
                  dayStart < cal.startOfDay(for: interval.end) else { continue }

            let top = store.topForDay(dayKey)
            for item in top.items {
                let old = merged[item.name] ?? (qty: 0, revenue: 0)
                merged[item.name] = (
                    qty: old.qty + item.qty,
                    revenue: old.revenue + item.amount
                )
            }
        }

        return merged
            .map { TopProduct(name: $0.key, qty: $0.value.qty, revenue: $0.value.revenue) }
            .sorted {
                if $0.revenue != $1.revenue { return $0.revenue > $1.revenue }
                return $0.qty > $1.qty
            }
            .prefix(limit)
            .map { $0 }
    }

    func channelsSnapshot() -> (selfPct: Double, totalOrders: Int, metrics: [ChannelMetricPct]) {
        var cashpoint = 0
        var selfService = 0
        var miniApp = 0
        var app = 0

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL
        let interval = selectedInterval(cal: cal)

        for r in store.reports {
            let date =
                AnalyticsDate.parseDayIL(r.businessDay) ??
                AnalyticsDate.parseISODate(r.rangeFrom) ??
                AnalyticsDate.parseISODate(r.createdAt)

            guard let d = date else { continue }

            let day = cal.startOfDay(for: d)
            guard day >= cal.startOfDay(for: interval.start),
                  day < cal.startOfDay(for: interval.end) else { continue }

            guard let ch = r.parsedChannels() else { continue }

            cashpoint += ch.cashpoint
            selfService += ch.selfService
            miniApp += ch.miniApp
            app += ch.app
        }

        let raw: [ChannelMetric] = [
            .init(channel: .cashpoint, orders: cashpoint),
            .init(channel: .selfService, orders: selfService),
            .init(channel: .miniApp, orders: miniApp),
            .init(channel: .app, orders: app)
        ]

        let totalOrders = raw.reduce(0) { $0 + $1.orders }
        let totalD = Double(max(totalOrders, 0))

        let metrics: [ChannelMetricPct] = raw.map { m in
            let pct = totalD > 0 ? (Double(m.orders) / totalD) * 100.0 : 0
            return ChannelMetricPct(channel: m.channel, orders: m.orders, pct: pct)
        }

        let selfOrders = selfService + miniApp + app
        let selfPct = totalD > 0 ? (Double(selfOrders) / totalD) * 100.0 : 0

        return (selfPct, totalOrders, metrics)
    }

    private func latestClosedDayStartIL() -> Date? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL

        var best: Date? = nil
        for r in store.reports {
            let d =
                AnalyticsDate.parseDayIL(r.businessDay) ??
                AnalyticsDate.parseISODate(r.rangeFrom) ??
                AnalyticsDate.parseISODate(r.createdAt)

            guard let dd = d else { continue }
            let s = cal.startOfDay(for: dd)
            if best == nil || s > best! { best = s }
        }
        return best
    }

    private func selectedInterval(cal: Calendar) -> DateInterval {
        if useCustomRange, let s = customStart, let e = customEnd, e > s {
            return DateInterval(
                start: cal.startOfDay(for: s),
                end: cal.startOfDay(for: e).addingTimeInterval(24 * 3600)
            )
        }

        let endBase = latestClosedDayStartIL() ?? cal.startOfDay(for: Date())
        let endExclusive = cal.date(byAdding: .day, value: 1, to: endBase)!

        switch range {
        case .d:
            return DateInterval(start: endBase, end: endExclusive)
        case .w:
            return DateInterval(start: cal.date(byAdding: .day, value: -6, to: endBase)!, end: endExclusive)
        case .m:
            return DateInterval(start: cal.date(byAdding: .day, value: -29, to: endBase)!, end: endExclusive)
        case .y:
            return DateInterval(start: cal.date(byAdding: .year, value: -1, to: endExclusive)!, end: endExclusive)
        }
    }

    private func openHours(for date: Date) -> Double {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = AnalyticsDate.tzIL
        let weekday = cal.component(.weekday, from: date)
        return (weekday == 6) ? 6.0 : 9.0
    }

    private func businessDayStartsInInterval(interval: DateInterval, cal: Calendar) -> [Date] {
        var set = Set<String>()
        var out: [Date] = []

        for r in store.reports {
            guard let d =
                    AnalyticsDate.parseDayIL(r.businessDay) ??
                    AnalyticsDate.parseISODate(r.rangeFrom) ??
                    AnalyticsDate.parseISODate(r.createdAt)
            else { continue }

            let day = cal.startOfDay(for: d)
            if day >= cal.startOfDay(for: interval.start), day < cal.startOfDay(for: interval.end) {
                let k = AnalyticsDate.dayKeyIL(day)
                if !set.contains(k) {
                    set.insert(k)
                    out.append(day)
                }
            }
        }

        return out.sorted()
    }

    private func hourlyFromReportJson(_ json: String?) -> Hourly? {
        guard let s = json, !s.isEmpty, let data = s.data(using: .utf8) else { return nil }

        do {
            if let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let hourlyStr = obj["hourly"] as? String,
               let hourlyData = hourlyStr.data(using: .utf8) {
                return try JSONDecoder().decode(Hourly.self, from: hourlyData)
            }
        } catch {
            return nil
        }

        return nil
    }

    private func downsample(_ values: [Double], maxPoints: Int) -> [Double] {
        guard values.count > maxPoints, maxPoints > 0 else { return values }
        let step = Double(values.count) / Double(maxPoints)
        return (0..<maxPoints).map { i in
            let idx = Int((Double(i) * step).rounded(.down))
            return values[min(idx, values.count - 1)]
        }
    }

    private func pseudoHourShape(count: Int) -> [Double] {
        guard count > 0 else { return [] }

        return (0..<count).map { i in
            let x = Double(i) / Double(max(1, count - 1))
            let lunch = exp(-pow((x - 0.35) / 0.16, 2))
            let dinner = exp(-pow((x - 0.75) / 0.18, 2))
            return (lunch * 0.8 + dinner * 1.0 + 0.15) * 100.0
        }
    }
}

extension ZReportDashboard {
    func parsedChannels() -> ZReportChannels? {
        guard let s = jsonData,
              !s.isEmpty,
              let data = s.data(using: .utf8) else { return nil }

        do {
            let payload = try JSONDecoder().decode(ZReportDashboardJson.self, from: data)

            guard let channelsString = payload.channels,
                  let channelsData = channelsString.data(using: .utf8) else {
                return nil
            }

            return try JSONDecoder().decode(ZReportChannels.self, from: channelsData)
        } catch {
            return nil
        }
    }
}
