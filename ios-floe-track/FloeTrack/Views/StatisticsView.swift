import SwiftUI

struct StatisticsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.theme) private var theme
    @State private var range: StatRange = .month
    @State private var appeared = false
    @State private var showMonthly = false
    @Namespace private var tabNS

    var body: some View {
        let code = store.profile.currency
        let now = Date.now
        let ranged = Stats.ranged(store.transactions, range, now: now)
        let prev = Stats.previous(store.transactions, range, now: now)
        let cur = Finance.totals(ranged)
        let old = Finance.totals(prev)
        let area = Stats.areaData(ranged, range, now: now)
        let cats = Stats.categories(ranged)
        let insights = Stats.insights(current: ranged, previous: prev)

        ScrollView {
            VStack(spacing: 20) {
                Text("Analytics")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.foreground)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                rangeTabs.padding(.bottom, 4)

                kpis(cur: cur, old: old, code: code)
                    .id(range)
                    .transition(.opacity)

                chartCard(area, code: code)
                    .reveal(appeared, delay: 0.2)

                categoryCard(cats, code: code)
                    .reveal(appeared, delay: 0.3)

                insightsBlock(insights)
                    .reveal(appeared, delay: 0.4)

                Button { showMonthly = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.primary)
                            .frame(width: 36, height: 36)
                            .background(theme.primary.opacity(0.1), in: .rect(cornerRadius: 10))
                        Text("Monthly Overview").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.foreground)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.mutedForeground)
                    }
                    .padding(12)
                    .background(theme.card, in: .rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
                }
                .buttonStyle(PressStyle(scale: 0.98))
                .reveal(appeared, delay: 0.5)

                Text("Swipe left or right to change time range")
                    .font(.system(size: 10))
                    .foregroundStyle(theme.mutedForeground)
                    .opacity(appeared ? 1 : 0)
                    .animation(.easeOut(duration: 0.4).delay(1), value: appeared)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 120)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .animation(.easeInOut(duration: 0.3), value: range)
        }
        .background(theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { v in
            let dx = v.translation.width
            guard abs(dx) > abs(v.translation.height) * 1.2, abs(dx) > 60 else { return }
            let all = StatRange.allCases
            guard let i = all.firstIndex(of: range) else { return }
            if dx > 0 && i > 0 { range = all[i - 1] }
            if dx < 0 && i < all.count - 1 { range = all[i + 1] }
        })
        .sensoryFeedback(.selection, trigger: range)
        .navigationDestination(isPresented: $showMonthly) { MonthlyOverviewView() }
        .onAppear { appeared = true }
    }

    // MARK: Range tabs

    private var rangeTabs: some View {
        HStack(spacing: 4) {
            ForEach(StatRange.allCases) { r in
                let active = r == range
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { range = r }
                } label: {
                    Text(r.label)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(active ? theme.primaryForeground : theme.mutedForeground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(LinearGradient(colors: [theme.primary, theme.primary.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .matchedGeometryEffect(id: "rangeTab", in: tabNS)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(6)
        .background(theme.card, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
    }

    // MARK: KPIs

    private func kpis(cur: Totals, old: Totals, code: String) -> some View {
        let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        return LazyVGrid(columns: cols, spacing: 12) {
            KpiCard(label: "INCOME", value: cur.income, change: Finance.pctChange(cur.income, old.income),
                    icon: "chart.line.uptrend.xyaxis", iconColor: theme.income, tile: theme.income.opacity(0.1), code: code, delay: 0, appeared: appeared)
            KpiCard(label: "EXPENSES", value: cur.expenses, change: Finance.pctChange(cur.expenses, old.expenses),
                    icon: "chart.line.downtrend.xyaxis", iconColor: theme.expense, tile: theme.expense.opacity(0.1), code: code, delay: 0.05, appeared: appeared)
            KpiCard(label: "NET PROFIT", value: cur.profit, change: Finance.pctChange(cur.profit, old.profit),
                    icon: "dollarsign", iconColor: theme.profit, tile: theme.profit.opacity(0.1), code: code, delay: 0.1, appeared: appeared)
            KpiCard(label: "GROWTH", value: cur.income, change: Finance.pctChange(cur.income, old.income),
                    icon: "chart.bar", iconColor: theme.foreground, tile: theme.secondary, code: code, delay: 0.15, appeared: appeared)
        }
    }

    // MARK: Chart

    private func chartCard(_ data: [ChartPoint], code: String) -> some View {
        let income = data.map { Double($0.income.cents) }
        let expense = data.map { Double($0.expense.cents) }
        let profit = data.map { max(0, Double($0.income.cents - $0.expense.cents)) }
        let allMax = max((income + expense + profit).max() ?? 0, 100) // at least 1 currency unit (in cents)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Cash Flow Trend").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.foreground)
                Spacer()
                legend
            }
            CashFlowChart(income: income, expense: expense, allMax: allMax, code: code)
                .id(range)
                .aspectRatio(2, contentMode: .fit)
            HStack {
                ForEach(data) { d in
                    Text(d.label).font(.system(size: 10, weight: .medium)).foregroundStyle(theme.mutedForeground)
                    if d.id != data.last?.id { Spacer(minLength: 0) }
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(16)
        .background(theme.card, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
    }

    private var legend: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) { Circle().fill(theme.income).frame(width: 8, height: 8); Text("Income") }
            HStack(spacing: 4) { Circle().fill(theme.expense).frame(width: 8, height: 8); Text("Expense") }
        }
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(theme.foreground)
    }

    // MARK: Categories

    private func categoryCard(_ cats: [CategoryStat], code: String) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Category Breakdown").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.foreground)
            if cats.isEmpty {
                Text("No data for this period")
                    .font(.system(size: 14)).foregroundStyle(theme.mutedForeground)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
            } else {
                VStack(spacing: 12) {
                    ForEach(Array(cats.enumerated()), id: \.element.id) { i, c in
                        CategoryBar(stat: c, code: code, index: i)
                    }
                }
                .id(range)
                legend.frame(maxWidth: .infinity)
            }
        }
        .padding(16)
        .background(theme.card, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
    }

    // MARK: Insights

    private func insightsBlock(_ items: [Insight]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.primary)
                Text("Smart Insights").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.foreground)
            }
            .padding(.bottom, 2)
            ForEach(items) { item in
                HStack(alignment: .top, spacing: 12) {
                    Text(item.icon).font(.system(size: 18))
                    Text(item.text)
                        .font(.system(size: 14, weight: .medium))
                        .lineSpacing(3)
                        .foregroundStyle(item.tone == .income ? theme.income : item.tone == .expense ? theme.expense : theme.mutedForeground)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(14)
                .background(theme.card, in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
            }
        }
    }
}

// MARK: - KPI card

private struct KpiCard: View {
    @Environment(\.theme) private var theme
    let label: String
    let value: Money
    let change: Int
    let icon: String
    let iconColor: Color
    let tile: Color
    let code: String
    let delay: Double
    let appeared: Bool
    @State private var shown = false

    var body: some View {
        let positive = change >= 0
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label).font(.system(size: 12, weight: .medium)).tracking(0.8).foregroundStyle(theme.mutedForeground)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundStyle(iconColor)
                    .frame(width: 32, height: 32)
                    .background(tile, in: .rect(cornerRadius: 12))
            }
            Text(Fmt.currency(value, code))
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(theme.foreground)
                .lineLimit(1).minimumScaleFactor(0.6)
                .contentTransition(.numericText(value: Double(value.cents)))
            HStack(spacing: 4) {
                Image(systemName: positive ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis").font(.system(size: 9, weight: .bold))
                Text("\(positive ? "+" : "")\(change)%")
                Text("vs prev").foregroundStyle(theme.mutedForeground)
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(positive ? theme.income : theme.expense)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : 20)
        .onAppear {
            withAnimation(.easeOut(duration: 0.5).delay(delay)) { shown = true }
        }
    }
}

// MARK: - Category bar

private struct CategoryBar: View {
    @Environment(\.theme) private var theme
    let stat: CategoryStat
    let code: String
    let index: Int
    @State private var grow = false

    var body: some View {
        let total = Double(stat.total.cents)
        let inc = total > 0 ? Double(stat.income.cents) / total : 0
        let exp = total > 0 ? Double(stat.expense.cents) / total : 0
        VStack(spacing: 6) {
            HStack {
                Text(stat.name).font(.system(size: 12, weight: .medium)).foregroundStyle(theme.foreground)
                Spacer()
                Text(Fmt.currency(stat.total, code)).font(.system(size: 12, weight: .medium)).foregroundStyle(theme.mutedForeground)
            }
            GeometryReader { g in
                HStack(spacing: 0) {
                    if inc > 0 {
                        UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 5)
                            .fill(theme.income)
                            .frame(width: grow ? g.size.width * inc : 0)
                    }
                    if exp > 0 {
                        UnevenRoundedRectangle(bottomTrailingRadius: 5, topTrailingRadius: 5)
                            .fill(theme.expense)
                            .frame(width: grow ? g.size.width * exp : 0)
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(height: 10)
            .background(theme.border, in: Capsule())
            .clipShape(Capsule())
        }
        .opacity(grow ? 1 : 0)
        .offset(x: grow ? 0 : -20)
        .onAppear {
            withAnimation(.easeOut(duration: 0.8).delay(0.1 + Double(index) * 0.05)) { grow = true }
        }
    }
}

// MARK: - Cash flow chart (smooth bezier, same maths as the source SVG)

private struct CashFlowChart: View {
    @Environment(\.theme) private var theme
    let income: [Double]
    let expense: [Double]
    let allMax: Double
    let code: String
    @State private var progress: CGFloat = 0
    @State private var fade: Double = 0

    var body: some View {
        GeometryReader { g in
            let sx = g.size.width / 360
            let sy = g.size.height / 180
            ZStack(alignment: .topLeading) {
                ForEach([0.25, 0.5, 0.75], id: \.self) { pct in
                    let y = (180 - 16 - pct * (180 - 32)) * sy
                    Path { p in
                        p.move(to: CGPoint(x: 16 * sx, y: y))
                        p.addLine(to: CGPoint(x: (360 - 16) * sx, y: y))
                    }
                    .stroke(theme.border, style: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
                    Text(Fmt.currency(Money(cents: Int64(Finance.jsRound(allMax * pct / 100)) * 100), code))
                        .font(.system(size: 9))
                        .foregroundStyle(theme.mutedForeground)
                        .fixedSize()
                        .offset(x: 20 * sx, y: y - 15)
                }

                SmoothArea(values: income).fill(LinearGradient(colors: [theme.income.opacity(0.3), theme.income.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    .opacity(fade)
                SmoothLine(values: income).trim(from: 0, to: progress)
                    .stroke(theme.income, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                SmoothArea(values: expense).fill(LinearGradient(colors: [theme.expense.opacity(0.2), theme.expense.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    .opacity(fade)
                SmoothLine(values: expense).trim(from: 0, to: progress)
                    .stroke(theme.expense, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) { fade = 1 }
            withAnimation(.easeOut(duration: 1.2)) { progress = 1 }
        }
    }
}

/// Points in the source's 360×180 viewBox, each series scaled to its own max (as in the source).
private func chartPoints(_ values: [Double], in rect: CGRect) -> [CGPoint] {
    let w: CGFloat = 360, h: CGFloat = 180, pad: CGFloat = 16
    let mx = max(values.max() ?? 0, 100)
    let step = (w - pad * 2) / CGFloat(max(1, values.count - 1))
    let sx = rect.width / w, sy = rect.height / h
    return values.enumerated().map { i, v in
        CGPoint(x: (pad + CGFloat(i) * step) * sx, y: (h - pad - CGFloat(v / mx) * (h - pad * 2)) * sy)
    }
}

private func smoothPath(_ pts: [CGPoint]) -> Path {
    var p = Path()
    guard pts.count >= 2 else { return p }
    p.move(to: pts[0])
    for i in 1..<pts.count {
        let prev = pts[i - 1], cur = pts[i]
        let cpx = (prev.x + cur.x) / 2
        p.addCurve(to: cur, control1: CGPoint(x: cpx, y: prev.y), control2: CGPoint(x: cpx, y: cur.y))
    }
    return p
}

private struct SmoothLine: Shape {
    let values: [Double]
    func path(in rect: CGRect) -> Path { smoothPath(chartPoints(values, in: rect)) }
}

private struct SmoothArea: Shape {
    let values: [Double]
    func path(in rect: CGRect) -> Path {
        let pts = chartPoints(values, in: rect)
        var p = smoothPath(pts)
        guard let first = pts.first, let last = pts.last, pts.count >= 2 else { return p }
        p.addLine(to: CGPoint(x: last.x, y: rect.height))
        p.addLine(to: CGPoint(x: first.x, y: rect.height))
        p.closeSubpath()
        return p
    }
}

// MARK: - Reveal helper

private extension View {
    func reveal(_ on: Bool, delay: Double) -> some View {
        self
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : 20)
            .animation(.easeOut(duration: 0.5).delay(delay), value: on)
    }
}
