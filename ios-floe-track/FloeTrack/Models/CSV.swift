import Foundation

struct CsvImportResult {
    var imported: [Transaction] = []
    var skipped: [(line: Int, reason: String)] = []
}

enum CSV {
    /// Minimal CSV line parser (quoted fields, escaped quotes, commas inside quotes).
    static func parseLine(_ line: String) -> [String] {
        var out: [String] = []
        var field = ""
        var inQuotes = false
        let chars = Array(line)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if inQuotes {
                if c == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" { field.append("\""); i += 2; continue }
                    inQuotes = false; i += 1; continue
                }
                field.append(c); i += 1
            } else {
                if c == "\"" { inQuotes = true; i += 1; continue }
                if c == "," { out.append(field.trimmingCharacters(in: .whitespaces)); field = ""; i += 1; continue }
                field.append(c); i += 1
            }
        }
        out.append(field.trimmingCharacters(in: .whitespaces))
        return out
    }

    private enum Field: CaseIterable { case date, amount, type, category, description, recurring }

    private static let aliases: [String: Field] = [
        "date": .date, "txn_date": .date, "transaction_date": .date, "posted": .date,
        "amount": .amount,
        "type": .type, "kind": .type,
        "category": .category,
        "description": .description, "desc": .description, "memo": .description, "notes": .description, "name": .description,
        "recurring": .recurring, "repeat": .recurring,
    ]

    private static func normalizeHeader(_ h: String) -> String {
        h.trimmingCharacters(in: .whitespaces).lowercased()
            .replacingOccurrences(of: "\\s+", with: "_", options: .regularExpression)
    }

    private static func mapHeader(_ headers: [String]) -> [Field: Int]? {
        var map: [Field: Int] = [:]
        for (i, raw) in headers.enumerated() {
            if let f = aliases[normalizeHeader(raw)] { map[f] = i }
        }
        let required: [Field] = [.date, .amount, .type, .category]
        return required.allSatisfy { map[$0] != nil } ? map : nil
    }

    static func parseDate(_ value: String) -> Date? {
        let s = value.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return nil }
        let cal = Calendar.current

        // ISO: YYYY-MM-DD (date-only is read as a local calendar date), or full timestamp
        if s.range(of: #"^\d{4}-\d{2}-\d{2}"#, options: .regularExpression) != nil {
            if s.count == 10 {
                let p = s.split(separator: "-").compactMap { Int($0) }
                guard p.count == 3, (1...12).contains(p[1]), (1...31).contains(p[2]) else { return nil }
                return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
            }
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = iso.date(from: s) { return d }
            iso.formatOptions = [.withInternetDateTime]
            if let d = iso.date(from: s) { return d }
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            for fmt in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm"] {
                f.dateFormat = fmt
                if let d = f.date(from: s) { return d }
            }
            return nil
        }

        // M/D/YYYY
        if let m = s.wholeMatch(of: /(\d{1,2})\/(\d{1,2})\/(\d{4})/) {
            return cal.date(from: DateComponents(year: Int(m.3), month: Int(m.1), day: Int(m.2)))
        }

        // Generic formats
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        for fmt in ["MMM d, yyyy", "MMMM d, yyyy", "d MMM yyyy", "MMM d yyyy", "M/d/yy", "M-d-yyyy", "yyyy/M/d", "EEE MMM d yyyy"] {
            f.dateFormat = fmt
            if let d = f.date(from: s) { return d }
        }
        return nil
    }

    static func parseAmount(_ value: String) -> Money? {
        guard let m = Money.parse(value), m.cents >= 0 else { return nil }
        return m
    }

    static func parseType(_ value: String) -> TransactionType? {
        switch value.trimmingCharacters(in: .whitespaces).lowercased() {
        case "income", "in", "credit", "+": return .income
        case "expense", "out", "debit", "-": return .expense
        default: return nil
        }
    }

    static func parseRecurring(_ value: String) -> RecurringInterval? {
        switch value.trimmingCharacters(in: .whitespaces).lowercased() {
        case "weekly", "week": return .weekly
        case "monthly", "month": return .monthly
        default: return nil
        }
    }

    static func parse(_ text: String) -> CsvImportResult {
        var result = CsvImportResult()
        let lines = text.replacingOccurrences(of: "\u{FEFF}", with: "")
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard let first = lines.first else {
            result.skipped.append((0, "File is empty."))
            return result
        }

        let headerMap = mapHeader(parseLine(first))
        let indices: [Field: Int] = headerMap ?? [.date: 0, .amount: 1, .type: 2, .category: 3, .description: 4, .recurring: 5]
        let dataLines = headerMap != nil ? Array(lines.dropFirst()) : lines

        for (idx, line) in dataLines.enumerated() {
            let lineNum = headerMap != nil ? idx + 2 : idx + 1
            let cells = parseLine(line)
            if cells.count == 1 && cells[0].isEmpty { continue }

            func get(_ f: Field) -> String {
                guard let i = indices[f], i >= 0, i < cells.count else { return "" }
                return cells[i]
            }
            let category = get(.category).trimmingCharacters(in: .whitespaces)
            let desc = get(.description).trimmingCharacters(in: .whitespaces)
            guard let date = parseDate(get(.date)),
                  let amount = parseAmount(get(.amount)),
                  let type = parseType(get(.type)),
                  !category.isEmpty else {
                result.skipped.append((lineNum, "Invalid or incomplete row."))
                continue
            }
            result.imported.append(Transaction(
                id: UUID().uuidString, amount: amount, category: category,
                description: desc.isEmpty ? category : desc, type: type, date: date,
                recurring: parseRecurring(get(.recurring)), receipt: nil))
        }
        return result
    }

    /// Header: date,amount,type,category,description,recurring
    static func export(_ txs: [Transaction]) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let rows = txs.map { t -> String in
            let category = t.category.contains(",") || t.category.contains("\"")
                ? "\"\(t.category.replacingOccurrences(of: "\"", with: "\"\""))\"" : t.category
            let desc = t.description.replacingOccurrences(of: "\"", with: "\"\"")
            return "\(f.string(from: t.date)),\(t.amount.plainString),\(t.type.rawValue),\(category),\"\(desc)\",\"\(t.recurring?.rawValue ?? "")\""
        }
        return (["date,amount,type,category,description,recurring"] + rows).joined(separator: "\n")
    }
}
