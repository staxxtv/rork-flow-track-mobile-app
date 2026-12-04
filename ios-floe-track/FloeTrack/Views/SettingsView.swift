import SwiftUI
import PhotosUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.theme) private var theme

    @State private var nameDraft = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var showThemes = false
    @State private var confirmReset = false
    @State private var appeared = false
    @FocusState private var nameFocused: Bool

    private var initials: String {
        let name = store.profile.displayName.isEmpty ? "?" : store.profile.displayName
        return Fmt.initials(name)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Settings").font(.system(size: 30, weight: .bold)).tracking(-0.5).foregroundStyle(theme.foreground)
                    Text("Manage your profile & preferences").font(.system(size: 14)).foregroundStyle(theme.mutedForeground)
                }
                .padding(.bottom, 32)

                section(icon: "person", label: "PROFILE", delay: 0) { profileCard }
                    .padding(.bottom, 24)
                section(icon: "paintpalette", label: "APPEARANCE", delay: 0.05) { appearanceRow }
                    .padding(.bottom, 24)
                section(icon: "info.circle", label: "APP", delay: 0.1) {
                    VStack(spacing: 8) {
                        resetRow
                        versionRow
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 120)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            nameDraft = store.profile.displayName
            appeared = true
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                defer { photoItem = nil }
                guard let data = try? await item.loadTransferable(type: Data.self) else {
                    toasts.error("Could not read the selected image.")
                    return
                }
                guard let choice = store.storeAvatarImage(data) else {
                    toasts.error("Please select an image file.")
                    return
                }
                withAnimation { store.setAvatar(choice) }
                toasts.success("Profile photo updated")
            }
        }
        .sheet(isPresented: $showThemes) {
            ThemePickerSheet()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(24)
        }
        .confirmationDialog("Reset All Data", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset All Data", role: .destructive) {
                withAnimation { store.resetAll() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will delete all your transactions and reset your profile. Are you sure?")
        }
    }

    // MARK: Sections

    private func section<Content: View>(icon: String, label: String, delay: Double, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundStyle(theme.primary)
                Text(label).font(.system(size: 12, weight: .semibold)).tracking(0.8).foregroundStyle(theme.mutedForeground)
            }
            .padding(.leading, 4)
            content()
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 14)
        .animation(.easeOut(duration: 0.4).delay(delay), value: appeared)
    }

    private var profileCard: some View {
        HStack(alignment: .top, spacing: 16) {
            PhotosPicker(selection: $photoItem, matching: .images) {
                ZStack {
                    theme.primary.opacity(0.1)
                    AvatarImage(fallback: AnyView(
                        Text(initials).font(.system(size: 20, weight: .bold)).foregroundStyle(theme.primary)
                    ))
                    VStack {
                        Spacer()
                        Image(systemName: "camera.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(.black.opacity(0.45), in: Circle())
                            .padding(4)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .frame(width: 72, height: 72)
                .clipShape(.rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.primary.opacity(0.3), lineWidth: 2))
            }
            .buttonStyle(PressStyle(scale: 0.95))
            .accessibilityLabel("Change profile photo")

            VStack(alignment: .leading, spacing: 0) {
                Text("Your Profile").font(.system(size: 18, weight: .semibold)).foregroundStyle(theme.foreground)
                Text("Tap avatar to change photo").font(.system(size: 12)).foregroundStyle(theme.mutedForeground)
                    .padding(.bottom, 12)
                Text("NAME").font(.system(size: 11, weight: .semibold)).tracking(0.8).foregroundStyle(theme.mutedForeground)
                    .padding(.bottom, 4)
                HStack(spacing: 8) {
                    TextField("", text: $nameDraft, prompt: Text("Enter your name").foregroundStyle(theme.mutedForeground))
                        .font(.system(size: 14))
                        .foregroundStyle(theme.foreground)
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onSubmit(saveName)
                        .textContentType(.name)
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(theme.secondary, in: .rect(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(nameFocused ? theme.primary.opacity(0.4) : theme.border, lineWidth: nameFocused ? 2 : 1))
                    Button(action: saveName) {
                        Text("Save").font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(theme.primaryForeground)
                            .padding(.horizontal, 16)
                            .frame(maxHeight: .infinity)
                            .background(theme.primary, in: .rect(cornerRadius: 12))
                            .shadow(color: theme.primary.opacity(0.2), radius: 6, y: 3)
                    }
                    .buttonStyle(PressStyle())
                }
                .fixedSize(horizontal: false, vertical: true)

                if store.profile.avatar != .none {
                    Button {
                        withAnimation { store.setAvatar(.none) }
                        toasts.success("Photo removed")
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "trash").font(.system(size: 11, weight: .medium))
                            Text("Remove photo").font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(theme.destructive)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(theme.destructive.opacity(0.1), in: .rect(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.destructive.opacity(0.3)))
                    }
                    .buttonStyle(PressStyle())
                    .padding(.top, 12)
                    .transition(.opacity)
                }
            }
        }
        .padding(20)
        .background(theme.card, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
        .shadow(color: .black.opacity(theme.isDark ? 0 : 0.04), radius: 2, y: 1)
    }

    private var appearanceRow: some View {
        Button { showThemes = true } label: {
            HStack {
                HStack(spacing: 12) {
                    Image(systemName: "paintpalette").font(.system(size: 18)).foregroundStyle(theme.primary)
                        .frame(width: 40, height: 40)
                        .background(theme.primary.opacity(0.1), in: .rect(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Theme").font(.system(size: 14, weight: .medium)).foregroundStyle(theme.foreground)
                        Text(theme.name).font(.system(size: 12)).foregroundStyle(theme.mutedForeground)
                    }
                }
                Spacer()
                Circle().fill(theme.previewAccent).frame(width: 20, height: 20)
                    .overlay(Circle().stroke(theme.border, lineWidth: 2))
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.mutedForeground)
            }
            .padding(16)
            .background(theme.card, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.98))
    }

    private var resetRow: some View {
        Button { confirmReset = true } label: {
            HStack {
                HStack(spacing: 12) {
                    Image(systemName: "trash").font(.system(size: 16))
                    Text("Reset All Data").font(.system(size: 14, weight: .medium))
                }
                .foregroundStyle(theme.destructive)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(theme.destructive.opacity(0.4))
            }
            .padding(16)
            .background(theme.destructive.opacity(0.1), in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.destructive.opacity(0.3)))
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.98))
    }

    private var versionRow: some View {
        HStack {
            HStack(spacing: 12) {
                Image(systemName: "info.circle").font(.system(size: 16)).foregroundStyle(theme.mutedForeground)
                Text("Version").font(.system(size: 14, weight: .medium)).foregroundStyle(theme.foreground)
            }
            Spacer()
            Text("1.0.0").font(.system(size: 14, design: .monospaced)).foregroundStyle(theme.mutedForeground)
        }
        .padding(16)
        .background(theme.card, in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(theme.border))
    }

    private func saveName() {
        let next = nameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !next.isEmpty else {
            toasts.error("Name cannot be empty.")
            return
        }
        store.setDisplayName(next)
        nameDraft = next
        nameFocused = false
        toasts.success("Profile name updated")
    }
}

