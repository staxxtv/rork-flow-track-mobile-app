import Foundation

enum Fmt {
    private static var cache: [String: NumberFormatter] = [:]

    /// en-US currency, 0 fraction digits (matches Intl.NumberFormat in the source).
    static func currency(_ m: Money, _ code: String) -> String {
        let f: NumberFormatter
        if let c = cache[code] { f = c } else {
            f = NumberFormatter()
            f.locale = Locale(identifier: "en_US")
            f.numberStyle = .currency
            f.currencyCode = code
            f.minimumFractionDigits = 0
            f.maximumFractionDigits = 0
            f.roundingMode = .halfUp
            cache[code] = f
        }
        return f.string(from: NSDecimalNumber(decimal: m.decimal)) ?? "\(code) \(m.plainString)"
    }

    static let enUS = Locale(identifier: "en_US")

    static func date(_ d: Date, _ format: String) -> String {
        let f = DateFormatter()
        f.locale = enUS
        f.setLocalizedDateFormatFromTemplate(format)
        return f.string(from: d)
    }

    /// Today / Yesterday / "Mar 4" (+ year when not current year).
    static func relativeDay(_ d: Date, now: Date = .now) -> String {
        let cal = Calendar.current
        let diff = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: now)).day ?? 0
        if diff == 0 { return "Today" }
        if diff == 1 { return "Yesterday" }
        let sameYear = cal.component(.year, from: d) == cal.component(.year, from: now)
        return date(d, sameYear ? "MMMd" : "MMMdyyyy")
    }

    static func initials(_ name: String) -> String {
        name.split(separator: " ").prefix(2).compactMap { $0.first?.uppercased() }.joined()
    }
}

struct Totals {
    var income: Money = .zero
    var expenses: Money = .zero
    var profit: Money { income - expenses }
}

enum Finance {
    static func monthTransactions(_ txs: [Transaction], year: Int, month: Int) -> [Transaction] {
        // month is 1...12; supports overflow (e.g. 0 -> December of previous year)
        let cal = Calendar.current
        guard let start = cal.date(from: DateComponents(year: year, month: month, day: 1)),
              let end = cal.date(byAdding: .month, value: 1, to: start) else { return [] }
        return txs.filter { $0.date >= start && $0.date < end }
    }

    static func totals(_ txs: [Transaction]) -> Totals {
        var t = Totals()
        for x in txs {
            if x.type == .income { t.income += x.amount } else { t.expenses += x.amount }
        }
        return t
    }

    /// Month-over-month profit growth, exactly as the source computes it.
    static func growth(current: Money, last: Money) -> Int {
        if last.cents > 0 {
            return jsRound(Double(current.cents - last.cents) / Double(last.cents) * 100)
        }
        return current.cents > 0 ? 100 : 0
    }

    static func pctChange(_ current: Money, _ previous: Money) -> Int {
        if previous.cents == 0 { return current.cents > 0 ? 100 : 0 }
        // JS Math.round rounds .5 toward +infinity
        let v = Double(current.cents - previous.cents) / Double(previous.cents) * 100
        return Int((v + 0.5).rounded(.down))
    }

    static func jsRound(_ v: Double) -> Int { Int((v + 0.5).rounded(.down)) }
}

// MARK: - Statistics

enum StatRange: String, CaseIterable, Identifiable {
    case week, month, quarter, year
    var id: String { rawValue }
    var label: String { ["week": "7D", "month": "30D", "quarter": "90D", "year": "1Y"][rawValue]! }
    var days: Int { switch self { case .week: 7; case .month: 30; case .quarter: 90; case .year: 365 } }
}

struct ChartPoint: Identifiable {
    let id: Int
    let label: String
    var income: Money = .zero
    var expense: Money = .zero
}

struct CategoryStat: Identifiable {
    var id: String { name }
    let name: String
    var income: Money = .zero
    var expense: Money = .zero
    var total: Money { income + expense }
}

struct Insight: Identifiable {
    enum Tone { case income, expense, muted }
    let id = UUID()
    let icon: String
    let text: String
    let tone: Tone
}

enum Stats {
    static func ranged(_ txs: [Transaction], _ r: StatRange, now: Date = .now) -> [Transaction] {
        let cutoff = now.addingTimeInterval(-Double(r.days) * 86400)
        return txs.filter { $0.date >= cutoff }
    }

    static func previous(_ txs: [Transaction], _ r: StatRange, now: Date = .now) -> [Transaction] {
        let start = now.addingTimeInterval(-Double(r.days) * 2 * 86400)
        let end = now.addingTimeInterval(-Double(r.days) * 86400)
        return txs.filter { $0.date >= start && $0.date < end }
    }

