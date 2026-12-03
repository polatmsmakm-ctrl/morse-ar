import SwiftUI

struct ContentView: View {
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var transmitter: MorseTransmitter

    var body: some View {
        TabView(selection: $router.tab) {
            HomeView()
                .tabItem { Label(L("الترجمة", "Translate"), systemImage: "waveform.path") }
                .tag(AppTab.home)

            KeyboardSetupView()
                .tabItem { Label(L("الكيبورد", "Keyboard"), systemImage: "keyboard") }
                .tag(AppTab.keyboard)

            TransmitView()
                .tabItem { Label(L("صوت وضوء", "Signal"), systemImage: "flashlight.on.fill") }
                .tag(AppTab.transmit)

            LearnView()
                .tabItem { Label(L("التعلّم", "Learn"), systemImage: "graduationcap") }
                .tag(AppTab.learn)

            SavedView()
                .tabItem { Label(L("المحفوظة", "Saved"), systemImage: "bookmark") }
                .tag(AppTab.saved)
        }
        .sheet(isPresented: $router.showSettings) {
            SettingsView()
        }
        .onChange(of: router.tab) { _, _ in
            Haptics.select()
        }
    }
}

/// Adds a gear button that opens Settings from any tab.
struct SettingsButtonModifier: ViewModifier {
    @EnvironmentObject var router: AppRouter

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    router.showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel(L("الإعدادات", "Settings"))
            }
        }
    }
}

extension View {
    func settingsButton() -> some View { modifier(SettingsButtonModifier()) }
}
