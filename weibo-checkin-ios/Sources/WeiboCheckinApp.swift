import SwiftUI

@main
struct WeiboCheckinApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Palette.brand)
        }
    }
}
