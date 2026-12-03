import Foundation

struct SavedMessage: Identifiable, Codable, Equatable, Hashable {
    var id = UUID()
    var title: String
    var text: String
    var language: MorseLanguage
    var isFavorite: Bool = false
    var createdAt = Date()
    var updatedAt = Date()

    var morse: String { MorseEngine.encode(text, language: language).output }
}

enum PracticeLevel: String, Codable, CaseIterable, Identifiable {
    case beginner, intermediate, advanced
    var id: String { rawValue }
}

enum PracticeMode: String, Codable, CaseIterable, Identifiable {
    /// Read Morse, choose/type the text.
    case read
    /// Listen to Morse audio, type the text.
    case listen
    /// See a character, tap its dots and dashes.
    case send
    var id: String { rawValue }
}

struct PracticeSession: Identifiable, Codable, Equatable {
    var id = UUID()
    var date = Date()
    var language: MorseLanguage
    var level: PracticeLevel
    var mode: PracticeMode
    var correct: Int
    var total: Int
    var duration: TimeInterval

    var score: Int { total == 0 ? 0 : Int((Double(correct) / Double(total) * 100).rounded()) }
}

struct CharacterStat: Codable, Equatable {
    var attempts: Int = 0
    var correct: Int = 0
    var accuracy: Double { attempts == 0 ? 0 : Double(correct) / Double(attempts) }
}

/// Everything included in a backup file.
struct BackupPayload: Codable {
    var version: Int = 1
    var exportedAt = Date()
    var messages: [SavedMessage]
    var sessions: [PracticeSession]
    var characterStats: [String: CharacterStat]
}
