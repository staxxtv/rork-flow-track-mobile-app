import Foundation

nonisolated enum TransactionType: String, Codable, Sendable, CaseIterable, Hashable {
    case income
    case expense

    var label: String { self == .income ? "Income" : "Expense" }
}

nonisolated enum RecurringInterval: String, Codable, Sendable, CaseIterable, Hashable {
    case weekly
    case monthly

    var label: String { self == .weekly ? "Weekly" : "Monthly" }
}

/// A money amount stored as an exact integer number of cents (no floating point drift).
nonisolated struct Money: Codable, Sendable, Hashable, Comparable {
    var cents: Int64

    static let zero = Money(cents: 0)

    static func + (l: Money, r: Money) -> Money { Money(cents: l.cents + r.cents) }
    static func - (l: Money, r: Money) -> Money { Money(cents: l.cents - r.cents) }
    static func += (l: inout Money, r: Money) { l.cents += r.cents }
    static func < (l: Money, r: Money) -> Bool { l.cents < r.cents }

    var decimal: Decimal { Decimal(cents) / 100 }

    /// Plain string like "100.5" or "100" (matches JS `Number.toString()` for exports and edit fields).
    var plainString: String {
        let whole = cents / 100
        let frac = abs(cents % 100)
        let sign = cents < 0 && whole == 0 ? "-" : ""
        if frac == 0 { return "\(sign)\(whole)" }
        let fracStr = frac % 10 == 0 ? "\(frac / 10)" : String(format: "%02d", frac)
        return "\(sign)\(whole).\(fracStr)"
    }

    /// Parses user/CSV input exactly using Decimal and rounds half-up to cents.
    static func parse(_ raw: String) -> Money? {
        let cleaned = raw.replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: ",", with: "")
            .components(separatedBy: .whitespacesAndNewlines).joined()
        guard !cleaned.isEmpty else { return nil }
        // Accept leading numeric prefix like JS parseFloat does, e.g. "12.5abc" -> 12.5
        var prefix = ""
        var seenDot = false
        for (i, ch) in cleaned.enumerated() {
            if ch.isNumber { prefix.append(ch) }
            else if ch == "." && !seenDot { seenDot = true; prefix.append(ch) }
            else if (ch == "-" || ch == "+") && i == 0 { prefix.append(ch) }
            else { break }
        }
        guard let dec = Decimal(string: prefix, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        var value = dec * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 0, .plain)
        let n = NSDecimalNumber(decimal: rounded)
        guard n != .notANumber else { return nil }
        return Money(cents: n.int64Value)
    }
}

nonisolated struct Receipt: Codable, Sendable, Hashable {
    var fileName: String      // stored file inside the Receipts directory
    var originalName: String
    var isPDF: Bool
}

nonisolated struct Transaction: Codable, Sendable, Identifiable, Hashable {
    var id: String
    var amount: Money
    var category: String
    var description: String
    var type: TransactionType
    var date: Date
    var recurring: RecurringInterval?
    var receipt: Receipt?
}

nonisolated enum AvatarChoice: Codable, Sendable, Hashable {
    case none
    case preset(Int)          // 1...6, bundled
    case custom(String)       // file name in app storage
}

nonisolated struct Profile: Codable, Sendable, Hashable {
    var displayName: String = ""
    var avatar: AvatarChoice = .none
    var currency: String = "USD"
    var onboardingComplete: Bool = false
}

nonisolated struct AppSettings: Codable, Sendable, Hashable {
    var themeId: String = "classic-teal"
    var customIncome: [String] = []
    var customExpense: [String] = []
}

enum Categories {
    static let income = ["Freelance", "Client", "Consulting", "Sales", "Investment", "Other"]
    static let expense = ["Software", "Marketing", "Office", "Utilities", "Travel", "Food", "Equipment", "Other"]

    static func base(_ type: TransactionType) -> [String] { type == .income ? income : expense }
}

let supportedCurrencies = ["USD", "EUR", "GBP", "CAD", "AUD", "JPY"]
