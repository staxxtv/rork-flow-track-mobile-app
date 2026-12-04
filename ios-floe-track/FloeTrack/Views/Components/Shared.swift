import SwiftUI
import Observation

// MARK: - Toasts (sonner-style, top center)

@Observable
final class ToastCenter {
    struct Item: Identifiable, Equatable {
        enum Kind { case success, error, info, plain }
        let id = UUID()
        let kind: Kind
        let title: String
        let detail: String?
    }

    var current: Item?
    @ObservationIgnored private var task: Task<Void, Never>?

    func show(_ title: String, _ detail: String? = nil, kind: Item.Kind = .plain, duration: Double = 3) {
        task?.cancel()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            current = Item(kind: kind, title: title, detail: detail)
        }
        task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) { self?.current = nil }
        }
    }

    func success(_ t: String, _ d: String? = nil, duration: Double = 3) { show(t, d, kind: .success, duration: duration) }
    func error(_ t: String, _ d: String? = nil, duration: Double = 4) { show(t, d, kind: .error, duration: duration) }
    func info(_ t: String, _ d: String? = nil) { show(t, d, kind: .info) }
}

struct ToastOverlay: View {
    let center: ToastCenter

    var body: some View {
        VStack {
            if let t = center.current {
                HStack(alignment: .top, spacing: 10) {
                    switch t.kind {
                    case .success: Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(hex: 0x219D68))
                    case .error: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Color(hex: 0xDF3A3A))
                    case .info: Image(systemName: "info.circle.fill").foregroundStyle(Color(hex: 0x3E9D96))
                    case .plain: EmptyView()
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.title).font(.system(size: 14, weight: .semibold))
                        if let d = t.detail {
                            Text(d).font(.system(size: 13)).foregroundStyle(Color(hex: 0x6F7A87))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Brand.ink2)
                .padding(.horizontal, 16).padding(.vertical, 13)
                .frame(maxWidth: 360)
                .background(.white, in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: 0xE6EBF1)))
                .shadow(color: .black.opacity(0.08), radius: 16, y: 6)
                .padding(.horizontal, 20)
                .transition(.move(edge: .top).combined(with: .opacity))
                .onTapGesture { withAnimation { center.current = nil } }
            }
            Spacer()
        }
        .padding(.top, 6)
        .allowsHitTesting(center.current != nil)
    }
}

// MARK: - Press style

struct PressStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Avatar

struct AvatarImage: View {
    @Environment(AppStore.self) private var store
    var fallback: AnyView

    var body: some View {
        if let img = store.avatarImage() {
            Image(uiImage: img).resizable().scaledToFill()
        } else {
            fallback
        }
    }
}

// MARK: - Card style

extension View {
    func cardStyle(_ theme: AppTheme, radius: CGFloat = 16) -> some View {
        self
            .background(theme.card, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(theme.border, lineWidth: 1))
            .shadow(color: Color(red: 15/255, green: 23/255, blue: 42/255).opacity(theme.isDark ? 0 : 0.10), radius: 9, y: 8)
    }
}

// MARK: - Transaction icon tile

struct TxIcon: View {
    @Environment(\.theme) private var theme
    let type: TransactionType
    var size: CGFloat = 40
    var radius: CGFloat = 12
    var iconSize: CGFloat = 18

    var body: some View {
        let c = type == .income ? theme.income : theme.expense
        Image(systemName: type == .income ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis")
            .font(.system(size: iconSize * 0.85, weight: .semibold))
            .foregroundStyle(c)
            .frame(width: size, height: size)
            .background(c.opacity(0.1), in: .rect(cornerRadius: radius))
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxW = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, width: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > 0 && x + sz.width > maxW { x = 0; y += rowH + spacing; rowH = 0 }
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
            width = max(width, x - spacing)
        }
        return CGSize(width: proposal.width ?? width, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > bounds.minX && x + sz.width > bounds.maxX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing
            rowH = max(rowH, sz.height)
        }
    }
}
