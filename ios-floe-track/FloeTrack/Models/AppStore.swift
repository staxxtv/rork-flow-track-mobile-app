import Foundation
import Observation
import UIKit

/// Local-first persistent store. Everything lives in Application Support as JSON files
/// written atomically, so data survives restarts and app updates.
@Observable
final class AppStore {
    private(set) var transactions: [Transaction] = []
    private(set) var profile = Profile()
    private(set) var settings = AppSettings()

    var theme: AppTheme { AppTheme.byId(settings.themeId) }

    @ObservationIgnored private let dir: URL
    @ObservationIgnored let receiptsDir: URL
    @ObservationIgnored private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }()
    @ObservationIgnored private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        dir = base.appendingPathComponent("FloeTrack", isDirectory: true)
        receiptsDir = dir.appendingPathComponent("Receipts", isDirectory: true)
        try? FileManager.default.createDirectory(at: receiptsDir, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = false
        var d = dir
        try? d.setResourceValues(values)
        load()
    }

    // MARK: Persistence

    private func url(_ name: String) -> URL { dir.appendingPathComponent(name) }

    private func load() {
        if let data = try? Data(contentsOf: url("transactions.json")),
           let v = try? decoder.decode([Transaction].self, from: data) { transactions = v }
        if let data = try? Data(contentsOf: url("profile.json")),
           let v = try? decoder.decode(Profile.self, from: data) { profile = v }
        if let data = try? Data(contentsOf: url("settings.json")),
           let v = try? decoder.decode(AppSettings.self, from: data) { settings = v }
    }

    private func write<T: Encodable>(_ value: T, to name: String) {
        do {
            let data = try encoder.encode(value)
            try data.write(to: url(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            #if DEBUG
            print("store_write_failed file=\(name) error=\(error)")
            #endif
        }
    }

    private func saveTransactions() { write(transactions, to: "transactions.json") }
    private func saveProfile() { write(profile, to: "profile.json") }
    private func saveSettings() { write(settings, to: "settings.json") }

    // MARK: Transactions

    func add(_ t: Transaction) {
        transactions.insert(t, at: 0)
        saveTransactions()
    }

    func importTransactions(_ items: [Transaction]) {
        transactions = items + transactions
        saveTransactions()
    }

    func update(_ t: Transaction) {
        guard let i = transactions.firstIndex(where: { $0.id == t.id }) else { return }
        transactions[i] = t
        saveTransactions()
    }

    func delete(id: String) {
        if let t = transactions.first(where: { $0.id == id }), let r = t.receipt {
            try? FileManager.default.removeItem(at: receiptsDir.appendingPathComponent(r.fileName))
        }
        transactions.removeAll { $0.id == id }
        saveTransactions()
    }

    func saveReceipt(data: Data, originalName: String, isPDF: Bool) -> Receipt? {
        let ext = isPDF ? "pdf" : (URL(fileURLWithPath: originalName).pathExtension.isEmpty ? "jpg" : URL(fileURLWithPath: originalName).pathExtension.lowercased())
        let name = "\(UUID().uuidString).\(ext)"
        do {
            try data.write(to: receiptsDir.appendingPathComponent(name), options: .atomic)
            return Receipt(fileName: name, originalName: originalName, isPDF: isPDF)
        } catch { return nil }
    }

    func receiptURL(_ r: Receipt) -> URL { receiptsDir.appendingPathComponent(r.fileName) }

    // MARK: Profile

    func completeOnboarding(name: String, avatar: AvatarChoice) {
        profile.displayName = name
        profile.avatar = avatar
        profile.onboardingComplete = true
        saveProfile()
    }

    func setDisplayName(_ name: String) { profile.displayName = name; saveProfile() }
    func setCurrency(_ c: String) { profile.currency = c; saveProfile() }

    func setAvatar(_ a: AvatarChoice) {
        if case .custom(let old) = profile.avatar, a != profile.avatar {
            try? FileManager.default.removeItem(at: url(old))
        }
        profile.avatar = a
        saveProfile()
    }

    /// Stores a custom avatar photo (downscaled JPEG) and returns its choice.
    func storeAvatarImage(_ data: Data) -> AvatarChoice? {
        guard let img = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 512
        let scale = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpg = resized.jpegData(compressionQuality: 0.85) else { return nil }
        let name = "avatar-\(UUID().uuidString).jpg"
        do { try jpg.write(to: url(name), options: .atomic) } catch { return nil }
        return .custom(name)
    }

    func avatarImage() -> UIImage? {
        switch profile.avatar {
        case .none: return nil
        case .preset(let i): return UIImage(named: "avatar\(i)")
        case .custom(let name): return UIImage(contentsOfFile: url(name).path)
        }
    }

    func avatarFileURL(_ name: String) -> URL { url(name) }

    // MARK: Settings

    func setTheme(_ id: String) { settings.themeId = id; saveSettings() }

    func customCategories(_ type: TransactionType) -> [String] {
        type == .income ? settings.customIncome : settings.customExpense
    }

    func addCustomCategory(_ type: TransactionType, _ name: String) {
        let existing = Categories.base(type) + customCategories(type)
        guard !existing.contains(where: { $0.lowercased() == name.lowercased() }) else { return }
        if type == .income { settings.customIncome.append(name) } else { settings.customExpense.append(name) }
        saveSettings()
    }

    // MARK: Reset

    func resetAll() {
        try? FileManager.default.removeItem(at: dir)
        try? FileManager.default.createDirectory(at: receiptsDir, withIntermediateDirectories: true)
        transactions = []
        profile = Profile()
        settings = AppSettings()
    }
}
