import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

struct AppTheme: Identifiable, Equatable {
    let id: String
    let name: String
    let description: String
    let isDark: Bool
    let background: Color
    let foreground: Color
    let card: Color
    let primary: Color
    let primaryForeground: Color
    let secondary: Color
    let secondaryForeground: Color
    let muted: Color
    let mutedForeground: Color
    let border: Color
    let income: Color
    let expense: Color
    let profit: Color
    let previewBg: Color
    let previewCard: Color
    let previewAccent: Color
    let previewText: Color

    static func == (l: AppTheme, r: AppTheme) -> Bool { l.id == r.id }

    var destructive: Color { expense }

    static let classicTeal = AppTheme(
        id: "classic-teal", name: "Classic Teal", description: "The original fintech feel", isDark: false,
        background: Color(hex: 0xF3F5F7), foreground: Color(hex: 0x18202A), card: Color(hex: 0xFFFFFF),
        primary: Color(hex: 0x3D9E94), primaryForeground: Color(hex: 0xFFFFFF),
        secondary: Color(hex: 0xEBEDF0), secondaryForeground: Color(hex: 0x65758B),
        muted: Color(hex: 0xEBEDF0), mutedForeground: Color(hex: 0x65758B), border: Color(hex: 0xE4E7EC),
        income: Color(hex: 0x2EB88A), expense: Color(hex: 0xDF3A3A), profit: Color(hex: 0x30ABE8),
        previewBg: Color(hex: 0xF4F6F8), previewCard: Color(hex: 0xFFFFFF), previewAccent: Color(hex: 0x3E9D96), previewText: Color(hex: 0x191F25))

    static let midnightDark = AppTheme(
        id: "midnight-dark", name: "Midnight Dark", description: "Sleek dark mode", isDark: true,
        background: Color(hex: 0x15171E), foreground: Color(hex: 0xE7EBEF), card: Color(hex: 0x1F2129),
        primary: Color(hex: 0x3399FF), primaryForeground: Color(hex: 0x15171E),
        secondary: Color(hex: 0x282B33), secondaryForeground: Color(hex: 0x98A6B3),
        muted: Color(hex: 0x282B33), mutedForeground: Color(hex: 0x6C7C93), border: Color(hex: 0x2D2F39),
        income: Color(hex: 0x33CC99), expense: Color(hex: 0xDF3A3A), profit: Color(hex: 0x3399FF),
        previewBg: Color(hex: 0x161A22), previewCard: Color(hex: 0x1E2330), previewAccent: Color(hex: 0x3B82F6), previewText: Color(hex: 0xE2E6EC))

    static let emeraldGrowth = AppTheme(
        id: "emerald-growth", name: "Emerald Growth", description: "Nature-inspired wealth", isDark: false,
        background: Color(hex: 0xF0F4F2), foreground: Color(hex: 0x17261F), card: Color(hex: 0xFFFFFF),
        primary: Color(hex: 0x299965), primaryForeground: Color(hex: 0xFFFFFF),
        secondary: Color(hex: 0xE2E9E4), secondaryForeground: Color(hex: 0x628473),
        muted: Color(hex: 0xE2E9E4), mutedForeground: Color(hex: 0x708F80), border: Color(hex: 0xDCE5DF),
        income: Color(hex: 0x2DA96F), expense: Color(hex: 0xD43535), profit: Color(hex: 0x2EB8A1),
        previewBg: Color(hex: 0xF0F5F1), previewCard: Color(hex: 0xFFFFFF), previewAccent: Color(hex: 0x2F8A56), previewText: Color(hex: 0x172B1E))

    static let royalPurple = AppTheme(
        id: "royal-purple", name: "Royal Purple", description: "Luxurious & bold", isDark: false,
        background: Color(hex: 0xF5F3F6), foreground: Color(hex: 0x211929), card: Color(hex: 0xFFFFFF),
        primary: Color(hex: 0x8147D1), primaryForeground: Color(hex: 0xFFFFFF),
        secondary: Color(hex: 0xEBE8ED), secondaryForeground: Color(hex: 0x7A688D),
        muted: Color(hex: 0xEBE8ED), mutedForeground: Color(hex: 0x80708F), border: Color(hex: 0xE3DFE7),
        income: Color(hex: 0x34B288), expense: Color(hex: 0xDD3C64), profit: Color(hex: 0x8147D1),
        previewBg: Color(hex: 0xF5F2F8), previewCard: Color(hex: 0xFFFFFF), previewAccent: Color(hex: 0x7C4DCA), previewText: Color(hex: 0x1E1628))

