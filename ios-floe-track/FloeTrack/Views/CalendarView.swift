import SwiftUI

struct CalendarView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var selected = Calendar.current.startOfDay(for: .now)
    @State private var viewMonth: Date = {
        let c = Calendar.current
        return c.date(from: c.dateComponents([.year, .month], from: .now))!
    }()
    @State private var direction = 1

    private let cal = Calendar.current

    private var byDay: [Date: [Transaction]] {
        Dictionary(grouping: store.transactions) { cal.startOfDay(for: $0.date) }
    }

    var body: some View {
        let map = byDay
        let dayTxs = (map[selected] ?? []).sorted { $0.date > $1.date }
        ScrollView {
            VStack(spacing: 0) {
                header.padding(.bottom, 24)
                calendarCard(map).padding(.bottom, 24)
                selectedHeader(count: dayTxs.count).padding(.bottom, 16)
                if dayTxs.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "wallet.bifold").font(.system(size: 22))
                        Text("No transactions for this day.").font(.system(size: 14))
                    }
                    .foregroundStyle(theme.mutedForeground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 64)
                    .background(theme.muted, in: .rect(cornerRadius: 24))
                    .overlay(RoundedRectangle(cornerRadius: 24).stroke(theme.border, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                    .transition(.opacity)
                } else {
                    VStack(spacing: 12) {
                        ForEach(dayTxs) { t in row(t) }
                    }
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 120)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
            .animation(.easeOut(duration: 0.2), value: selected)
        }
        .background(theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        ZStack {
            VStack(spacing: 4) {
                Text("Calendar").font(.system(size: 34, weight: .semibold)).foregroundStyle(theme.foreground)
                Text("Tap a date to view matching transactions.").font(.system(size: 14)).foregroundStyle(theme.mutedForeground)
            }
            .padding(.horizontal, 48)
            .multilineTextAlignment(.center)
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "arrow.left").font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(theme.foreground)
                        .frame(width: 40, height: 40)
                        .background(theme.card, in: .rect(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border))
                }
                .buttonStyle(PressStyle(scale: 0.92))
                .accessibilityLabel("Back")
                Spacer()
            }
        }
    }

    private func calendarCard(_ map: [Date: [Transaction]]) -> some View {
        VStack(spacing: 8) {
            HStack {
                monthButton("chevron.left", -1)
                Spacer()
                Text(Fmt.date(viewMonth, "MMMMyyyy"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.foreground)
                    .contentTransition(.numericText())
                Spacer()
                monthButton("chevron.right", 1)
            }
            .padding(.horizontal, 8)

            let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(weekdaySymbols, id: \.self) { s in
                    Text(s).font(.system(size: 12)).foregroundStyle(theme.mutedForeground).frame(height: 24)
                }
            }
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day { dayCell(day, txs: map[day] ?? []) } else { Color.clear.frame(height: 36) }
                }
            }
            .id(viewMonth)
            .transition(.asymmetric(insertion: .move(edge: direction > 0 ? .trailing : .leading).combined(with: .opacity),
                                    removal: .opacity))
        }
        .padding(16)
        .clipped()
        .background(theme.card, in: .rect(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).stroke(theme.border))
        .shadow(color: Color(hex: 0x0F172A).opacity(theme.isDark ? 0 : 0.14), radius: 18, y: 14)
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in
            guard abs(v.translation.width) > abs(v.translation.height), abs(v.translation.width) > 50 else { return }
            shiftMonth(v.translation.width < 0 ? 1 : -1)
        })
    }

    private func monthButton(_ icon: String, _ delta: Int) -> some View {
        Button { shiftMonth(delta) } label: {
            Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                .foregroundStyle(theme.foreground)
                .frame(width: 32, height: 32)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .accessibilityLabel(delta < 0 ? "Previous month" : "Next month")
    }

    private func dayCell(_ day: Date, txs: [Transaction]) -> some View {
        let isSelected = cal.isDate(day, inSameDayAs: selected)
        let isToday = cal.isDateInToday(day)
        let hasIncome = txs.contains { $0.type == .income }
        let hasExpense = txs.contains { $0.type == .expense }
        return Button { selected = day } label: {
            Text("\(cal.component(.day, from: day))")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isSelected ? theme.primaryForeground : isToday ? theme.primary : theme.foreground)
                .frame(width: 36, height: 36)
                .background {
                    if isSelected {
                        Circle().fill(theme.primary).shadow(color: theme.primary.opacity(0.35), radius: 4, y: 2)
                    } else if isToday {
                        Circle().fill(theme.primary.opacity(0.1))
                    }
                }
                .overlay(alignment: .bottom) {
                    if hasIncome || hasExpense {
                        HStack(spacing: 2) {
                            if hasIncome { Circle().fill(theme.income).frame(width: 6, height: 6) }
                            if hasExpense { Circle().fill(theme.expense).frame(width: 6, height: 6) }
                        }
                        .padding(.bottom, 2)
                    }
                }
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .sensoryFeedback(.selection, trigger: isSelected)
    }

    private func selectedHeader(count: Int) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("SELECTED DATE").font(.system(size: 12)).tracking(0.8).foregroundStyle(theme.mutedForeground)
                Text(Fmt.date(selected, "EEEEMMMMdyyyy")).font(.system(size: 18, weight: .semibold)).foregroundStyle(theme.foreground)
            }
            Spacer()
            Text("\(count) transaction\(count == 1 ? "" : "s")")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.primary)
                .contentTransition(.numericText())
        }
    }

    private func row(_ t: Transaction) -> some View {
        let code = store.profile.currency
        let c = t.type == .income ? theme.income : theme.expense
        return HStack(alignment: .top, spacing: 16) {
            HStack(spacing: 12) {
                TxIcon(type: t.type, size: 44, radius: 16)
                VStack(alignment: .leading, spacing: 4) {
                    Text(t.description).font(.system(size: 16, weight: .semibold)).foregroundStyle(theme.foreground)
                    Text(t.category).font(.system(size: 14)).foregroundStyle(theme.mutedForeground)
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(t.type == .income ? "+" : "-")\(Fmt.currency(t.amount, code))")
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(c)
                Text(Fmt.date(t.date, "jmm")).font(.system(size: 12)).foregroundStyle(theme.mutedForeground)
            }
        }
        .padding(16)
        .background(theme.card, in: .rect(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(theme.border))
        .shadow(color: Color(hex: 0x0F172A).opacity(theme.isDark ? 0 : 0.08), radius: 12, y: 10)
    }

    // MARK: Month math

    private var weekdaySymbols: [String] { ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"] }

    /// Days of the visible month, padded with nil so the first lands on its weekday (Sunday-first).
    private var days: [Date?] {
        guard let range = cal.range(of: .day, in: .month, for: viewMonth) else { return [] }
        let lead = cal.component(.weekday, from: viewMonth) - 1
        var out: [Date?] = Array(repeating: nil, count: lead)
        for d in range {
            out.append(cal.date(byAdding: .day, value: d - 1, to: viewMonth))
        }
        return out
    }

    private func shiftMonth(_ delta: Int) {
        direction = delta
        withAnimation(.spring(response: 0.35, dampingFraction: 0.9)) {
            viewMonth = cal.date(byAdding: .month, value: delta, to: viewMonth) ?? viewMonth
        }
    }
}