// MARK: - Theme picker

private struct ThemePickerSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Namespace private var checkNS

    var body: some View {
        let current = store.theme
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Choose Theme").font(.system(size: 18, weight: .bold)).foregroundStyle(current.foreground)
                Spacer()
                Button("Done") { dismiss() }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(current.primary)
            }
            .padding(.top, 24)
            Text("Tap a theme to preview it instantly").font(.system(size: 12)).foregroundStyle(current.mutedForeground)
                .padding(.top, 4).padding(.bottom, 12)
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(AppTheme.all) { t in
                        ThemeTile(t: t, active: t.id == current.id, accent: current.primary, ns: checkNS) {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { store.setTheme(t.id) }
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 20)
        .background(current.background.ignoresSafeArea())
        .preferredColorScheme(current.isDark ? .dark : .light)
        .sensoryFeedback(.selection, trigger: current.id)
        .animation(.easeInOut(duration: 0.3), value: current.id)
    }
}

private struct ThemeTile: View {
    let t: AppTheme
    let active: Bool
    let accent: Color
    let ns: Namespace.ID
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    Circle().fill(t.previewAccent).frame(width: 16, height: 16)
                    Capsule().fill(t.previewText.opacity(0.2)).frame(height: 6)
                }
                HStack(spacing: 4) {
                    miniCard.frame(height: 24)
                    miniCard.frame(height: 24)
                }
                miniCard.frame(height: 32)
                    .overlay {
                        HStack(alignment: .bottom, spacing: 2) {
                            ForEach(Array([0.4, 0.65, 0.5, 0.8, 0.6].enumerated()), id: \.offset) { i, h in
                                GeometryReader { g in
                                    VStack { Spacer(minLength: 0)
                                        RoundedRectangle(cornerRadius: 2)
                                            .fill(t.previewAccent.opacity(0.6 + Double(i) * 0.08))
                                            .frame(height: g.size.height * h)
                                    }
                                }
                            }
                        }
                        .padding(6)
                    }
                Text(t.name).font(.system(size: 10, weight: .semibold)).foregroundStyle(t.previewText)
                    .padding(.top, 2)
            }
            .padding(12)
            .background(t.previewBg, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(active ? accent : Color.gray.opacity(0.25), lineWidth: 2))
            .shadow(color: active ? accent.opacity(0.4) : .clear, radius: 10)
            .overlay(alignment: .topTrailing) {
                if active {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(accent, in: Circle())
                        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                        .offset(x: 6, y: -6)
                        .matchedGeometryEffect(id: "check", in: ns)
                }
            }
        }
        .buttonStyle(PressStyle(scale: 0.96))
        .accessibilityLabel("\(t.name) theme")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var miniCard: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(t.previewCard)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.previewText.opacity(0.08)))
            .frame(maxWidth: .infinity)
    }
}
