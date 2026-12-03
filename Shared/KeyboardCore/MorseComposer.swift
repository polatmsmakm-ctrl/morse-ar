import Foundation

/// Buffer used by the Morse keyboard: the user taps dots and dashes,
/// separates letters and words, and the composer keeps a canonical Morse string
/// ("... --- / ...") plus a live translation.
struct MorseComposer: Equatable {

    private(set) var buffer: String = ""
    var language: MorseLanguage

    init(language: MorseLanguage, buffer: String = "") {
        self.language = language
        self.buffer = buffer
    }

    var isEmpty: Bool { buffer.isEmpty }

    /// Symbols of the letter currently being typed (after the last separator).
    var currentCode: String {
        var code = ""
        for ch in buffer.reversed() {
            if ch == "." || ch == "-" { code.insert(ch, at: code.startIndex) } else { break }
        }
        return code
    }

    /// Live translation of the current code only (nil if empty or unknown).
    var currentLetter: String? {
        let c = currentCode
        guard !c.isEmpty else { return nil }
        return MorseEngine.character(for: c, language: language)
    }

    var endsWithWordBreak: Bool {
        buffer.hasSuffix(MorseEngine.wordSeparator)
    }

    var translation: TranslationResult {
        MorseEngine.decode(buffer, language: language)
    }

    /// Text that should be inserted into the document when the buffer is committed.
    var commitText: String {
        let decoded = translation.output
        guard !decoded.isEmpty else { return "" }
        return endsWithWordBreak ? decoded + " " : decoded
    }

    mutating func appendDot() { buffer.append(".") }

    mutating func appendDash() { buffer.append("-") }

    /// Ends the current letter. Returns false if there was nothing to separate.
    @discardableResult
    mutating func letterBreak() -> Bool {
        guard let last = buffer.last, last == "." || last == "-" else { return false }
        buffer.append(" ")
        return true
    }

    /// Ends the current word. Returns false if the buffer is empty or already ends a word.
    @discardableResult
    mutating func wordBreak() -> Bool {
        var trimmed = buffer
        while trimmed.last == " " { trimmed.removeLast() }
        guard !trimmed.isEmpty, trimmed.last != "/" else { return false }
        buffer = trimmed + MorseEngine.wordSeparator
        return true
    }

    /// Removes the last element (word gap, letter gap, or symbol).
    /// Returns false when the buffer was already empty.
    @discardableResult
    mutating func deleteLast() -> Bool {
        guard !buffer.isEmpty else { return false }
        if buffer.hasSuffix(MorseEngine.wordSeparator) {
            buffer.removeLast(MorseEngine.wordSeparator.count)
        } else {
            buffer.removeLast()
        }
        return true
    }

    mutating func clear() { buffer = "" }
}

/// Pure text-editing helpers used by the keyboard (testable without UIKit).
enum TextEditing {

    /// Number of characters to delete to remove the previous word
    /// (trailing whitespace + the word itself), based on the text before the cursor.
    static func wordDeletionLength(before context: String?) -> Int {
        guard let context, !context.isEmpty else { return 1 }
        var count = 0
        var index = context.endIndex
        // trailing whitespace
        while index > context.startIndex {
            let prev = context.index(before: index)
            if context[prev].isWhitespace { count += 1; index = prev } else { break }
        }
        // word characters (or a run of punctuation)
        guard index > context.startIndex else { return max(count, 1) }
        let firstIsWordChar = context[context.index(before: index)].isLetter || context[context.index(before: index)].isNumber
        while index > context.startIndex {
            let prev = context.index(before: index)
            let ch = context[prev]
            if ch.isWhitespace { break }
            let isWord = ch.isLetter || ch.isNumber
            if isWord != firstIsWordChar { break }
            count += 1
            index = prev
        }
        return max(count, 1)
    }

    /// True when the next letter should be capitalized (sentence start).
    static func shouldAutoCapitalize(before context: String?) -> Bool {
        guard let context else { return true }
        let trimmed = context.replacingOccurrences(of: " ", with: "")
        if trimmed.isEmpty { return true }
        guard context.last == " " || context.last == "\n" else {
            return context.last == "\n"
        }
        guard let lastNonSpace = context.last(where: { $0 != " " }) else { return true }
        return lastNonSpace == "." || lastNonSpace == "!" || lastNonSpace == "?" || lastNonSpace == "\n"
    }
}
