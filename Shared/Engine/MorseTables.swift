import Foundation

/// Morse language used for translation.
///
/// - `english`: International Morse Code (ITU-R M.1677-1) for Latin letters A–Z (+ É).
/// - `arabic`: Arabic Morse Code as published in the "Morse code for non-Latin alphabets"
///   tables and used by the SATTS convention (each Arabic letter is sent with the Morse
///   sequence of its SATTS Latin equivalent). It is a separate alphabet that re-uses the
///   same dot/dash sequences as International Morse — the same code means a different
///   letter depending on the selected language.
enum MorseLanguage: String, CaseIterable, Codable, Identifiable, Hashable {
    case arabic
    case english

    var id: String { rawValue }

    var other: MorseLanguage { self == .arabic ? .english : .arabic }
}

/// All mapping tables. Every table is checked for duplicate codes by the unit tests,
/// which guarantees that encoding followed by decoding is reversible for supported characters.
enum MorseTables {

    // MARK: International Morse – Latin letters (ITU-R M.1677-1)

    static let english: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.",
        "G": "--.", "H": "....", "I": "..", "J": ".---", "K": "-.-", "L": ".-..",
        "M": "--", "N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.",
        "S": "...", "T": "-", "U": "..-", "V": "...-", "W": ".--", "X": "-..-",
        "Y": "-.--", "Z": "--..",
        "É": "..-.."
    ]

    /// Order used for learning screens.
    static let englishOrder: [Character] = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")

    // MARK: Arabic Morse (Wikipedia "Morse code for non-Latin alphabets" / SATTS)

    static let arabic: [Character: String] = [
        "ا": ".-",     // alif        (A)
        "ب": "-...",   // baa         (B)
        "ت": "-",      // taa         (T)
        "ث": "-.-.",   // thaa        (C)
        "ج": ".---",   // jiim        (J)
        "ح": "....",   // haa         (H)
        "خ": "---",    // khaa        (O)
        "د": "-..",    // daal        (D)
        "ذ": "--..",   // dhaal       (Z)
        "ر": ".-.",    // raa         (R)
        "ز": "---.",   // zaay        (Ö / no ITU letter)
        "س": "...",    // siin        (S)
        "ش": "----",   // shiin       (CH / no ITU letter)
        "ص": "-..-",   // saad        (X)
        "ض": "...-",   // daad        (V)
        "ط": "..-",    // taa         (U)
        "ظ": "-.--",   // zaa         (Y)
        "ع": ".-.-",   // ayn         (Ä / no ITU letter)
        "غ": "--.",    // ghayn       (G)
        "ف": "..-.",   // faa         (F)
        "ق": "--.-",   // qaaf        (Q)
        "ك": "-.-",    // kaaf        (K)
        "ل": ".-..",   // laam        (L)
        "م": "--",     // miim        (M)
        "ن": "-.",     // nuun        (N)
        "ه": "..-..",  // haa         (É)
        "و": ".--",    // waaw        (W)
        "ي": "..",     // yaa         (I)
        "ء": "."       // hamza       (E)
    ]

    /// Traditional alphabetical (hijaʾi) order used for learning screens.
    static let arabicOrder: [Character] = Array("ابتثجحخدذرزسشصضطظعغفقكلمنهويء")

    /// Lam-alif ligature, sometimes sent as a single sign. Accepted when decoding only;
    /// when encoding, ل and ا are always sent as two separate letters.
    static let lamAlifCode = ".-....-"
    static let lamAlifText = "لا"

    // MARK: Digits (identical in both languages)

    static let digits: [Character: String] = [
        "0": "-----", "1": ".----", "2": "..---", "3": "...--", "4": "....-",
        "5": ".....", "6": "-....", "7": "--...", "8": "---..", "9": "----."
    ]

    static let digitOrder: [Character] = Array("1234567890")

    // MARK: Punctuation

    /// Latin punctuation. Characters listed in `nonITUPunctuation` are widely used
    /// conventions that are not part of the ITU recommendation.
    static let punctuation: [Character: String] = [
        ".": ".-.-.-", ",": "--..--", "?": "..--..", "'": ".----.", "!": "-.-.--",
        "/": "-..-.", "(": "-.--.", ")": "-.--.-", "&": ".-...", ":": "---...",
        ";": "-.-.-.", "=": "-...-", "+": ".-.-.", "-": "-....-", "_": "..--.-",
        "\"": ".-..-.", "$": "...-..-", "@": ".--.-."
    ]

    static let punctuationOrder: [Character] = Array(".,?'!/()&:;=+-_\"$@")

    static let nonITUPunctuation: Set<Character> = ["!", "&", ";", "_", "$"]

    /// Arabic punctuation marks share the codes of their Latin counterparts.
    /// In Arabic mode they are preferred when decoding, so the round trip is preserved.
    static let arabicPunctuation: [Character: String] = [
        "،": "--..--",   // Arabic comma
        "؟": "..--..",   // Arabic question mark
        "؛": "-.-.-."    // Arabic semicolon
    ]

    // MARK: Lookup helpers

    static func letters(for language: MorseLanguage) -> [Character: String] {
        language == .arabic ? arabic : english
    }

    /// Full encode table for a language (letters + digits + punctuation).
    static func encodeTable(for language: MorseLanguage) -> [Character: String] {
        language == .arabic ? arabicEncode : englishEncode
    }

    /// Full decode table for a language (code → text).
    static func decodeTable(for language: MorseLanguage) -> [String: String] {
        language == .arabic ? arabicDecode : englishDecode
    }

    private static let englishEncode: [Character: String] = {
        var t = english
        t.merge(digits) { a, _ in a }
        t.merge(punctuation) { a, _ in a }
        return t
    }()

    private static let arabicEncode: [Character: String] = {
        var t = arabic
        t.merge(digits) { a, _ in a }
        t.merge(punctuation) { a, _ in a }
        t.merge(arabicPunctuation) { a, _ in a }
        return t
    }()

    private static let englishDecode: [String: String] = {
        var t: [String: String] = [:]
        for (k, v) in punctuation { t[v] = String(k) }
        for (k, v) in digits { t[v] = String(k) }
        for (k, v) in english { t[v] = String(k) }
        return t
    }()

    private static let arabicDecode: [String: String] = {
        var t: [String: String] = [:]
        for (k, v) in punctuation { t[v] = String(k) }
        for (k, v) in arabicPunctuation { t[v] = String(k) }   // overrides , ? ;
        for (k, v) in digits { t[v] = String(k) }
        for (k, v) in arabic { t[v] = String(k) }
        t[lamAlifCode] = lamAlifText
        return t
    }()
}
