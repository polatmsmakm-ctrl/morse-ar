import Foundation

/// Result of a translation, including everything the UI needs to warn the user.
/// Unsupported input is never silently translated into something else:
/// it is skipped (text → Morse) or shown as `MorseEngine.unknownMarker` (Morse → text)
/// and listed here.
struct TranslationResult: Equatable {
    var output: String = ""
    /// Characters with no mapping in either language.
    var unsupported: [String] = []
    /// Characters that belong to the other language's alphabet.
    var otherScript: [String] = []
    /// Dot/dash groups that have no meaning in the selected language.
    var unknownCodes: [String] = []
    /// Characters in Morse input that are not dots, dashes or separators.
    var invalidSymbols: [String] = []
    /// Normalization rules applied (Arabic only).
    var notes: [NormalizationNote] = []

    var hasWarnings: Bool {
        !unsupported.isEmpty || !otherScript.isEmpty || !unknownCodes.isEmpty || !invalidSymbols.isEmpty
    }
}

/// Tokenized Morse: words → letters → code (".-").
struct MorseTokens: Equatable {
    var words: [[String]] = []
    var invalidSymbols: [String] = []

    var letterCount: Int { words.reduce(0) { $0 + $1.count } }
}

enum MorseEngine {

    static let unknownMarker = "�"
    static let letterSeparator = " "
    static let wordSeparator = " / "

    // MARK: Text → Morse

    static func encode(_ text: String, language: MorseLanguage) -> TranslationResult {
        var result = TranslationResult()
        var source = ArabicNormalizer.normalizeDigits(text)
        if language == .arabic {
            let n = ArabicNormalizer.normalize(source)
            source = n.text
            result.notes = n.notes
        } else {
            source = source.uppercased()
        }

        let table = MorseTables.encodeTable(for: language)
        let otherLetters = MorseTables.letters(for: language.other)
        var unsupportedSeen = Set<String>()
        var otherSeen = Set<String>()

        var words: [String] = []
        var current: [String] = []

        func flushWord() {
            if !current.isEmpty {
                words.append(current.joined(separator: letterSeparator))
                current.removeAll()
            }
        }

        for ch in source {
            if ch.isWhitespace || ch.isNewline {
                flushWord()
                continue
            }
            if let code = table[ch] {
                current.append(code)
                continue
            }
            let s = String(ch)
            if isOtherScript(ch, otherLetters: otherLetters, other: language.other) {
                if otherSeen.insert(s).inserted { result.otherScript.append(s) }
            } else {
                if unsupportedSeen.insert(s).inserted { result.unsupported.append(s) }
            }
        }
        flushWord()
        result.output = words.joined(separator: wordSeparator)
        return result
    }

    private static func isOtherScript(_ ch: Character, otherLetters: [Character: String], other: MorseLanguage) -> Bool {
        if other == .english {
            let up = String(ch).uppercased()
            guard up.count == 1, let c = up.first else { return false }
            return otherLetters[c] != nil
        }
        let normalized = ArabicNormalizer.normalize(String(ch)).text
        guard normalized.count == 1, let c = normalized.first else { return false }
        return otherLetters[c] != nil
    }

    /// Code for a single character (after normalization), or nil.
    static func code(for character: Character, language: MorseLanguage) -> String? {
        let r = encode(String(character), language: language)
        guard !r.hasWarnings, !r.output.isEmpty else { return nil }
        return r.output
    }

    // MARK: Morse → Text

    /// Splits Morse input into words and letters.
    /// - Dots: `.` `·` `•` `∙` `⋅`
    /// - Dashes: `-` `−` `–` `—` `_`
    /// - Letter gap: one or two spaces
    /// - Word gap: `/`, `|`, a newline, a tab, or three or more spaces
    static func tokenize(_ morse: String) -> MorseTokens {
        var tokens = MorseTokens()
        var invalidSeen = Set<String>()
        var word: [String] = []
        var letter = ""
        var spaceRun = 0

        func endLetter() {
            if !letter.isEmpty {
                word.append(letter)
                letter = ""
            }
        }
        func endWord() {
            endLetter()
            if !word.isEmpty {
                tokens.words.append(word)
                word = []
            }
        }

        for ch in morse {
            switch ch {
            case ".", "·", "•", "∙", "⋅":
                if spaceRun >= 3 { endWord() }
                spaceRun = 0
                letter.append(".")
            case "-", "−", "–", "—", "_":
                if spaceRun >= 3 { endWord() }
                spaceRun = 0
                letter.append("-")
            case " ", "\u{00A0}":
                endLetter()
                spaceRun += 1
            case "/", "|", "\n", "\r", "\t", "\r\n":
                endWord()
                spaceRun = 0
            default:
                endLetter()
                spaceRun = 0
                let s = String(ch)
                if invalidSeen.insert(s).inserted { tokens.invalidSymbols.append(s) }
            }
        }
        endWord()
        return tokens
    }

    static func decode(_ morse: String, language: MorseLanguage) -> TranslationResult {
        var result = TranslationResult()
        let tokens = tokenize(morse)
        result.invalidSymbols = tokens.invalidSymbols
        let table = MorseTables.decodeTable(for: language)
        var unknownSeen = Set<String>()

        var words: [String] = []
        for word in tokens.words {
            var w = ""
            for code in word {
                if let t = table[code] {
                    w += t
                } else {
                    w += unknownMarker
                    if unknownSeen.insert(code).inserted { result.unknownCodes.append(code) }
                }
            }
            words.append(w)
        }
        result.output = words.joined(separator: " ")
        return result
    }

    /// Text for a single code, or nil.
    static func character(for code: String, language: MorseLanguage) -> String? {
        MorseTables.decodeTable(for: language)[code]
    }

    // MARK: Helpers

    /// True when the input consists only of Morse symbols and separators.
    static func looksLikeMorse(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let t = tokenize(trimmed)
        return t.invalidSymbols.isEmpty && t.letterCount > 0
    }

    /// Re-formats any accepted Morse notation into the canonical form (`.- / -...`).
    static func canonicalMorse(_ morse: String) -> String {
        tokenize(morse).words
            .map { $0.joined(separator: letterSeparator) }
            .joined(separator: wordSeparator)
    }

    /// Visual form using middle dot and minus sign glyphs.
    static func pretty(_ morse: String) -> String {
        var s = ""
        for ch in morse {
            switch ch {
            case ".": s.append("•")
            case "-": s.append("−")
            default: s.append(ch)
            }
        }
        return s
    }
}
