import SwiftUI
import UniformTypeIdentifiers

struct TransactionsView: View {
    @Environment(AppStore.self) private var store
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.theme) private var theme
    @State private var selected: Transaction?
    @State private var showImporter = false
    @State private var exportFile: ExportFile?
    @State private var deletedCount = 0

    private struct Group: Identifiable {
        let id: String
        let items: [Transaction]
    }

    private var groups: [Group] {
        var out: [Group] = []
        for t in store.transactions.sorted(by: { $0.date > $1.date }) {
            let key = Fmt.date(t.date, "EEEMMMd")
            if let i = out.firstIndex(where: { $0.id == key }) {
                out[i] = Group(id: key, items: out[i].items + [t])
            } else {
                out.append(Group(id: key, items: [t]))
            }
        }
        return out
    }

    var body: some View {
        let code = store.profile.currency
        List {
            header
                .listRowInsets(EdgeInsets(top: 16, leading: 20, bottom: 0, trailing: 20))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

            if groups.isEmpty {
                VStack(spacing: 4) {
                    Image(systemName: "wallet.bifold").font(.system(size: 36)).padding(.bottom, 8)
                    Text("No transactions yet").font(.system(size: 16))
                    Text("Tap + to add your first one").font(.system(size: 12))
                }
                .foregroundStyle(theme.mutedForeground)
                .frame(maxWidth: .infinity)
                .padding(40)
                .background(theme.card, in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .transition(.opacity)
            } else {
                ForEach(groups) { g in
                    Section {
                        ForEach(g.items) { t in
                            row(t, code: code)
                                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) { delete(t) } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    .tint(theme.expense)
                                }
                        }
                    } header: {
                        Text(g.id.uppercased())
                            .font(.system(size: 12, weight: .semibold))
                            .tracking(1)
                            .foregroundStyle(theme.mutedForeground)
                            .padding(.leading, 4)
                            .padding(.top, 12)
                            .padding(.bottom, 2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                    }
                }
            }
            Color.clear.frame(height: 40)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .listSectionSpacing(0)
        .background(theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: store.transactions)
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.commaSeparatedText, .plainText, .text, .data]) { result in
            handleImport(result)
        }
        .sheet(item: $selected) { t in
            TransactionDetailSheet(transaction: t) { action in
                switch action {
                case .deleted:
                    deletedCount += 1
                    toasts.show("Transaction deleted")
                    selected = nil
                case .updated(let nt):
                    toasts.success("Transaction updated")
                    selected = nt
                }
            }
            .environment(\.theme, theme)
            .presentationDetents([.large])
            .presentationCornerRadius(24)
        }
        .sheet(item: $exportFile) { f in
            ShareSheet(items: [f.url])
                .presentationDetents([.medium, .large])
                .ignoresSafeArea()
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: deletedCount)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Transactions")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(theme.foreground)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text("\(store.transactions.count) total entries")
                        .font(.system(size: 14))
                        .foregroundStyle(theme.mutedForeground)
                        .contentTransition(.numericText())
                }
                Spacer(minLength: 0)
                Menu {
                    Button { showImporter = true } label: { Label("Import CSV", systemImage: "square.and.arrow.down") }
                    Button(action: exportCSV) { Label("Export CSV", systemImage: "square.and.arrow.up") }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.badge.arrow.up").font(.system(size: 15))
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(theme.mutedForeground)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(theme.card, in: .rect(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border))
                    .shadow(color: .black.opacity(0.04), radius: 2, y: 1)
                }
                .accessibilityLabel("Import or export CSV")
            }
            .padding(.bottom, 24)

            (Text("Sample CSV").foregroundStyle(theme.primary).fontWeight(.medium)
             + Text(" · Header: date, amount, type (income or expense), category; optional description, recurring (weekly/monthly).").foregroundStyle(theme.mutedForeground))
                .font(.system(size: 11))
                .lineSpacing(3)
                .onTapGesture(perform: shareSample)
                .padding(.bottom, 8)
        }
    }

    private func row(_ t: Transaction, code: String) -> some View {
        Button { selected = t } label: {
            HStack(spacing: 12) {
                TxIcon(type: t.type)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.description).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.foreground).lineLimit(1)
                    HStack(spacing: 8) {
                        Text(t.category).font(.system(size: 12)).foregroundStyle(theme.mutedForeground)
                        if let r = t.recurring {
                            HStack(spacing: 2) {
                                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 7, weight: .bold))
                                Text(r.rawValue).font(.system(size: 10, weight: .medium))
                            }
                            .foregroundStyle(theme.secondaryForeground)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(theme.secondary, in: .rect(cornerRadius: 6))
                        }
                    }
                }
                Spacer(minLength: 8)
                Text("\(t.type == .income ? "+" : "-")\(Fmt.currency(t.amount, code))")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(t.type == .income ? theme.income : theme.expense)
                    .lineLimit(1)
            }
            .padding(16)
            .cardStyle(theme, radius: 16)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.98))
    }

    // MARK: Actions

    private func delete(_ t: Transaction) {
        withAnimation { store.delete(id: t.id) }
        deletedCount += 1
        toasts.show("Transaction deleted")
    }

    private func handleImport(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else {
            if case .failure = result { toasts.error("Could not read file.") }
            return
        }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            toasts.error("Could not read file.")
            return
        }
        let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
        let parsed = CSV.parse(text)
        if parsed.imported.isEmpty {
            toasts.error("Could not import CSV",
                         parsed.skipped.first?.reason ?? "Use a header row: date, amount, type, category, description, recurring.",
                         duration: 6)
            return
        }
        withAnimation { store.importTransactions(parsed.imported) }
        let n = parsed.imported.count
        toasts.success("Imported \(n) transaction\(n == 1 ? "" : "s")",
                       parsed.skipped.isEmpty ? nil : "\(parsed.skipped.count) row(s) skipped.",
                       duration: parsed.skipped.isEmpty ? 3 : 5)
    }

    private func exportCSV() {
        guard !store.transactions.isEmpty else {
            toasts.error("No transactions to export")
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("transactions.csv")
        do {
            try CSV.export(store.transactions).write(to: url, atomically: true, encoding: .utf8)
            exportFile = ExportFile(url: url)
            toasts.success("Transactions exported to CSV")
        } catch {
            toasts.error("Could not export CSV")
        }
    }

    private func shareSample() {
        guard let src = Bundle.main.url(forResource: "import-template", withExtension: "csv") else { return }
        exportFile = ExportFile(url: src)
    }
}

struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
