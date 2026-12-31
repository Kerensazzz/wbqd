import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView {
                HomeView()
                    .tabItem {
                        Label("签到", systemImage: "checkmark.seal.fill")
                    }
                TopicsView()
                    .tabItem {
                        Label("超话", systemImage: "number")
                    }
                MeView()
                    .tabItem {
                        Label("我的", systemImage: "person.crop.circle")
                    }
            }
            .tint(Palette.brand)
            .toolbarBackground(Palette.tabBg, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)

            if let toast = store.toast {
                ToastView(text: toast)
                    .padding(.bottom, 72)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.toast)
        .task {
            await store.autoTickIfNeeded()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                Task { await store.autoTickIfNeeded() }
            }
        }
    }
}

struct ToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(hex: 0x201A16, alpha: 0.92), in: Capsule())
            .shadow(color: Color.black.opacity(0.18), radius: 12, x: 0, y: 4)
            .padding(.horizontal, 28)
    }
}
