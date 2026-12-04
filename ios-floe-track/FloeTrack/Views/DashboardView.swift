import SwiftUI

struct DashboardView: View {
    @Environment(AppStore.self) private var store
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.theme) private var theme
    @State private var appeared = false
    @State private var showCalendar = false

    var body: some View {
        let now = Date.now
        let cal = Calendar.current
        let y = cal.component(.year, from: now), m = cal.component(.month, from: now)
        let thisMonth = Finance.monthTransactions(store.transactions, year: y, month: m)
        let lastMonth = Finance.monthTransactions(store.transactions, year: y, month: m - 1)
        let totals = Finance.totals(thisMonth)
        let last = Finance.totals(lastMonth)
        let growth = Finance.growth(current: totals.profit, last: last.profit)
        let recent = Array(thisMonth.sorted { $0.date > $1.date }.prefix(5))

        ScrollView {
            VStack(spacing: 0) {
                header(now: now, totals: totals, growth: growth)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Transactions")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(theme.foreground)
                        Spacer()
                        Button { showCalendar = true } label: {
                            Text("VIEW CALENDAR")
                                .font(.system(size: 12, weight: .semibold))
                                .tracking(1)
                                .foregroundStyle(theme.primary)
                        }
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 10)

                    if recent.isEmpty {
                        VStack(spacing: 4) {
                            Image(systemName: "wallet.bifold")
                                .font(.system(size: 26))
                                .foregroundStyle(theme.mutedForeground)
                                .padding(.bottom, 4)
                            Text("No transactions in this month yet.")
                                .font(.system(size: 14, weight: .medium))
                            Text("Use the + button to add your first one.")
                                .font(.system(size: 12))
                        }
                        .foregroundStyle(theme.mutedForeground)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(24)
                        .background(theme.card, in: .rect(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
                    } else {
                        VStack(spacing: 8) {
                            ForEach(Array(recent.enumerated()), id: \.element.id) { i, t in
                                recentRow(t, now: now)
                                    .opacity(appeared ? 1 : 0)
                                    .offset(x: appeared ? 0 : -12)
                                    .animation(.easeOut(duration: 0.35).delay(0.1 + Double(i) * 0.05), value: appeared)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
            }
            .frame(maxWidth: 512)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 40)
        }
        .background(theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $showCalendar) { CalendarView() }
        .onAppear { withAnimation(.easeOut(duration: 0.4)) { appeared = true } }
    }

    // MARK: Header

    private func header(now: Date, totals: Totals, growth: Int) -> some View {
        let hour = Calendar.current.component(.hour, from: now)
        let greeting = hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening"
        let trimmed = store.profile.displayName.trimmingCharacters(in: .whitespaces)
        let firstName = trimmed.isEmpty ? "FlowTrack User" : trimmed
        let initials = Fmt.initials(firstName)
        let fg = theme.primaryForeground
        let code = store.profile.currency

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(greeting),").font(.system(size: 12)).foregroundStyle(fg.opacity(0.85))
                    Text(firstName).font(.system(size: 20, weight: .semibold)).foregroundStyle(fg).lineLimit(1)
                }
                Spacer(minLength: 0)
                AvatarImage(fallback: AnyView(
                    Text(initials.isEmpty ? "U" : initials)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(fg)
                ))
                .frame(width: 36, height: 36)
                .background(.white.opacity(0.2))
                .clipShape(.circle)
                .overlay(Circle().stroke(.white.opacity(0.35)))
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Total Balance").font(.system(size: 12, weight: .medium)).foregroundStyle(fg.opacity(0.9))
                        Text(Fmt.date(now, "MMMMyyyy")).font(.system(size: 11)).foregroundStyle(fg.opacity(0.75))
                    }
                    Spacer()
                    Menu {
                        Section("Currency") {
                            ForEach(supportedCurrencies, id: \.self) { c in
                                Button {
                                    store.setCurrency(c)
                                    toasts.success("Currency set to \(c)")
                                } label: {
                                    if code == c { Label(c, systemImage: "checkmark") } else { Text(c) }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(fg.opacity(0.9))
                            .frame(width: 32, height: 28)
                            .contentShape(.rect)
                    }
                    .accessibilityLabel("Currency")
                }
                .padding(.bottom, 6)

                Text(Fmt.currency(totals.profit, code))
                    .font(.system(size: 27, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(fg)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Rectangle().fill(.white.opacity(0.15)).frame(height: 1).padding(.top, 16)

                HStack(alignment: .top, spacing: 8) {
                    stat("Income", "chart.line.uptrend.xyaxis", totals.income, code)
                    stat("Expenses", "chart.line.downtrend.xyaxis", totals.expenses, code)
                }
                .padding(.top, 12)

                Text(growth == 0 ? "No month-over-month change yet." : "\(abs(growth))% \(growth > 0 ? "up" : "down") compared to last month")
                    .font(.system(size: 11))
                    .foregroundStyle(fg.opacity(0.75))
                    .padding(.top, 12)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(theme.primary.opacity(0.7), in: .rect(cornerRadius: 18))
            .background(.black.opacity(0.05), in: .rect(cornerRadius: 18))
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 20)
        .background {
            // Extends far above the header so the colour continues under the status bar and on pull-down.
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [theme.primary, theme.primary.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing)
                GeometryReader { g in
                    Circle().fill(.white.opacity(0.1)).frame(width: 224, height: 224)
                        .position(x: g.size.width - 48, y: 400 + 32)
                    Circle().fill(.white.opacity(0.1)).frame(width: 96, height: 96).blur(radius: 4)
                        .position(x: 128, y: 400 + 40)
                }
            }
            .background(theme.background)
            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22))
            .padding(.top, -400)
            .shadow(color: theme.primary.opacity(0.35), radius: 16, y: 14)
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : -14)
    }

    private func stat(_ label: String, _ icon: String, _ value: Money, _ code: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 10, weight: .semibold))
                Text(label).font(.system(size: 12))
            }
            .foregroundStyle(theme.primaryForeground.opacity(0.85))
            Text(Fmt.currency(value, code))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.primaryForeground)
                .lineLimit(1).minimumScaleFactor(0.6)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func recentRow(_ t: Transaction, now: Date) -> some View {
        let c = t.type == .income ? theme.income : theme.expense
        return HStack(spacing: 10) {
            TxIcon(type: t.type, size: 36, radius: 8, iconSize: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(t.description).font(.system(size: 15, weight: .medium)).foregroundStyle(theme.foreground).lineLimit(1)
                Text(Fmt.relativeDay(t.date, now: now)).font(.system(size: 12)).foregroundStyle(theme.mutedForeground)
            }
            Spacer(minLength: 8)
            Text("\(t.type == .income ? "+" : "-") \(Fmt.currency(t.amount, store.profile.currency))")
                .font(.system(size: 18, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(c)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .cardStyle(theme, radius: 12)
    }
}
