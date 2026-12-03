import Foundation

/// Standard Morse timing (PARIS standard, 50 units per word).
///
/// - dot = 1 unit, dash = 3 units
/// - gap inside a letter = 1 unit
/// - gap between letters = 3 units
/// - gap between words = 7 units
/// - unit (seconds) = 1.2 / WPM
///
/// Optional Farnsworth spacing keeps characters at `wpm` but stretches the gaps between
/// letters and words so the overall speed equals `effectiveWPM`
/// (ARRL formula: ta = (60·c − 37.2·s) / (s·c), letter gap = 3·ta/19, word gap = 7·ta/19).
struct MorseTiming: Equatable, Codable {
    var wpm: Double
    var effectiveWPM: Double?

    init(wpm: Double, effectiveWPM: Double? = nil) {
        self.wpm = max(1, wpm)
        if let e = effectiveWPM, e > 0, e < self.wpm {
            self.effectiveWPM = e
        } else {
            self.effectiveWPM = nil
        }
    }

    var unit: TimeInterval { 1.2 / wpm }
    var dot: TimeInterval { unit }
    var dash: TimeInterval { 3 * unit }
    var symbolGap: TimeInterval { unit }

    private var farnsworthDelay: TimeInterval? {
        guard let s = effectiveWPM else { return nil }
        let c = wpm
        return (60 * c - 37.2 * s) / (s * c)
    }

    var letterGap: TimeInterval {
        if let ta = farnsworthDelay { return 3 * ta / 19 }
        return 3 * unit
    }

    var wordGap: TimeInterval {
        if let ta = farnsworthDelay { return 7 * ta / 19 }
        return 7 * unit
    }
}

struct MorseSegment: Equatable {
    var isOn: Bool
    var duration: TimeInterval
    /// Index of the letter (across the whole message) this segment belongs to.
    var letterIndex: Int
}

/// A flat on/off schedule shared by the audio, flashlight, screen and vibration outputs.
struct MorseTimeline: Equatable {
    var segments: [MorseSegment] = []
    var letters: [String] = []
    var totalDuration: TimeInterval = 0

    var isEmpty: Bool { segments.isEmpty }

    static func build(morse: String, timing: MorseTiming) -> MorseTimeline {
        let tokens = MorseEngine.tokenize(morse)
        var timeline = MorseTimeline()
        var letterIndex = 0

        func add(_ on: Bool, _ d: TimeInterval, _ li: Int) {
            timeline.segments.append(MorseSegment(isOn: on, duration: d, letterIndex: li))
            timeline.totalDuration += d
        }

        for (wi, word) in tokens.words.enumerated() {
            if wi > 0 { add(false, timing.wordGap, letterIndex) }
            for (li, code) in word.enumerated() {
                if li > 0 { add(false, timing.letterGap, letterIndex) }
                timeline.letters.append(code)
                for (si, symbol) in code.enumerated() {
                    if si > 0 { add(false, timing.symbolGap, letterIndex) }
                    add(true, symbol == "." ? timing.dot : timing.dash, letterIndex)
                }
                letterIndex += 1
            }
        }
        return timeline
    }

    /// Total duration measured in units (useful for tests).
    func units(for timing: MorseTiming) -> Double {
        totalDuration / timing.unit
    }

    /// Start time of every segment.
    var startTimes: [TimeInterval] {
        var t: TimeInterval = 0
        return segments.map { seg in
            defer { t += seg.duration }
            return t
        }
    }
}
