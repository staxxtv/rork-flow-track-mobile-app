import SwiftUI

enum AppTab: Hashable, CaseIterable {
    case home, transactions, statistics, settings

    var label: String {
        switch self {
        case .home: "Home"
        case .transactions: "Transactions"
        case .statistics: "Statistics"
        case .settings: "Settings"
        }
    }

    var icon: String {
        switch self {
        case .home: "house"
        case .transactions: "arrow.left.arrow.right"
        case .statistics: "chart.xyaxis.line"
        case .settings: "gearshape"
        }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(ToastCenter.self) private var toasts
    @State private var tab: AppTab = .home
    @State private var showAdd = false
    @State private var addedCount = 0

    var body: some View {
        let theme = store.theme
        ZStack {
            if store.profile.onboardingComplete {
                MainShell(tab: $tab, showAdd: $showAdd)
                    .transition(.opacity)
            } else {
                OnboardingView(onAddFirst: {
                    Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        showAdd = true
                    }
                })
                .transition(.opacity)
            }
            ToastOverlay(center: toasts)
        }
        .animation(.easeInOut(duration: 0.35), value: store.profile.onboardingComplete)
        .environment(\.theme, theme)
        .preferredColorScheme(store.profile.onboardingComplete ? (theme.isDark ? .dark : .light) : .light)
        .tint(theme.primary)
        .sheet(isPresented: $showAdd) {
            AddTransactionSheet(onAdded: { addedCount += 1 })
                .environment(\.theme, theme)
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(24)
        }
        .sensoryFeedback(.success, trigger: addedCount)
    }
}

private struct MainShell: View {
    @Environment(\.theme) private var theme
    @Binding var tab: AppTab
    @Binding var showAdd: Bool
    @Namespace private var pill

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            Group {
                switch tab {
                case .home: NavigationStack { DashboardView() }
                case .transactions: NavigationStack { TransactionsView() }
                case .statistics: NavigationStack { StatisticsView() }
                case .settings: NavigationStack { SettingsView() }
                }
            }
            .id(tab)
            .transition(.opacity)
        }
        .animation(.easeOut(duration: 0.18), value: tab)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            HStack(spacing: 0) {
                tabButton(.home)
                tabButton(.transactions)
            }
            Color.clear.frame(width: 80)
            HStack(spacing: 0) {
                tabButton(.statistics)
                tabButton(.settings)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 74)
        .frame(maxWidth: 512)
        .frame(maxWidth: .infinity)
        .background(theme.background.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(theme.border).frame(height: 1) }
        .overlay(alignment: .top) { fab.offset(y: -22) }
        .sensoryFeedback(.selection, trigger: tab)
    }

    private func tabButton(_ t: AppTab) -> some View {
        let active = tab == t
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { tab = t }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: t.icon)
                    .font(.system(size: 20, weight: .regular))
                    .frame(height: 24)
                Text(t.label)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(active ? theme.primary : theme.mutedForeground)
            .padding(.vertical, 4).padding(.horizontal, 8)
            .overlay(alignment: .top) {
                if active {
                    Capsule().fill(theme.primary)
                        .frame(width: 32, height: 4)
                        .offset(y: -4)
                        .matchedGeometryEffect(id: "nav-pill", in: pill)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.94))
        .accessibilityLabel(t.label)
    }

    private var fab: some View {
        Button { showAdd = true } label: {
            Image(systemName: "plus")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(theme.primary, in: .circle)
                .overlay(Circle().stroke(theme.background, lineWidth: 4))
                .shadow(color: theme.primary.opacity(0.5), radius: 12, y: 8)
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .accessibilityLabel("Add transaction")
    }
}
