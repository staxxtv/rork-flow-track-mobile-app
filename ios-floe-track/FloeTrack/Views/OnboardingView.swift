import SwiftUI
import PhotosUI

struct OnboardingView: View {
    @Environment(AppStore.self) private var store
    var onAddFirst: () -> Void

    @State private var step = 0
    @State private var forward = true
    @State private var name = ""
    @State private var avatar: AvatarChoice = .none
    @State private var customImage: UIImage?
    @State private var photoItem: PhotosPickerItem?
    @State private var showPicker = false
    @FocusState private var nameFocused: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            Brand.bg.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    dots.padding(.bottom, 32)
                    ZStack {
                        stepView(step)
                            .id(step)
                            .transition(.asymmetric(
                                insertion: .offset(x: forward ? 300 : -300).combined(with: .opacity),
                                removal: .offset(x: forward ? -300 : 300).combined(with: .opacity)))
                    }
                    .frame(maxWidth: 448)
                    .frame(minHeight: 420, alignment: .top)
                    .clipped()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 40)
                .frame(maxWidth: .infinity)
                .containerRelativeFrame(.vertical, alignment: .center) { h, _ in h }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)

            if step > 0 {
                Button(action: goBack) {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color(hex: 0x2B3138))
                        .frame(width: 40, height: 40)
                        .background(.white, in: .rect(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xE6EBF1)))
                }
                .buttonStyle(PressStyle(scale: 0.95))
                .padding(.leading, 16).padding(.top, 8)
                .transition(.opacity)
                .accessibilityLabel("Back")
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: step)
        .photosPicker(isPresented: $showPicker, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let choice = store.storeAvatarImage(data),
                   case .custom(let file) = choice {
                    if case .custom(let old) = avatar { try? FileManager.default.removeItem(at: store.avatarFileURL(old)) }
                    avatar = choice
                    customImage = UIImage(contentsOfFile: store.avatarFileURL(file).path)
                }
                photoItem = nil
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: step)
    }

    // MARK: Navigation

    private func goNext() { forward = true; withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { step += 1 } }
    private func goBack() { forward = false; nameFocused = false; withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { step -= 1 } }

    private func finish(addFirst: Bool) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        store.completeOnboarding(name: n.isEmpty ? "User" : n, avatar: avatar)
        if addFirst { onAddFirst() }
    }

    // MARK: Pieces

    private var dots: some View {
        HStack(spacing: 8) {
            ForEach(0..<5, id: \.self) { i in
                Capsule()
                    .fill(i == step ? Brand.teal : i < step ? Brand.teal.opacity(0.4) : Color(hex: 0xD1D5DB))
                    .frame(width: i == step ? 32 : 8, height: 8)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: step)
    }

    private func primaryButton(_ title: String, icon: String, leading: Bool = false, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if leading { Image(systemName: icon).font(.system(size: 16, weight: .semibold)) }
                Text(title).font(.system(size: 16, weight: .semibold))
                if !leading { Image(systemName: icon).font(.system(size: 16, weight: .semibold)) }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: 280)
            .padding(.vertical, 16)
            .background(LinearGradient(colors: [Brand.teal, Brand.tealDark], startPoint: .leading, endPoint: .trailing), in: .rect(cornerRadius: 16))
            .shadow(color: Color(red: 15/255, green: 130/255, blue: 120/255).opacity(0.35), radius: 14, y: 12)
        }
        .buttonStyle(PressStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
    }

    private func heading(_ t: String) -> some View {
        Text(t).font(.system(size: 24, weight: .bold)).foregroundStyle(Brand.ink).multilineTextAlignment(.center)
    }

    private func sub(_ t: String) -> some View {
        Text(t).font(.system(size: 14)).foregroundStyle(Brand.muted).multilineTextAlignment(.center)
    }

    @ViewBuilder
    private func stepView(_ s: Int) -> some View {
        switch s {
        case 0: welcome
        case 1: nameStep
        case 2: avatarStep
        case 3: benefits
        default: done
        }
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(colors: [Brand.heroTop, Brand.heroBottom], startPoint: .topLeading, endPoint: .bottomTrailing)
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [Brand.teal, Brand.tealDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 96, height: 96)
                        .shadow(color: .black.opacity(0.2), radius: 14, y: 10)
                        .overlay(Image(systemName: "chart.line.uptrend.xyaxis").font(.system(size: 36, weight: .semibold)).foregroundStyle(.white))
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.white.opacity(0.85))
                        .frame(width: 56, height: 56)
                        .overlay(Image(systemName: "chart.bar").font(.system(size: 22, weight: .semibold)).foregroundStyle(Brand.teal))
                        .rotationEffect(.degrees(12))
                        .shadow(color: .black.opacity(0.1), radius: 6, y: 3)
                        .offset(x: 48 + 4, y: -48 + 12)
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.white.opacity(0.85))
                        .frame(width: 48, height: 48)
                        .overlay(Image(systemName: "chart.line.downtrend.xyaxis").font(.system(size: 18, weight: .semibold)).foregroundStyle(Brand.expenseBtn))
                        .rotationEffect(.degrees(-6))
                        .shadow(color: .black.opacity(0.1), radius: 6, y: 3)
                        .offset(x: -48 - 0, y: 48 - 16)
                }
                .phaseAnimator([0.0, 1.0]) { v, p in v.offset(y: p * -4) } animation: { _ in .easeInOut(duration: 2.2) }
            }
            .frame(maxWidth: 280)
            .frame(height: 220)
            .clipShape(.rect(cornerRadius: 28))
            .shadow(color: .black.opacity(0.1), radius: 12, y: 8)
            .padding(.bottom, 32)

            Text("Take control of your\nbusiness money")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(Brand.ink)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
            sub("Track income, monitor expenses, and grow your business — all in one beautiful app.")
                .frame(maxWidth: 280)
                .padding(.top, 12)
            primaryButton("Get Started", icon: "arrow.right", action: goNext)
                .padding(.top, 32)
        }
        .padding(.horizontal, 8)
    }

    private var nameStep: some View {
        VStack(spacing: 0) {
            Circle().fill(Brand.heroTop).frame(width: 80, height: 80)
                .overlay(Image(systemName: "person").font(.system(size: 32, weight: .medium)).foregroundStyle(Brand.teal))
                .padding(.bottom, 24)
            heading("What should we call you?").padding(.bottom, 8)
            sub("This will appear in your dashboard greeting.").padding(.bottom, 32)
            TextField("", text: $name, prompt: Text("Enter your name").foregroundStyle(Brand.placeholder))
                .font(.system(size: 18))
                .foregroundStyle(Brand.ink2)
                .multilineTextAlignment(.center)
                .textContentType(.name)
                .submitLabel(.continue)
                .focused($nameFocused)
                .onSubmit { if !name.trimmingCharacters(in: .whitespaces).isEmpty { goNext() } }
                .padding(.vertical, 16).padding(.horizontal, 16)
                .frame(maxWidth: 300)
                .background(.white, in: .rect(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(nameFocused ? Color(hex: 0x4AA39D).opacity(0.5) : Brand.fieldBorder, lineWidth: nameFocused ? 2 : 1))
            primaryButton("Continue", icon: "arrow.right", disabled: name.trimmingCharacters(in: .whitespaces).isEmpty) {
                nameFocused = false
                goNext()
            }
            .padding(.top, 32)
        }
        .padding(.horizontal, 8)
        .onAppear { Task { try? await Task.sleep(for: .milliseconds(350)); nameFocused = true } }
    }

    private var avatarStep: some View {
        VStack(spacing: 0) {
            Button { showPicker = true } label: {
                ZStack {
                    Circle().fill(Brand.heroTop)
                    if let img = currentAvatarImage {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else {
                        Image(systemName: "camera").font(.system(size: 28, weight: .medium)).foregroundStyle(Brand.teal)
                    }
                }
                .frame(width: 96, height: 96)
                .clipShape(.circle)
                .overlay(Circle().stroke(Brand.teal.opacity(0.3), lineWidth: 2))
            }
            .buttonStyle(PressStyle(scale: 0.95))
            .padding(.bottom, 16)
            .accessibilityLabel("Upload a photo")

            heading("Choose your avatar").padding(.bottom, 8)
            sub("Upload a photo or pick a style below.").padding(.bottom, 24)

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(72), spacing: 12), count: 3), spacing: 12) {
                ForEach(1...6, id: \.self) { i in
                    let selected = avatar == .preset(i)
                    Button {
                        if case .custom(let old) = avatar { try? FileManager.default.removeItem(at: store.avatarFileURL(old)) }
                        customImage = nil
                        avatar = .preset(i)
                    } label: {
                        Image("avatar\(i)").resizable().scaledToFill()
                            .frame(width: 72, height: 72)
                            .clipShape(.rect(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).stroke(selected ? Brand.teal : Color(hex: 0xE6EBF1), lineWidth: 2))
                            .shadow(color: .black.opacity(selected ? 0.12 : 0), radius: 6, y: 3)
                    }
                    .buttonStyle(PressStyle(scale: 0.95))
                    .accessibilityLabel("Avatar \(i)")
                }
            }
            .padding(.bottom, 24)
            .sensoryFeedback(.selection, trigger: avatar)

            Button { showPicker = true } label: {
                Label("Upload custom photo", systemImage: "camera")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Brand.teal)
            }
            .padding(.bottom, 24)

            primaryButton("Continue", icon: "arrow.right", action: goNext)
        }
        .padding(.horizontal, 8)
    }

    private var currentAvatarImage: UIImage? {
        switch avatar {
        case .none: nil
        case .preset(let i): UIImage(named: "avatar\(i)")
        case .custom: customImage
        }
    }

    private var benefits: some View {
        VStack(spacing: 0) {
            heading("Everything you need").padding(.bottom, 32)
            VStack(alignment: .leading, spacing: 16) {
                benefit("chart.line.uptrend.xyaxis", Brand.incomeSoft, Brand.incomeInk, "Track Income", "Log every payment and revenue stream")
                benefit("chart.line.downtrend.xyaxis", Brand.expenseSoft, Brand.expenseInk, "Monitor Expenses", "Stay on top of business spending")
                benefit("chart.bar", Color(hex: 0xE8F0FE), Color(hex: 0x4A7FD4), "View Monthly Growth", "Visualize trends and make smarter decisions")
            }
            .frame(maxWidth: 300)
            .padding(.bottom, 32)
            primaryButton("Continue", icon: "arrow.right", action: goNext)
        }
        .padding(.horizontal, 8)
    }

    private func benefit(_ icon: String, _ bg: Color, _ fg: Color, _ title: String, _ desc: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon).font(.system(size: 19, weight: .semibold)).foregroundStyle(fg)
                .frame(width: 48, height: 48)
                .background(bg, in: .rect(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Brand.ink)
                Text(desc).font(.system(size: 14)).foregroundStyle(Brand.muted)
            }
            Spacer(minLength: 0)
        }
    }

    private var done: some View {
        VStack(spacing: 0) {
            Circle()
                .fill(LinearGradient(colors: [Brand.teal, Brand.tealDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 80, height: 80)
                .overlay(Image(systemName: "checkmark").font(.system(size: 32, weight: .bold)).foregroundStyle(.white).symbolEffect(.bounce, value: step))
                .shadow(color: .black.opacity(0.2), radius: 14, y: 10)
                .padding(.bottom, 24)
            heading("You're all set!").padding(.bottom, 8)
            sub("Start by adding your first transaction, or jump straight to your dashboard.")
                .frame(maxWidth: 280).padding(.bottom, 32)
            primaryButton("Add First Transaction", icon: "plus", leading: true) { finish(addFirst: true) }
                .padding(.bottom, 12)
            Button { finish(addFirst: false) } label: {
                Text("Skip to Dashboard")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x5F6B78))
                    .frame(maxWidth: 280)
                    .padding(.vertical, 14)
                    .background(.white, in: .rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Brand.fieldBorder))
            }
            .buttonStyle(PressStyle())
        }
        .padding(.horizontal, 8)
    }
}