    static func areaData(_ txs: [Transaction], _ r: StatRange, now: Date = .now) -> [ChartPoint] {
        let cal = Calendar.current
        var pts: [ChartPoint] = []
        switch r {
        case .week:
            let today = cal.startOfDay(for: now)
            for i in stride(from: 6, through: 0, by: -1) {
                let d = cal.date(byAdding: .day, value: -i, to: today)!
                pts.append(ChartPoint(id: 6 - i, label: Fmt.date(d, "EEE")))
            }
            for t in txs {
                let diff = Int((now.timeIntervalSince(t.date) / 86400).rounded(.down))
                let idx = 6 - diff
                if idx >= 0 && idx < 7 { add(t, to: &pts[idx]) }
            }
        case .month:
            for i in 0..<6 { pts.append(ChartPoint(id: i, label: "W\(i + 1)")) }
            for t in txs {
                let day = cal.component(.day, from: t.date)
                add(t, to: &pts[min(5, (day - 1) / 5)])
            }
        case .quarter, .year:
            let months = r == .quarter ? 3 : 7
            let comps = cal.dateComponents([.year, .month], from: now)
            for i in stride(from: months - 1, through: 0, by: -1) {
                let d = cal.date(from: DateComponents(year: comps.year, month: comps.month! - i, day: 1))!
                pts.append(ChartPoint(id: months - 1 - i, label: Fmt.date(d, "MMM")))
            }
            for t in txs {
                // Source matches by short month label; matching by label keeps identical behaviour.
                let label = Fmt.date(t.date, "MMM")
                if let idx = pts.firstIndex(where: { $0.label == label }) { add(t, to: &pts[idx]) }
            }
        }
        return pts
    }

    private static func add(_ t: Transaction, to p: inout ChartPoint) {
        if t.type == .income { p.income += t.amount } else { p.expense += t.amount }
    }

    static func categories(_ txs: [Transaction]) -> [CategoryStat] {
        var order: [String] = []
        var map: [String: CategoryStat] = [:]
        for t in txs {
            if map[t.category] == nil { map[t.category] = CategoryStat(name: t.category); order.append(t.category) }
            if t.type == .income { map[t.category]!.income += t.amount } else { map[t.category]!.expense += t.amount }
        }
        let list = order.compactMap { map[$0] }
        // stable sort desc by total
        return list.enumerated().sorted { a, b in
            a.element.total == b.element.total ? a.offset < b.offset : a.element.total > b.element.total
        }.map(\.element).prefix(6).map { $0 }
    }

    static func insights(current: [Transaction], previous: [Transaction]) -> [Insight] {
        var out: [Insight] = []
        var curExp: [String: Money] = [:], prevExp: [String: Money] = [:]
        var curOrder: [String] = [], prevOrder: [String] = []
        for t in current where t.type == .expense {
            if curExp[t.category] == nil { curOrder.append(t.category) }
            curExp[t.category, default: .zero] += t.amount
        }
        for t in previous where t.type == .expense {
            if prevExp[t.category] == nil { prevOrder.append(t.category) }
            prevExp[t.category, default: .zero] += t.amount
        }

        var inc = ("", 0)
        for cat in curOrder {
            let prev = prevExp[cat] ?? .zero, cur = curExp[cat] ?? .zero
            if prev.cents > 0 {
                let c = Finance.pctChange(cur, prev)
                if c > inc.1 { inc = (cat, c) }
            }
        }
        if inc.1 > 10 {
            out.append(Insight(icon: "📈", text: "Your \(inc.0.lowercased()) expenses increased \(inc.1)% this period", tone: .expense))
        }

        var dec = ("", 0)
        for cat in prevOrder {
            let prev = prevExp[cat] ?? .zero, cur = curExp[cat] ?? .zero
            if prev.cents > 0 {
                let c = Finance.pctChange(prev, cur)
                if c > dec.1 { dec = (cat, c) }
            }
        }
        if dec.1 > 10 {
            out.append(Insight(icon: "💰", text: "Great job! You saved \(dec.1)% on \(dec.0.lowercased()) spending", tone: .income))
        }

        if let top = curOrder.map({ ($0, curExp[$0]!) }).enumerated()
            .sorted(by: { $0.element.1 == $1.element.1 ? $0.offset < $1.offset : $0.element.1 > $1.element.1 })
            .first?.element {
            let total = curExp.values.reduce(Money.zero, +)
            let pct = total.cents > 0 ? Finance.jsRound(Double(top.1.cents) / Double(total.cents) * 100) : 0
            out.append(Insight(icon: "🎯", text: "\(top.0) is your top expense at \(pct)% of total spending", tone: .muted))
        }

        let curIncome = current.filter { $0.type == .income }.reduce(Money.zero) { $0 + $1.amount }
        let prevIncome = previous.filter { $0.type == .income }.reduce(Money.zero) { $0 + $1.amount }
        let ip = Finance.pctChange(curIncome, prevIncome)
        if ip > 5 {
            out.append(Insight(icon: "🚀", text: "Income is up \(ip)% compared to previous period", tone: .income))
        } else if ip < -5 {
            out.append(Insight(icon: "⚠️", text: "Income dropped \(abs(ip))% — consider diversifying revenue", tone: .expense))
        }

        if out.isEmpty {
            out.append(Insight(icon: "✨", text: "Keep tracking to unlock personalized spending insights", tone: .muted))
        }
        return Array(out.prefix(3))
    }
}
