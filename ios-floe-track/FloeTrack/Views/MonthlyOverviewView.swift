import SwiftUI

struct MonthlyOverviewView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var expanded: String?
    @State private var appeared = false

    private struct MonthKey: Hashable { let year: Int; let month: Int; var id: String { "\(year)-\(month)" } }

    private var months: [MonthKey] {
        let cal = Calendar.current
        let set = Set(store.transactions.map {
            let c = cal.dateComponents([.year, .month], from: $0.date)
            return MonthKey(year: c.year!, month: c.month!)
        })
        return set.sorted { $0.year != $1.year ? $0.year > $1.year : $0.month > $1.month }
    }

    var body: some View {
        let code = store.profile.currency
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    Button { dismiss() } label: {
                        Image(systemName: "arrow.left").font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(theme.foreground)
                            .frame(width: 40, height: 40)
                            .background(theme.card, in: .rect(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border))
                    }
                    .buttonStyle(PressStyle(scale: 0.92))
                    .accessibilityLabel("Back")
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Monthly Overview").font(.system(size: 34, weight: .semibold)).foregroundStyle(theme.foreground)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text("Tap a month to view breakdown details").font(.system(size: 14)).foregroundStyle(theme.mutedForeground)
                    }
                }
                .padding(.bottom, 24)

                if months.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "dollarsign").font(.system(size: 36))
                        Text("No data yet")
                    }
                    .foregroundStyle(theme.mutedForeground)
                    .frame(maxWidth: .infinity)
                    .padding(40)
                    .background(theme.card, in: .rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
                } else {
                    VStack(spacing: 12) {
                        ForEach(Array(months.enumerated()), id: \.element) { i, m in
                            monthBlock(m, code: code)
                                .opacity(appeared ? 1 : 0)
                                .offset(y: appeared ? 0 : 12)
                                .animation(.easeOut(duration: 0.35).delay(Double(i) * 0.05), value: appeared)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 120)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { appeared = true }
    }

    private func monthBlock(_ m: MonthKey, code: String) -> some View {
        let txs = Finance.monthTransactions(store.transactions, year: m.year, month: m.month).sorted { $0.date > $1.date }
        let totals = Finance.totals(txs)
        let label = Fmt.date(Calendar.current.date(from: DateComponents(year: m.year, month: m.month, day: 1))!, "MMMMyyyy")
        let isExpanded = expanded == m.id
        return VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { expanded = isExpanded ? nil : m.id }
            } label: {
                VStack(spacing: 8) {
                    HStack {
                        Text(label).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.foreground)
                        Spacer()
                        Image(systemName: "chevron.down").font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.mutedForeground)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                    HStack(spacing: 16) {
                        HStack(spacing: 6) {
                            Image(systemName: "chart.line.uptrend.xyaxis").font(.system(size: 11, weight: .semibold))
                            Text(Fmt.currency(totals.income, code)).font(.system(size: 14, weight: .semibold))
                        }.foregroundStyle(theme.income)
                        HStack(spacing: 6) {
                            Image(systemName: "chart.line.downtrend.xyaxis").font(.system(size: 11, weight: .semibold))
                            Text(Fmt.currency(totals.expenses, code)).font(.system(size: 14, weight: .semibold))
                        }.foregroundStyle(theme.expense)
                        Spacer()
                        Text(Fmt.currency(totals.profit, code)).font(.system(size: 14, weight: .bold))
                            .foregroundStyle(totals.profit.cents >= 0 ? theme.income : theme.expense)
                    }
                }
                .padding(16)
                .cardStyle(theme, radius: 16)
                .contentShape(.rect)
            }
            .buttonStyle(PressStyle(scale: 0.98))

            if isExpanded {
                VStack(spacing: 8) {
                    ForEach(txs) { t in
                        HStack {
                            HStack(spacing: 8) {
                                TxIcon(type: t.type, size: 32, radius: 8, iconSize: 14)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(t.description).font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.foreground)
                                    Text(t.category).font(.system(size: 10)).foregroundStyle(theme.mutedForeground)
                                }
                            }
                            Spacer()
                            Text("\(t.type == .income ? "+" : "-")\(Fmt.currency(t.amount, code))")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(t.type == .income ? theme.income : theme.expense)
                        }
                        .padding(12)
                        .background(theme.muted, in: .rect(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border))
                    }
                }
                .padding(.top, 8)
                .padding(.leading, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}