    static let blackGold = AppTheme(
        id: "black-gold", name: "Black Gold", description: "Premium & exclusive", isDark: true,
        background: Color(hex: 0x151513), foreground: Color(hex: 0xEAE4D7), card: Color(hex: 0x201F1D),
        primary: Color(hex: 0xEEB32B), primaryForeground: Color(hex: 0x151513),
        secondary: Color(hex: 0x2A2927), secondaryForeground: Color(hex: 0xA89F8A),
        muted: Color(hex: 0x2A2927), mutedForeground: Color(hex: 0x877F6E), border: Color(hex: 0x302F2C),
        income: Color(hex: 0xEEB32B), expense: Color(hex: 0xD74242), profit: Color(hex: 0x40BFAA),
        previewBg: Color(hex: 0x141210), previewCard: Color(hex: 0x1D1A16), previewAccent: Color(hex: 0xD4A424), previewText: Color(hex: 0xE4D8B8))

    static let minimalWhite = AppTheme(
        id: "minimal-white", name: "Minimal White", description: "Clean & distraction-free", isDark: false,
        background: Color(hex: 0xFAFAFA), foreground: Color(hex: 0x1F1F1F), card: Color(hex: 0xFFFFFF),
        primary: Color(hex: 0x262626), primaryForeground: Color(hex: 0xFAFAFA),
        secondary: Color(hex: 0xF0F0F0), secondaryForeground: Color(hex: 0x737373),
        muted: Color(hex: 0xF0F0F0), mutedForeground: Color(hex: 0x808080), border: Color(hex: 0xE6E6E6),
        income: Color(hex: 0x30A67F), expense: Color(hex: 0xD43535), profit: Color(hex: 0x3380CC),
        previewBg: Color(hex: 0xFAFAFA), previewCard: Color(hex: 0xFFFFFF), previewAccent: Color(hex: 0x262626), previewText: Color(hex: 0x1F1F1F))

    static let all: [AppTheme] = [classicTeal, midnightDark, emeraldGrowth, royalPurple, blackGold, minimalWhite]

    static func byId(_ id: String) -> AppTheme { all.first { $0.id == id } ?? classicTeal }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = AppTheme.classicTeal
}

extension EnvironmentValues {
    var theme: AppTheme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

/// Fixed palette used by onboarding and the add/detail sheets (the source hardcodes these).
enum Brand {
    static let teal = Color(hex: 0x3E9D96)
    static let tealDark = Color(hex: 0x2D8A83)
    static let tealDeep = Color(hex: 0x267F79)
    static let heroTop = Color(hex: 0xE0F5F3)
    static let heroBottom = Color(hex: 0xC5EBE7)
    static let ink = Color(hex: 0x191F25)
    static let ink2 = Color(hex: 0x1F252C)
    static let muted = Color(hex: 0x7A8390)
    static let label = Color(hex: 0x6F7A87)
    static let bg = Color(hex: 0xF4F6F8)
    static let sheetBg = Color(hex: 0xF8FAFC)
    static let fieldBorder = Color(hex: 0xE4EAF0)
    static let chipBorder = Color(hex: 0xE5EBF1)
    static let chipText = Color(hex: 0x54606E)
    static let placeholder = Color(hex: 0xB4BCC7)
    static let incomeBtn = Color(hex: 0x34A87D)
    static let expenseBtn = Color(hex: 0xE2675B)
    static let incomeSoft = Color(hex: 0xE4F6EF)
    static let incomeInk = Color(hex: 0x219D68)
    static let expenseSoft = Color(hex: 0xFFE9E8)
    static let expenseInk = Color(hex: 0xDF5A52)
}
