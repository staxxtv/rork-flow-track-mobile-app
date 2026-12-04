import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Bottom sheet for adding income or an expense. Follows the active theme.
struct AddTransactionSheet: View {
    var onAdded: () -> Void

    @Environment(AppStore.self) private var store
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var type: TransactionType = .income
    @State private var amount = ""
    @State private var category = ""
    @State private var description = ""
    @State private var recurring: RecurringInterval?
    @State private var customOpen = false
    @State private var customDraft = ""
    @State private var receipt: PendingReceipt?
    @State private var showReceiptChoice = false
    @State private var showPhotos = false
    @State private var showFiles = false
    @State private var photoItem: PhotosPickerItem?
    @State private var saving = false
    @FocusState private var focus: Field?

    private enum Field { case amount, description, custom }

    struct PendingReceipt {
        let data: Data
        let name: String
        let isPDF: Bool
    }

    private var cats: [String] {
        Categories.base(type).filter { $0 != "Other" } + store.customCategories(type)
    }

    private var canSubmit: Bool {
        !amount.isEmpty && !category.isEmpty && !saving
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Capsule().fill(theme.border).frame(width: 40, height: 4)
                        .frame(maxWidth: .infinity)
                    header
                    typeToggle
                    amountField
                    categoryField
                    descriptionField
                    receiptField
                    if type == .income {
                        recurringField
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    submitButton
                }
                .padding(24)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: type)
            }
            .scrollDismissesKeyboard(.interactively)

            if customOpen { customModal }

            ToastOverlay(center: toasts)
        }
        .animation(.easeOut(duration: 0.2), value: customOpen)
        .confirmationDialog("Add receipt", isPresented: $showReceiptChoice, titleVisibility: .hidden) {
            Button("Photo Library") { showPhotos = true }
            Button("Choose File (Image or PDF)") { showFiles = true }
            Button("Cancel", role: .cancel) {}
        }
        .photosPicker(isPresented: $showPhotos, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    accept(data: data, name: "photo-\(Fmt.date(.now, "yyyyMMddHHmm")).jpg", isPDF: false)
                }
                photoItem = nil
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.image, .pdf]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let ut = UTType(filenameExtension: url.pathExtension.lowercased())
            let isPDF = ut?.conforms(to: .pdf) ?? false
            let isImage = ut?.conforms(to: .image) ?? false
            guard isPDF || isImage else {
                toasts.error("Please upload an image or PDF file.")
                return
            }
            guard let data = try? Data(contentsOf: url) else {
                toasts.error("Failed to process receipt.")
                return
            }
            accept(data: data, name: url.lastPathComponent, isPDF: isPDF)
        }
    }

    // MARK: Sections

    private var header: some View {
        HStack {
            Text("Add Transaction")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(theme.foreground)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.mutedForeground)
                    .frame(width: 36, height: 36)
                    .background(theme.card, in: Circle())
                    .overlay(Circle().stroke(theme.border))
            }
            .buttonStyle(PressStyle(scale: 0.92))
            .accessibilityLabel("Close")
        }
    }

    private var typeToggle: some View {
        HStack(spacing: 8) {
            ForEach(TransactionType.allCases, id: \.self) { t in
                let active = type == t
                Button {
                    type = t
                    category = ""
                    if t == .expense { recurring = nil }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: t == .income ? "plus" : "minus").font(.system(size: 14, weight: .semibold))
                        Text(t.label).font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(active ? theme.primaryForeground : theme.mutedForeground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background {
                        if active {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(t == .income ? theme.income : theme.expense)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(4)
        .background(theme.card, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
        .sensoryFeedback(.selection, trigger: type)
    }

    private var amountField: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Amount")
            HStack(spacing: 8) {
                Text("$").font(.system(size: 24, weight: .bold)).foregroundStyle(theme.mutedForeground)
                TextField("", text: $amount, prompt: Text("0").foregroundStyle(theme.mutedForeground.opacity(0.5)))
                    .keyboardType(.decimalPad)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(theme.foreground)
                    .focused($focus, equals: .amount)
                    .onChange(of: amount) { _, v in
                        let filtered = sanitize(v)
                        if filtered != v { amount = filtered }
                    }
            }
            .padding(.horizontal, 16).padding(.vertical, 16)
            .background(theme.card, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(focus == .amount ? theme.primary.opacity(0.6) : theme.border, lineWidth: focus == .amount ? 2 : 1))
            .onTapGesture { focus = .amount }
        }
    }

    private var categoryField: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Category")
            FlowLayout(spacing: 8) {
                ForEach(cats, id: \.self) { c in
                    let active = category == c
                    Button { category = c } label: {
                        Text(c)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(active ? theme.primaryForeground : theme.foreground)
                            .padding(.horizontal, 16).padding(.vertical, 8)
                            .background(active ? theme.primary : theme.card, in: .rect(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(active ? .clear : theme.border))
                    }
                    .buttonStyle(PressStyle(scale: 0.95))
                }
                Button {
                    customDraft = ""
                    customOpen = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                        Text("Other").font(.system(size: 14, weight: .medium))
                    }
                    .foregroundStyle(theme.primary)
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(theme.card, in: .rect(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.primary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                }
                .buttonStyle(PressStyle(scale: 0.95))
            }
            .sensoryFeedback(.selection, trigger: category)
        }
    }

    private var descriptionField: some View {
        VStack(alignment: .leading, spacing: 8) {
            label("Description")
            TextField("", text: $description, prompt: Text("What's this for?").foregroundStyle(theme.mutedForeground.opacity(0.5)))
                .font(.system(size: 16))
                .foregroundStyle(theme.foreground)
                .focused($focus, equals: .description)
                .submitLabel(.done)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(theme.card, in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(focus == .description ? theme.primary.opacity(0.6) : theme.border, lineWidth: focus == .description ? 2 : 1))
        }
    }

    private var receiptField: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "square.and.arrow.up").font(.system(size: 12, weight: .medium))
                Text("Receipt (optional)")
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(theme.mutedForeground)

            if let r = receipt {
                HStack(spacing: 12) {
                    Image(systemName: r.isPDF ? "doc" : "photo")
                        .font(.system(size: 16))
                        .foregroundStyle(theme.primary)
                        .frame(width: 40, height: 40)
                        .background(theme.primary.opacity(0.1), in: .rect(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.name).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.foreground).lineLimit(1).truncationMode(.middle)
                        Text("\(Int((Double(r.data.count) / 1024).rounded())) KB").font(.system(size: 12)).foregroundStyle(theme.mutedForeground)
                    }
                    Spacer(minLength: 0)
                    Button { receipt = nil } label: {
                        Image(systemName: "xmark").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(theme.mutedForeground)
                            .frame(width: 30, height: 30)
                    }
                    .accessibilityLabel("Remove receipt")
                }
                .padding(12)
                .background(theme.card, in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
                .transition(.opacity)
            } else {
                Button { showReceiptChoice = true } label: {
                    VStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up").font(.system(size: 18)).foregroundStyle(theme.mutedForeground)
                        Text("Tap to upload image or PDF").font(.system(size: 14, weight: .medium)).foregroundStyle(theme.mutedForeground)
                        Text("Max 10MB").font(.system(size: 12)).foregroundStyle(theme.mutedForeground.opacity(0.6))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(theme.card, in: .rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
                }
                .buttonStyle(PressStyle(scale: 0.98))
            }
        }
        .animation(.easeOut(duration: 0.2), value: receipt == nil)
    }

    private var recurringField: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 12, weight: .medium))
                Text("Recurring")
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(theme.mutedForeground)
            HStack(spacing: 8) {
                ForEach([nil, RecurringInterval.weekly, .monthly], id: \.self) { r in
                    let active = recurring == r
                    Button { recurring = r } label: {
                        Text(r?.label ?? "One-time")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(active ? theme.primaryForeground : theme.foreground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(active ? theme.primary : theme.card, in: .rect(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(active ? .clear : theme.border))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    private var submitButton: some View {
        Button(action: submit) {
            Text(saving ? "Saving…" : "Add \(type.label)")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(theme.primaryForeground)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(theme.primary, in: .rect(cornerRadius: 16))
                .opacity(canSubmit ? 1 : 0.4)
        }
        .buttonStyle(PressStyle())
        .disabled(!canSubmit)
        .animation(.easeOut(duration: 0.2), value: canSubmit)
    }

    // MARK: Custom category modal

    private var customModal: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
                .onTapGesture(perform: closeCustom)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "tag").font(.system(size: 18, weight: .medium))
                        .foregroundStyle(theme.primary)
                        .frame(width: 40, height: 40)
                        .background(theme.primary.opacity(0.1), in: .rect(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Custom category").font(.system(size: 18, weight: .semibold)).foregroundStyle(theme.foreground)
                        Text("For \(type == .income ? "income" : "expenses") — saved for next time")
                            .font(.system(size: 14)).foregroundStyle(theme.mutedForeground)
                    }
                    Spacer(minLength: 0)
                    Button(action: closeCustom) {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.mutedForeground)
                            .frame(width: 32, height: 32)
                    }
                    .accessibilityLabel("Close")
                }
                .padding(.bottom, 16)
                Text("Category name").font(.system(size: 14, weight: .medium)).foregroundStyle(theme.mutedForeground).padding(.bottom, 8)
                TextField("", text: $customDraft, prompt: Text("e.g. Side gig, Rent, Subscriptions").foregroundStyle(theme.mutedForeground.opacity(0.5)))
                    .font(.system(size: 16))
                    .foregroundStyle(theme.foreground)
                    .focused($focus, equals: .custom)
                    .submitLabel(.done)
                    .onSubmit(submitCustom)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(theme.background, in: .rect(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(focus == .custom ? theme.primary.opacity(0.5) : theme.border, lineWidth: focus == .custom ? 2 : 1))
                HStack(spacing: 8) {
                    Button(action: closeCustom) {
                        Text("Cancel").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.foreground)
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(theme.background, in: .rect(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border))
                    }
                    .buttonStyle(PressStyle())
                    Button(action: submitCustom) {
                        Text("Add category").font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.primaryForeground)
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(theme.primary, in: .rect(cornerRadius: 12))
                    }
                    .buttonStyle(PressStyle())
                }
                .padding(.top, 20)
            }
            .padding(20)
            .frame(maxWidth: 352)
            .background(theme.card, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
            .shadow(color: .black.opacity(theme.isDark ? 0.5 : 0.35), radius: 24, y: 12)
            .padding(20)
            .transition(.scale(scale: 0.96).combined(with: .opacity))
            .onAppear { focus = .custom }
        }
        .transition(.opacity)
        .zIndex(2)
    }

    // MARK: Helpers

    private func label(_ s: String) -> some View {
        Text(s).font(.system(size: 14, weight: .medium)).foregroundStyle(theme.mutedForeground)
    }

    /// Keeps only digits and a single decimal point (max two decimals), like a number input.
    private func sanitize(_ v: String) -> String {
        var out = ""
        var seenDot = false
        var decimals = 0
        for ch in v {
            if ch.isASCII && ch.isNumber {
                if seenDot { if decimals >= 2 { continue }; decimals += 1 }
                out.append(ch)
            } else if (ch == "." || ch == ",") && !seenDot {
                seenDot = true
                out.append(".")
            }
        }
        return out
    }

    private func accept(data: Data, name: String, isPDF: Bool) {
        guard data.count <= 10 * 1024 * 1024 else {
            toasts.error("File must be under 10MB.")
            return
        }
        receipt = PendingReceipt(data: data, name: name, isPDF: isPDF)
    }

    private func closeCustom() {
        customOpen = false
        customDraft = ""
        if focus == .custom { focus = nil }
    }

    private func submitCustom() {
        let next = customDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !next.isEmpty else {
            toasts.error("Enter a category name.")
            return
        }
        let all = Categories.base(type) + store.customCategories(type)
        if let existing = all.first(where: { $0.lowercased() == next.lowercased() }) {
            toasts.info("That category already exists.")
            category = existing
            closeCustom()
            return
        }
        store.addCustomCategory(type, next)
        category = next
        toasts.success("Added \"\(next)\"")
        closeCustom()
    }

    private func submit() {
        guard let num = Money.parse(amount), num.cents > 0, !category.isEmpty else { return }
        saving = true
        var savedReceipt: Receipt?
        if let r = receipt {
            savedReceipt = store.saveReceipt(data: r.data, originalName: r.name, isPDF: r.isPDF)
            if savedReceipt == nil { toasts.error("Failed to process receipt.") }
        }
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let t = Transaction(
            id: UUID().uuidString,
            amount: num,
            category: category,
            description: trimmed.isEmpty ? category : trimmed,
            type: type,
            date: .now,
            recurring: type == .income ? recurring : nil,
            receipt: savedReceipt
        )
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { store.add(t) }
        toasts.success("\(type.label) added!", "\(category) — $\(Self.plainNumber(num))")
        saving = false
        onAdded()
        dismiss()
    }

    /// Mirrors JS `num.toLocaleString()` in en-US (grouping, up to 3 decimals).
    static func plainNumber(_ m: Money) -> String {
        let f = NumberFormatter()
        f.locale = Fmt.enUS
        f.numberStyle = .decimal
        f.maximumFractionDigits = 3
        return f.string(from: NSDecimalNumber(decimal: m.decimal)) ?? m.plainString
    }
}
