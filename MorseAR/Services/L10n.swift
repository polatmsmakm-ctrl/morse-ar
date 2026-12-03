import SwiftUI

/// Interface language. Arabic (RTL) is the default.
enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case arabic = "ar"
    case english = "en"

    var id: String { rawValue }

    static let storageKey = "app.language"

    static var current: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "ar") ?? .arabic
    }

    var layoutDirection: LayoutDirection { self == .arabic ? .rightToLeft : .leftToRight }
    var locale: Locale { Locale(identifier: self == .arabic ? "ar" : "en") }
    var displayName: String { self == .arabic ? "العربية" : "English" }
}

/// Returns the Arabic or English string for the current interface language.
func L(_ ar: String, _ en: String) -> String {
    AppLanguage.current == .english ? en : ar
}

extension MorseLanguage {
    var title: String { self == .arabic ? L("عربي", "Arabic") : L("إنجليزي", "English") }
    var shortTitle: String { self == .arabic ? "ع" : "EN" }
    var standardName: String {
        self == .arabic ? L("مورس العربي", "Arabic Morse") : L("مورس الدولي", "International Morse")
    }
}

extension NormalizationNote {
    var text: String {
        switch self {
        case let .mapped(from, to): return "\(from) → \(to)"
        case .ligature: return L("ﻻ → ل ا", "ﻻ → ل ا")
        case .removedMarks: return L("حذف التشكيل والتطويل", "Removed diacritics")
        }
    }
}
