import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// Small JSON file persistence in the app's Documents folder.
enum JSONStorage {
    static var directory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static func load<T: Decodable>(_ type: T.Type, from file: String) -> T? {
        let url = directory.appendingPathComponent(file)
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(type, from: data)
    }

    static func save<T: Encodable>(_ value: T, to file: String) {
        let url = directory.appendingPathComponent(file)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
    }
}

@MainActor
final class SavedMessagesStore: ObservableObject {
    @Published private(set) var messages: [SavedMessage] = []
    private let file = "saved-messages.json"

    init() {
        messages = JSONStorage.load([SavedMessage].self, from: file) ?? []
    }

    var sorted: [SavedMessage] {
        messages.sorted {
            if $0.isFavorite != $1.isFavorite { return $0.isFavorite }
            return $0.updatedAt > $1.updatedAt
        }
    }

    func filtered(_ query: String) -> [SavedMessage] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return sorted }
        return sorted.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.text.localizedCaseInsensitiveContains(q)
        }
    }

    func upsert(_ message: SavedMessage) {
        var m = message
        m.updatedAt = Date()
        if let i = messages.firstIndex(where: { $0.id == m.id }) {
            messages[i] = m
        } else {
            messages.append(m)
        }
        persist()
    }

    func delete(_ message: SavedMessage) {
        messages.removeAll { $0.id == message.id }
        persist()
    }

    func toggleFavorite(_ message: SavedMessage) {
        guard let i = messages.firstIndex(where: { $0.id == message.id }) else { return }
        messages[i].isFavorite.toggle()
        persist()
    }

    func replaceAll(_ list: [SavedMessage]) {
        messages = list
        persist()
    }

    private func persist() { JSONStorage.save(messages, to: file) }
}

@MainActor
final class ProgressStore: ObservableObject {
    @Published private(set) var sessions: [PracticeSession] = []
    @Published private(set) var characterStats: [String: CharacterStat] = [:]

    private let sessionsFile = "practice-sessions.json"
    private let statsFile = "character-stats.json"

    init() {
        sessions = JSONStorage.load([PracticeSession].self, from: sessionsFile) ?? []
        characterStats = JSONStorage.load([String: CharacterStat].self, from: statsFile) ?? [:]
    }

    func record(character: String, language: MorseLanguage, correct: Bool) {
        let key = "\(language.rawValue):\(character)"
        var s = characterStats[key] ?? CharacterStat()
        s.attempts += 1
        if correct { s.correct += 1 }
        characterStats[key] = s
        JSONStorage.save(characterStats, to: statsFile)
    }

    func stat(for character: String, language: MorseLanguage) -> CharacterStat {
        characterStats["\(language.rawValue):\(character)"] ?? CharacterStat()
    }

    func add(_ session: PracticeSession) {
        sessions.append(session)
        JSONStorage.save(sessions, to: sessionsFile)
    }

    func reset() {
        sessions = []
        characterStats = [:]
        JSONStorage.save(sessions, to: sessionsFile)
        JSONStorage.save(characterStats, to: statsFile)
    }

    func replaceAll(sessions: [PracticeSession], stats: [String: CharacterStat]) {
        self.sessions = sessions
        self.characterStats = stats
        JSONStorage.save(sessions, to: sessionsFile)
        JSONStorage.save(stats, to: statsFile)
    }

    var totalAnswers: Int { sessions.reduce(0) { $0 + $1.total } }
    var totalCorrect: Int { sessions.reduce(0) { $0 + $1.correct } }
    var averageScore: Int {
        guard !sessions.isEmpty else { return 0 }
        return sessions.reduce(0) { $0 + $1.score } / sessions.count
    }
    var bestScore: Int { sessions.map(\.score).max() ?? 0 }

    /// Consecutive days (ending today or yesterday) with at least one session.
    var streak: Int {
        let cal = Calendar.current
        let days = Set(sessions.map { cal.startOfDay(for: $0.date) })
        var day = cal.startOfDay(for: Date())
        if !days.contains(day) {
            guard let y = cal.date(byAdding: .day, value: -1, to: day), days.contains(y) else { return 0 }
            day = y
        }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    /// Characters with the lowest accuracy (at least 2 attempts).
    func weakest(language: MorseLanguage, limit: Int = 6) -> [(String, CharacterStat)] {
        let prefix = "\(language.rawValue):"
        return characterStats
            .filter { $0.key.hasPrefix(prefix) && $0.value.attempts >= 2 }
            .map { (String($0.key.dropFirst(prefix.count)), $0.value) }
            .sorted { $0.1.accuracy < $1.1.accuracy }
            .prefix(limit)
            .map { $0 }
    }
}

/// JSON document used for backup export / import through the Files app.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var payload: BackupPayload

    init(payload: BackupPayload) { self.payload = payload }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        payload = try BackupDocument.decode(data)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: try BackupDocument.encode(payload))
    }

    static func encode(_ payload: BackupPayload) throws -> Data {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try e.encode(payload)
    }

    static func decode(_ data: Data) throws -> BackupPayload {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return try d.decode(BackupPayload.self, from: data)
    }
}
