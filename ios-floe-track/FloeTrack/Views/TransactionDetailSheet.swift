import SwiftUI
import QuickLook

enum DetailAction {
    case deleted
    case updated(Transaction)
}

/// Transaction detail with inline editing, receipt preview and delete. White sheet, as in the source.
struct TransactionDetailSheet: View {
    let transaction: Transaction
    var onAction: (DetailAction) -> Void

    @Environment(AppStore.self) private var store
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.dismiss) private var dismiss

    @State private var editing = false
    @State private var description = ""
    @State private var amount = ""
    @State private var category = ""
    @State private var type: TransactionType = .expense
    @State private var date = Date()
    @State private var recurring: RecurringInterval?
    @State private var previewURL: URL?
    @State private var invalidTrigger = 0

    init(transaction: Transaction, onAction: @escaping (DetailAction) -> Void) {
        self.transaction = transaction
        self.onAction = onAction
        _description = State(initialValue: transaction.description)
        _amount = State(initialValue: transaction.amount.plainString)
        _category = State(initialValue: transaction.category)
        _type = State(initialValue: transaction.type)
        _date = State(initialValue: transaction.date)
        _recurring = State(initialValue: transaction.recurring)
    }

    private var t: Transaction { transaction }
    private var isIncome: Bool { editing ? type == .income : t.type == .income }
    private var code: String { store.profile.currency }
    private var allCategories: [String] {
        let tp = editing ? type : t.type
        return Categories.base(tp) + store.customCategories(tp)
    }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    Capsule().fill(Color(hex: 0xD1D5DB)).frame(width: 40, height: 4).padding(.bottom, 20)
                    header.padding(.bottom, 24)
                    VStack(spacing: 12) {
                        if editing { editRows.transition(.opacity) } else { detailRows.transition(.opacity) }
                    }
                    .padding(.bottom, 32)
                    actions
                }
                .padding(24)
                .padding(.bottom, 24)
                .animation(.easeInOut(duration: 0.2), value: editing)
            }
            .scrollDismissesKeyboard(.interactively)
            ToastOverlay(center: toasts)
        }
        .environment(\.colorScheme, .light)
        .quickLookPreview($previewURL)
        .sensoryFeedback(.error, trigger: invalidTrigger)
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top) {
            HStack(spacing: 12) {
                Image(systemName: isIncome ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(isIncome ? Brand.incomeInk : Brand.expenseInk)
                    .frame(width: 48, height: 48)
                    .background(isIncome ? Brand.incomeSoft : Brand.expenseSoft, in: .rect(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    if editing {
                        TextField("Description", text: $description)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Brand.ink)
                            .padding(.horizontal, 10).frame(height: 34)
                            .background(.white, in: .rect(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Brand.fieldBorder))
                    } else {
                        Text(t.description).font(.system(size: 18, weight: .bold)).foregroundStyle(Brand.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(isIncome ? "+" : "-")\(Fmt.currency(t.amount, code))")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(isIncome ? Brand.incomeBtn : Brand.expenseBtn)
                    }
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 4) {
                if editing {
                    iconButton("checkmark", color: Brand.incomeInk, label: "Save", action: save)
                } else {
                    iconButton("pencil", color: Brand.muted, label: "Edit") { editing = true }
                }
                iconButton("xmark", color: Brand.muted, label: "Close") { dismiss() }
            }
        }
    }

    private func iconButton(_ name: String, color: Color, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).font(.system(size: 16, weight: .semibold)).foregroundStyle(color)
                .frame(width: 38, height: 38)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.9))
        .accessibilityLabel(label)
    }

    // MARK: View mode

    @ViewBuilder private var detailRows: some View {
        DetailRow(icon: "tag", label: "Category", value: t.category)
        DetailRow(icon: t.type == .income ? "chart.line.uptrend.xyaxis" : "chart.line.downtrend.xyaxis", label: "Type", value: t.type.label)
        DetailRow(icon: "dollarsign", label: "Amount", value: Fmt.currency(t.amount, code))
        DetailRow(icon: "calendar", label: "Date", value: Fmt.date(t.date, "EEEEMMMMdyyyy"))
        if !t.description.isEmpty {
            DetailRow(icon: "doc.text", label: "Description", value: t.description)
        }
        if let r = t.recurring {
            DetailRow(icon: "arrow.triangle.2.circlepath", label: "Recurring", value: r.label)
        }
        if let r = t.receipt {
            receiptBox(r)
        }
    }

    private func receiptBox(_ r: Receipt) -> some View {
        let url = store.receiptURL(r)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "receipt").font(.system(size: 14)).foregroundStyle(Brand.muted)
                Text("RECEIPT").font(.system(size: 12, weight: .semibold)).tracking(0.8).foregroundStyle(Color(hex: 0x8A93A0))
                Spacer()
                Button { previewURL = url } label: {
                    HStack(spacing: 4) {
                        Text("Open")
                        Image(systemName: "arrow.up.right.square").font(.system(size: 11))
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Brand.teal)
                }
            }
            if !r.isPDF, let img = UIImage(contentsOfFile: url.path) {
                Button { previewURL = url } label: {
                    Color.clear
                        .frame(height: 192)
                        .frame(maxWidth: .infinity)
                        .overlay(Image(uiImage: img).resizable().scaledToFill())
                        .clipShape(.rect(cornerRadius: 8))
                }
                .buttonStyle(PressStyle(scale: 0.98))
            } else {
                Button { previewURL = url } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.text").font(.system(size: 15))
                        Text(r.isPDF ? "View PDF Receipt" : r.originalName)
                    }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Brand.teal)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Brand.bg, in: .rect(cornerRadius: 12))
    }

    // MARK: Edit mode

    @ViewBuilder private var editRows: some View {
        EditRow(icon: "dollarsign", label: "Amount") {
            TextField("0", text: $amount)
                .keyboardType(.decimalPad)
                .font(.system(size: 14))
                .foregroundStyle(Brand.ink)
                .padding(.horizontal, 10).frame(height: 34)
                .background(.white, in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Brand.fieldBorder))
        }
        EditRow(icon: "chart.line.uptrend.xyaxis", label: "Type") {
            HStack(spacing: 8) {
                ForEach(TransactionType.allCases, id: \.self) { tp in
                    let active = type == tp
                    Button {
                        type = tp
                        category = Categories.base(tp)[0]
                    } label: {
                        Text(tp.label).font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(active ? (tp == .income ? Brand.incomeInk : Brand.expenseInk) : Brand.muted)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(active ? (tp == .income ? Brand.incomeSoft : Brand.expenseSoft) : Brand.bg, in: .rect(cornerRadius: 8))
                    }
                    .buttonStyle(PressStyle(scale: 0.95))
                }
            }
        }
        EditRow(icon: "tag", label: "Category") {
            FlowLayout(spacing: 6) {
                ForEach(allCategories, id: \.self) { c in
                    let active = category == c
                    Button { category = c } label: {
                        Text(c).font(.system(size: 12, weight: .medium))
                            .foregroundStyle(active ? .white : Color(hex: 0x5F6B78))
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(active ? Brand.teal : Brand.bg, in: .rect(cornerRadius: 8))
                    }
                    .buttonStyle(PressStyle(scale: 0.95))
                }
            }
        }
        EditRow(icon: "calendar", label: "Date") {
            DatePicker("Date", selection: $date, displayedComponents: .date)
                .labelsHidden()
                .tint(Brand.teal)
        }
        EditRow(icon: "arrow.triangle.2.circlepath", label: "Recurring") {
            HStack(spacing: 8) {
                ForEach([nil, RecurringInterval.weekly, .monthly], id: \.self) { r in
                    let active = recurring == r
                    Button { recurring = r } label: {
                        Text(r?.label ?? "None").font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(active ? .white : Brand.muted)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(active ? Brand.teal : Brand.bg, in: .rect(cornerRadius: 8))
                    }
                    .buttonStyle(PressStyle(scale: 0.95))
                }
            }
        }
    }

    // MARK: Actions

    private var actions: some View {
        VStack(spacing: 8) {
            if editing {
                Button(action: save) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold))
                        Text("Save Changes")
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Brand.teal, in: .rect(cornerRadius: 12))
                }
                .buttonStyle(PressStyle())
            }
            Button {
                withAnimation { store.delete(id: t.id) }
                onAction(.deleted)
                dismiss()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "trash").font(.system(size: 14, weight: .semibold))
                    Text("Delete Transaction")
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(hex: 0xEF4444))
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(Color(hex: 0xFEF2F2), in: .rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xFECACA)))
            }
            .buttonStyle(PressStyle())
        }
    }

    private func save() {
        guard let m = Money.parse(amount), m.cents > 0 else {
            invalidTrigger += 1
            return
        }
        // Keep the original time of day when only the calendar day changes.
        let cal = Calendar.current
        var finalDate = date
        if !cal.isDate(date, inSameDayAs: t.date) {
            let time = cal.dateComponents([.hour, .minute, .second], from: t.date)
            finalDate = cal.date(bySettingHour: time.hour ?? 12, minute: time.minute ?? 0, second: time.second ?? 0, of: date) ?? date
        }
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        var updated = t
        updated.description = trimmed.isEmpty ? category : trimmed
        updated.amount = m
        updated.category = category
        updated.type = type
        updated.date = finalDate
        updated.recurring = recurring
        store.update(updated)
        editing = false
        onAction(.updated(updated))
    }
}

private struct DetailRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 14)).foregroundStyle(Brand.muted).frame(width: 18)
            Text(label.uppercased())
                .font(.system(size: 12, weight: .semibold)).tracking(0.8)
                .foregroundStyle(Color(hex: 0x8A93A0))
                .frame(width: 96, alignment: .leading)
            Text(value).font(.system(size: 14, weight: .medium)).foregroundStyle(Brand.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Brand.bg, in: .rect(cornerRadius: 12))
    }
}

private struct EditRow<Content: View>: View {
    let icon: String
    let label: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 12)).foregroundStyle(Brand.muted)
                Text(label.uppercased()).font(.system(size: 12, weight: .semibold)).tracking(0.8).foregroundStyle(Color(hex: 0x8A93A0))
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Brand.bg, in: .rect(cornerRadius: 12))
    }
}
