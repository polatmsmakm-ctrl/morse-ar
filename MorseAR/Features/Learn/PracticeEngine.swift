import Foundation

struct PracticeConfig: Hashable {
    var language: MorseLanguage
    var level: PracticeLevel
    var mode: PracticeMode
    var count: Int = 10

    static func random(language: MorseLanguage) -> PracticeConfig {
        PracticeConfig(language: Bool.random() ? language : language.other,
                       level: PracticeLevel.allCases.randomElement() ?? .beginner,
                       mode: PracticeMode.allCases.randomElement() ?? .read,
                       count: 10)
    }
}

struct PracticeQuestion: Identifiable, Equatable {
    let id = UUID()
    /// Text to identify / send.
    let text: String
    /// Canonical Morse for `text`.
    let code: String
    /// Multiple choice options (nil = free typing).
    let options: [String]?
}

enum PracticeEngine {

    static let englishWords = ["SOS", "HI", "OK", "CAT", "DOG", "SUN", "SEA", "SKY", "RED", "CQ", "HELLO", "RADIO",
                               "MORSE", "NIGHT", "LIGHT", "WATER", "EARTH", "SIGNAL", "TEST", "CODE", "HELP", "STAR"]
    static let arabicWords = ["نعم", "لا", "باب", "شمس", "قمر", "بحر", "سلام", "مرحبا", "نور", "ماء", "وطن", "كتاب",
                              "صديق", "ضوء", "نجم", "ليل", "سماء", "بيت", "قلم", "علم", "حب", "خير"]
    static let englishSentences = ["SOS SOS", "HELLO WORLD", "HOW ARE YOU", "GOOD MORNING", "SEE YOU SOON",
                                   "ALL IS WELL", "CALL ME NOW", "WHERE ARE YOU", "I AM OK", "MEET AT 5"]
    static let arabicSentences = ["السلام عليكم", "صباح الخير", "كيف حالك", "انا بخير", "الى اللقاء", "شكرا لك",
                                  "مساء الخير", "اين انت", "تعال الان", "الساعة 5"]

    static func characters(for language: MorseLanguage) -> [String] {
        (language == .arabic ? MorseTables.arabicOrder : MorseTables.englishOrder).map { String($0) }
    }

    static func pool(for config: PracticeConfig) -> [String] {
        let lang = config.language
        switch config.level {
        case .beginner:
            return characters(for: lang)
        case .intermediate:
            let digits = MorseTables.digitOrder.map { String($0) }
            return (lang == .arabic ? arabicWords : englishWords) + digits
        case .advanced:
            if config.mode == .send {
                return lang == .arabic ? arabicWords : englishWords
            }
            return (lang == .arabic ? arabicSentences : englishSentences) + (lang == .arabic ? arabicWords : englishWords)
        }
    }

    /// Builds questions. `weak` characters (lowest accuracy) are favoured for beginners.
    static func makeQuestions(config: PracticeConfig, weak: [String] = []) -> [PracticeQuestion] {
        let items = PracticeEngine.pool(for: config)
        guard !items.isEmpty else { return [] }
        var targets: [String] = []
        for i in 0..<config.count {
            if config.level == .beginner, !weak.isEmpty, i % 3 == 0, let w = weak.randomElement() {
                targets.append(w)
            } else if let p = items.randomElement() {
                targets.append(p)
            }
        }
        let useChoices = config.mode != .send && config.level != .advanced
        return targets.map { t in
            let code = MorseEngine.encode(t, language: config.language).output
            var options: [String]?
            if useChoices {
                var set: [String] = [t]
                var guardCount = 0
                while set.count < 4 && guardCount < 50 {
                    guardCount += 1
                    if let o = items.randomElement(), !set.contains(o), MorseEngine.encode(o, language: config.language).output != code {
                        set.append(o)
                    }
                }
                options = set.shuffled()
            }
            return PracticeQuestion(text: t, code: code, options: options)
        }
    }

    /// Lenient answer comparison (case, spaces and Arabic normalization ignored).
    static func matches(_ answer: String, _ expected: String, language: MorseLanguage) -> Bool {
        normalize(answer, language) == normalize(expected, language)
    }

    static func normalize(_ s: String, _ language: MorseLanguage) -> String {
        var t = ArabicNormalizer.normalizeDigits(s)
        if language == .arabic { t = ArabicNormalizer.normalize(t).text }
        t = t.uppercased()
        return t.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Compares tapped Morse with the expected code (separators normalized).
    static func morseMatches(_ tapped: String, _ expected: String) -> Bool {
        MorseEngine.canonicalMorse(tapped) == MorseEngine.canonicalMorse(expected)
    }
}
