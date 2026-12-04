import SwiftUI

@main
struct FloeTrackApp: App {
    @State private var store = AppStore()
    @State private var toasts = ToastCenter()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(toasts)
        }
    }
}
