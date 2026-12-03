import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case dark, light, system
    var id: String { rawValue }
    var title: String {
        switch self {
        case .dark: return L("داكن", "Dark")
        case .light: return L("فاتح", "Light")
        case .system: return L("حسب النظام", "System")
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

/// App-wide preferences persisted in UserDefaults. Keyboard preferences are mirrored
/// into the App Group so the keyboard extension can read them (with Full Access).
@MainActor
final class AppSettings: ObservableObject {

    private let d = UserDefaults.standard

    @Published var language: AppLanguage { didSet { d.set(language.rawValue, forKey: AppLanguage.storageKey) } }
    @Published var appearance: AppAppearance { didSet { d.set(appearance.rawValue, forKey: "app.appearance") } }
    @Published var morseLanguage: MorseLanguage { didSet { d.set(morseLanguage.rawValue, forKey: "app.morseLanguage") } }

    // Playback
    @Published var wpm: Double { didSet { d.set(wpm, forKey: "play.wpm") } }
    @Published var farnsworthWPM: Double { didSet { d.set(farnsworthWPM, forKey: "play.farnsworth") } }
    @Published var frequency: Double { didSet { d.set(frequency, forKey: "play.frequency") } }
    @Published var volume: Double { didSet { d.set(volume, forKey: "play.volume") } }

    // Channels
    @Published var useSound: Bool { didSet { d.set(useSound, forKey: "ch.sound") } }
    @Published var useTorch: Bool { didSet { d.set(useTorch, forKey: "ch.torch") } }
    @Published var useScreen: Bool { didSet { d.set(useScreen, forKey: "ch.screen") } }
    @Published var useVibration: Bool { didSet { d.set(useVibration, forKey: "ch.vibration") } }
    @Published var torchLevel: Double { didSet { d.set(torchLevel, forKey: "ch.torchLevel") } }
    @Published var repeatPlayback: Bool { didSet { d.set(repeatPlayback, forKey: "ch.repeat") } }

    @Published var haptics: Bool { didSet { d.set(haptics, forKey: "app.haptics") } }

    @Published var keyboard: KeyboardPreferences {
        didSet {
            keyboard.save(to: SharedSettings.groupDefaults)
            keyboard.save(to: d)
        }
    }

    init() {
        let d = UserDefaults.standard
        language = AppLanguage.current
        appearance = AppAppearance(rawValue: d.string(forKey: "app.appearance") ?? "") ?? .dark
        morseLanguage = MorseLanguage(rawValue: d.string(forKey: "app.morseLanguage") ?? "") ?? .arabic
        wpm = d.object(forKey: "play.wpm") as? Double ?? 15
        farnsworthWPM = d.object(forKey: "play.farnsworth") as? Double ?? 0
        frequency = d.object(forKey: "play.frequency") as? Double ?? 650
        volume = d.object(forKey: "play.volume") as? Double ?? 0.8
        useSound = d.object(forKey: "ch.sound") as? Bool ?? true
        useTorch = d.object(forKey: "ch.torch") as? Bool ?? false
        useScreen = d.object(forKey: "ch.screen") as? Bool ?? false
        useVibration = d.object(forKey: "ch.vibration") as? Bool ?? false
        torchLevel = d.object(forKey: "ch.torchLevel") as? Double ?? 1.0
        repeatPlayback = d.object(forKey: "ch.repeat") as? Bool ?? false
        haptics = d.object(forKey: "app.haptics") as? Bool ?? true
        keyboard = KeyboardPreferences.load(from: d)
        keyboard.save(to: SharedSettings.groupDefaults)
    }

    var timing: MorseTiming {
        MorseTiming(wpm: wpm, effectiveWPM: farnsworthWPM > 0 ? farnsworthWPM : nil)
    }

    func resetPlayback() {
        wpm = 15
        farnsworthWPM = 0
        frequency = 650
        volume = 0.8
    }
}
