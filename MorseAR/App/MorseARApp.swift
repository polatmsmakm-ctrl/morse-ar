import SwiftUI

@main
struct MorseARApp: App {
    @StateObject var settings = AppSettings()
    @StateObject var saved = SavedMessagesStore()
    @StateObject var progress = ProgressStore()
    @StateObject var transmitter = MorseTransmitter()
    @StateObject var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(settings)
                .environmentObject(saved)
                .environmentObject(progress)
                .environmentObject(transmitter)
                .environmentObject(router)
                .environment(\.layoutDirection, settings.language.layoutDirection)
                .environment(\.locale, settings.language.locale)
                .preferredColorScheme(settings.appearance.colorScheme)
                .tint(Theme.accent)
                .id(settings.language)
        }
    }
}

enum AppTab: Hashable {
    case home, keyboard, transmit, learn, saved
}

/// Cross-screen navigation (e.g. "send this saved message to the transmitter").
@MainActor
final class AppRouter: ObservableObject {
    @Published var tab: AppTab = .home
    @Published var showSettings = false
    @Published var pendingTransmit: (text: String, language: MorseLanguage)?
    @Published var pendingHomeText: (text: String, language: MorseLanguage)?

    func transmit(_ text: String, language: MorseLanguage) {
        pendingTransmit = (text, language)
        tab = .transmit
    }

    func openInTranslator(_ text: String, language: MorseLanguage) {
        pendingHomeText = (text, language)
        tab = .home
    }
}
