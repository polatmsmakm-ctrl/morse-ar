import Foundation

/// Text normalization applied before encoding.
///
/// Arabic rules (documented app convention, following the SATTS limitations: the Arabic
/// Morse alphabet has no separate signs for hamza seats, alif madda, taa marbuta or
/// alif maqsura):
///
/// | Input                    | Sent as | Note                                  |
/// |--------------------------|---------|---------------------------------------|
/// | أ  إ  آ  ٱ               | ا       | hamza / madda / wasla seat → alif     |
/// | ؤ                        | و       | hamza on waw → waw                    |
/// | ئ                        | ي       | hamza on yaa → yaa                    |
/// | ى                        | ي       | alif maqsura → yaa                    |
/// | ة                        | ه       | taa marbuta → haa                     |
/// | ک  ی  ۀ  ہ               | ك ي ه ه | Persian/Urdu shapes of the same letters |
/// | ﻻ ﻷ ﻹ ﻵ (ligatures)      | ل + ا   | via Unicode NFKC                      |
/// | tashkeel, tatweel (ـ)    | removed | no Morse representation               |
/// | ٠–٩ ۰–۹                  | 0–9     | digits                                |
///
/// Each applied rule is reported back so the UI can show what was changed.
/// A normalization rule that was applied to the input.
enum NormalizationNote: Hashable {
    case mapped(from: String, to: String)
    case ligature
    case removedMarks
}

enum ArabicNormalizer {

    static let letterMap: [Unicode.Scalar: String] = [
        "\u{0623}": "\u{0627}", // أ → ا
        "\u{0625}": "\u{0627}", // إ → ا
        "\u{0622}": "\u{0627}", // آ → ا
        "\u{0671}": "\u{0627}", // ٱ → ا
        "\u{0624}": "\u{0648}", // ؤ → و
        "\u{0626}": "\u{064A}", // ئ → ي
        "\u{0649}": "\u{064A}", // ى → ي
        "\u{0629}": "\u{0647}", // ة → ه
        "\u{06A9}": "\u{0643}", // ک → ك
        "\u{06CC}": "\u{064A}", // ی → ي
        "\u{06C0}": "\u{0647}", // ۀ → ه
        "\u{06C1}": "\u{0647}"  // ہ → ه
    ]

    /// Combining marks and tatweel that carry no Morse value.
    static func isRemovable(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x0610...0x061A, 0x064B...0x065F, 0x0670, 0x06D6...0x06DC, 0x06DF...0x06E8, 0x06EA...0x06ED:
            return true
        case 0x0640: // tatweel
            return true
        default:
            return false
        }
    }

    static func isArabicLetter(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x0621...0x063A, 0x0641...0x064A, 0x0671...0x06D3, 0xFB50...0xFDFF, 0xFE70...0xFEFF:
            return true
        default:
            return false
        }
    }

    static func isLatinLetter(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x41...0x5A, 0x61...0x7A, 0xC0...0x24F:
            return true
        default:
            return false
        }
    }

    /// Maps Arabic-Indic and Extended Arabic-Indic digits to ASCII digits.
    static func asciiDigit(_ s: Unicode.Scalar) -> Unicode.Scalar? {
        switch s.value {
        case 0x0660...0x0669: return Unicode.Scalar(s.value - 0x0660 + 0x30)
        case 0x06F0...0x06F9: return Unicode.Scalar(s.value - 0x06F0 + 0x30)
        default: return nil
        }
    }

    /// Replaces Arabic-Indic digits with ASCII digits only (used for every language).
    static func normalizeDigits(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        for s in text.unicodeScalars {
            scalars.append(asciiDigit(s) ?? s)
        }
        return String(scalars)
    }

    /// Full Arabic normalization. Returns the normalized text and the list of
    /// applied rules (unique, in order) so the UI can explain what changed.
    static func normalize(_ text: String) -> (text: String, notes: [NormalizationNote]) {
        // NFKC turns presentation forms and ligatures (ﻻ, ﺑ …) into base letters.
        let compat = text.precomposedStringWithCompatibilityMapping
        var notes: [NormalizationNote] = []
        var seen = Set<NormalizationNote>()
        var removedMarks = false
        var out = String.UnicodeScalarView()

        func note(_ n: NormalizationNote) {
            if seen.insert(n).inserted { notes.append(n) }
        }

        if compat != text {
            // Only report ligatures/presentation forms when they actually changed something
            // other than canonical composition.
            let original = Set(text.unicodeScalars.map { $0.value })
            if original.contains(where: { (0xFB50...0xFDFF).contains($0) || (0xFE70...0xFEFF).contains($0) }) {
                note(.ligature)
            }
        }

        for s in compat.unicodeScalars {
            if isRemovable(s) {
                removedMarks = true
                continue
            }
            if let d = asciiDigit(s) {
                out.append(d)
                continue
            }
            if let mapped = letterMap[s] {
                note(.mapped(from: String(Character(s)), to: mapped))
                out.append(contentsOf: mapped.unicodeScalars)
                continue
            }
            out.append(s)
        }
        if removedMarks {
            notes.append(.removedMarks)
        }
        return (String(out), notes)
    }

    /// Guesses the script of a text by counting letters.
    static func dominantLanguage(of text: String) -> MorseLanguage? {
        var arabic = 0
        var latin = 0
        for s in text.unicodeScalars {
            if isArabicLetter(s) { arabic += 1 } else if isLatinLetter(s) { latin += 1 }
        }
        if arabic == 0 && latin == 0 { return nil }
        return arabic >= latin ? .arabic : .english
    }
}
