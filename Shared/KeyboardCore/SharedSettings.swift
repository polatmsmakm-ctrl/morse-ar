import Foundation

/// Settings shared between the app and the keyboard extension.
///
/// The app writes them into the App Group container. The keyboard can only read that
/// container when the user enabled "Allow Full Access"; otherwise it falls back to the
/// values the user changed inside the keyboard itself (stored in the keyboard's own
/// sandbox). Typed text is never stored.
enum SharedSettings {

    static let appGroup = "group.com.rashid.morsear"

    enum Key {
        static let morseLanguage = "kb.morseLanguage"
        static let defaultMode = "kb.defaultMode"
        static let haptics = "kb.haptics"
        static let sound = "kb.sound"
        static let autoLetterGap = "kb.autoLetterGap"
        static let autoLetterDelay = "kb.autoLetterDelay"
        static let toneFrequency = "kb.toneFrequency"
        static let letterLayout = "kb.letterLayout"
        static let showMorseHints = "kb.showMorseHints"
    }

    /// App Group defaults (nil when the container is not available).
    static var groupDefaults: UserDefaults? {
        UserDefaults(suiteName: appGroup)
    }
}

/// Keyboard mode.
enum KeyboardMode: String, CaseIterable, Codable, Identifiable {
    case letters
    case morse
    case translate

    var id: String { rawValue }
}

/// Snapshot of keyboard preferences.
struct KeyboardPreferences: Equatable {
    var morseLanguage: MorseLanguage = .arabic
    var defaultMode: KeyboardMode = .morse
    var haptics: Bool = true
    var sound: Bool = false
    var autoLetterGap: Bool = false
    var autoLetterDelay: Double = 0.9
    var toneFrequency: Double = 650
    var letterLayout: MorseLanguage = .arabic
    var showMorseHints: Bool = true

    static func load(from d: UserDefaults?) -> KeyboardPreferences {
        var p = KeyboardPreferences()
        guard let d else { return p }
        if let s = d.string(forKey: SharedSettings.Key.morseLanguage), let v = MorseLanguage(rawValue: s) { p.morseLanguage = v }
        if let s = d.string(forKey: SharedSettings.Key.defaultMode), let v = KeyboardMode(rawValue: s) { p.defaultMode = v }
        if let s = d.string(forKey: SharedSettings.Key.letterLayout), let v = MorseLanguage(rawValue: s) { p.letterLayout = v }
        if d.object(forKey: SharedSettings.Key.haptics) != nil { p.haptics = d.bool(forKey: SharedSettings.Key.haptics) }
        if d.object(forKey: SharedSettings.Key.sound) != nil { p.sound = d.bool(forKey: SharedSettings.Key.sound) }
        if d.object(forKey: SharedSettings.Key.autoLetterGap) != nil { p.autoLetterGap = d.bool(forKey: SharedSettings.Key.autoLetterGap) }
        if d.object(forKey: SharedSettings.Key.showMorseHints) != nil { p.showMorseHints = d.bool(forKey: SharedSettings.Key.showMorseHints) }
        let delay = d.double(forKey: SharedSettings.Key.autoLetterDelay)
        if delay >= 0.3 && delay <= 3 { p.autoLetterDelay = delay }
        let f = d.double(forKey: SharedSettings.Key.toneFrequency)
        if f >= 300 && f <= 1200 { p.toneFrequency = f }
        return p
    }

    func save(to d: UserDefaults?) {
        guard let d else { return }
        d.set(morseLanguage.rawValue, forKey: SharedSettings.Key.morseLanguage)
        d.set(defaultMode.rawValue, forKey: SharedSettings.Key.defaultMode)
        d.set(letterLayout.rawValue, forKey: SharedSettings.Key.letterLayout)
        d.set(haptics, forKey: SharedSettings.Key.haptics)
        d.set(sound, forKey: SharedSettings.Key.sound)
        d.set(autoLetterGap, forKey: SharedSettings.Key.autoLetterGap)
        d.set(autoLetterDelay, forKey: SharedSettings.Key.autoLetterDelay)
        d.set(toneFrequency, forKey: SharedSettings.Key.toneFrequency)
        d.set(showMorseHints, forKey: SharedSettings.Key.showMorseHints)
    }
}
