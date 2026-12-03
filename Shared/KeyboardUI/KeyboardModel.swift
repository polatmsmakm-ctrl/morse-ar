import SwiftUI
import UIKit

/// The object that receives text from the keyboard UI.
/// Implemented by the real keyboard extension (text document proxy) and by the
/// in-app preview.
@MainActor
protocol KeyboardHost: AnyObject {
    func insertText(_ text: String)
    func deleteBackward(count: Int)
    func moveCursor(by offset: Int)
    var contextBeforeInput: String? { get }
    var returnKeyType: UIReturnKeyType { get }
    var autocapitalization: UITextAutocapitalizationType { get }
    var hasFullAccess: Bool { get }
    var needsInputModeSwitchKey: Bool { get }
    var keyboardViewController: UIInputViewController? { get }
    func savePreferences(_ prefs: KeyboardPreferences)
}

enum LetterPage { case letters, numbers, symbols }
enum ShiftState { case off, on, locked }
enum TranslateDirection: String, CaseIterable { case textToMorse, morseToText }

/// State and behaviour of the custom keyboard (shared by extension and app preview).
@MainActor
final class KeyboardModel: ObservableObject {

    weak var host: KeyboardHost?
    let isPreview: Bool

    @Published var prefs: KeyboardPreferences
    @Published var mode: KeyboardMode
    @Published var layout: MorseLanguage
    @Published var page: LetterPage = .letters
    @Published var shift: ShiftState = .off

    /// Morse mode: code of the letter being typed (inserted when the letter ends).
    @Published var liveCode = ""
    @Published var lastInserted: String?
    @Published var flashError: String?

    /// Translate mode buffers.
    @Published var translateDirection: TranslateDirection = .textToMorse
    @Published var translateText = ""
    @Published var composer: MorseComposer

    @Published var alternates: [String]?
    @Published var showSettings = false
    @Published var compact = false
    @Published var isPad = false
    @Published private(set) var contextTail = ""

    let feedback = KeyboardFeedback()
    private var autoLetterTask: Task<Void, Never>?
    private var lastSpaceTime: Date?

    init(prefs: KeyboardPreferences, isPreview: Bool) {
        self.prefs = prefs
        self.isPreview = isPreview
        self.mode = prefs.defaultMode
        self.layout = prefs.letterLayout
        self.composer = MorseComposer(language: prefs.morseLanguage)
        applyFeedbackPrefs()
    }

    // MARK: Strings

    var uiArabic: Bool { layout == .arabic }
    func t(_ ar: String, _ en: String) -> String { uiArabic ? ar : en }

    var keyHeight: CGFloat { isPad ? 54 : (compact ? 34 : 44) }
    var rowSpacing: CGFloat { compact ? 6 : 10 }
    var totalHeight: CGFloat { 44 + keyHeight * 4 + rowSpacing * 3 + 16 }

    var fullAccess: Bool { isPreview || (host?.hasFullAccess ?? false) }

    // MARK: Preferences

    func apply(prefs newPrefs: KeyboardPreferences, resetMode: Bool) {
        prefs = newPrefs
        composer.language = newPrefs.morseLanguage
        if resetMode {
            mode = newPrefs.defaultMode
            layout = newPrefs.letterLayout
        }
        applyFeedbackPrefs()
    }

    func applyFeedbackPrefs() {
        feedback.hapticsEnabled = prefs.haptics
        feedback.soundEnabled = prefs.sound
        feedback.allowed = isPreview || (host?.hasFullAccess ?? false)
        feedback.configureSession = !isPreview
    }

    func updatePrefs(_ change: (inout KeyboardPreferences) -> Void) {
        var p = prefs
        change(&p)
        prefs = p
        composer.language = p.morseLanguage
        applyFeedbackPrefs()
        host?.savePreferences(p)
    }

    func setMorseLanguage(_ language: MorseLanguage) {
        updatePrefs { $0.morseLanguage = language }
        feedback.keyTap()
    }

    func toggleLayout() {
        layout = layout.other
        page = .letters
        shift = .off
        updatePrefs { $0.letterLayout = layout }
        feedback.keyTap()
    }

    func setMode(_ m: KeyboardMode) {
        guard m != mode else { return }
        commitLiveCode()
        alternates = nil
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { mode = m }
        feedback.keyTap()
    }

    // MARK: Context

    func textDidChange() {
        refreshContext()
        updateAutoShift()
    }

    func refreshContext() {
        let ctx = host?.contextBeforeInput ?? ""
        let lines = ctx.split(separator: "\n", omittingEmptySubsequences: false)
        contextTail = String((lines.last ?? "").suffix(28))
    }

    private func updateAutoShift() {
        guard layout == .english, page == .letters, shift != .locked else { return }
        let autoCap = host?.autocapitalization ?? .sentences
        if autoCap == .none { return }
        shift = TextEditing.shouldAutoCapitalize(before: host?.contextBeforeInput) ? .on : .off
    }

    var returnTitle: String {
        switch host?.returnKeyType ?? .default {
        case .send: return t("إرسال", "send")
        case .search, .google, .yahoo: return t("بحث", "search")
        case .go: return t("انتقال", "go")
        case .done: return t("تم", "done")
        case .next: return t("التالي", "next")
        case .join: return t("انضمام", "join")
        case .route: return t("مسار", "route")
        case .continue: return t("متابعة", "continue")
        default: return ""
        }
    }

    // MARK: Letters

    func typeKey(_ s: String) {
        alternates = nil
        var text = s
        if layout == .english && page == .letters && shift != .off {
            text = s.uppercased()
        }
        if mode == .translate && translateDirection == .textToMorse {
            translateText += text
        } else {
            host?.insertText(text)
        }
        feedback.keyTap()
        if shift == .on { shift = .off }
        refreshContext()
    }

    func showAlternates(for key: String) {
        guard let list = KeyboardLayouts.alternates[key] else { return }
        let base = (layout == .english && shift != .off) ? list.map { $0.uppercased() } : list
        alternates = base
        feedback.strongTap()
    }

    func chooseAlternate(_ s: String) {
        alternates = nil
        if mode == .translate && translateDirection == .textToMorse {
            translateText += s
        } else {
            host?.insertText(s)
        }
        if shift == .on { shift = .off }
        feedback.keyTap()
        refreshContext()
    }

    func tapShift() {
        switch shift {
        case .off: shift = .on
        case .on: shift = .off
        case .locked: shift = .off
        }
        feedback.keyTap()
    }

    func lockShift() {
        shift = .locked
        feedback.strongTap()
    }

    func togglePage() {
        page = page == .letters ? .numbers : .letters
        alternates = nil
        feedback.keyTap()
    }

    func toggleSymbols() {
        page = page == .symbols ? .numbers : .symbols
        feedback.keyTap()
    }

    // MARK: Shared keys

    /// Backspace. `wordMode` deletes a whole word (used after holding the key).
    func backspace(wordMode: Bool = false) {
        alternates = nil
        switch mode {
        case .morse:
            if !liveCode.isEmpty {
                liveCode.removeLast()
                scheduleAutoLetter()
            } else {
                deleteInDocument(wordMode: wordMode)
            }
        case .translate:
            if translateDirection == .textToMorse {
                if !translateText.isEmpty {
                    if wordMode {
                        let n = TextEditing.wordDeletionLength(before: translateText)
                        translateText.removeLast(min(n, translateText.count))
                    } else {
                        translateText.removeLast()
                    }
                } else {
                    deleteInDocument(wordMode: wordMode)
                }
            } else {
                if !composer.deleteLast() { deleteInDocument(wordMode: wordMode) }
            }
        case .letters:
            deleteInDocument(wordMode: wordMode)
        }
        feedback.keyTap()
        refreshContext()
    }

    private func deleteInDocument(wordMode: Bool) {
        let n = wordMode ? TextEditing.wordDeletionLength(before: host?.contextBeforeInput) : 1
        host?.deleteBackward(count: n)
    }

    func space() {
        alternates = nil
        switch mode {
        case .letters:
            // Double space → ". " (English only, like the system keyboard).
            if layout == .english, let last = lastSpaceTime, Date().timeIntervalSince(last) < 0.35,
               let ctx = host?.contextBeforeInput, ctx.hasSuffix(" "), ctx.count >= 2,
               let prev = ctx.dropLast().last, prev.isLetter || prev.isNumber {
                host?.deleteBackward(count: 1)
                host?.insertText(". ")
                lastSpaceTime = nil
            } else {
                host?.insertText(" ")
                lastSpaceTime = Date()
            }
        case .morse:
            commitLiveCode()
            host?.insertText(" ")
        case .translate:
            if translateDirection == .textToMorse {
                translateText += " "
            } else {
                composer.wordBreak()
            }
        }
        feedback.keyTap()
        textDidChange()
    }

    func returnKey() {
        alternates = nil
        switch mode {
        case .morse:
            commitLiveCode()
        case .translate:
            insertTranslation()
        case .letters:
            break
        }
        host?.insertText("\n")
        feedback.keyTap()
        textDidChange()
    }

    func moveCursor(by offset: Int) {
        host?.moveCursor(by: offset)
        feedback.keyTap()
        refreshContext()
    }

    // MARK: Morse (direct typing)

    func dot() {
        alternates = nil
        if mode == .translate {
            composer.appendDot()
        } else {
            liveCode.append(".")
            scheduleAutoLetter()
        }
        feedback.keyTap()
        feedback.dot(frequency: prefs.toneFrequency)
    }

    func dash() {
        alternates = nil
        if mode == .translate {
            composer.appendDash()
        } else {
            liveCode.append("-")
            scheduleAutoLetter()
        }
        feedback.keyTap()
        feedback.dash(frequency: prefs.toneFrequency)
    }

    /// Letter separator: inserts the decoded letter of `liveCode`.
    func letterGap() {
        if mode == .translate {
            composer.letterBreak()
            feedback.keyTap()
            return
        }
        commitLiveCode()
        feedback.keyTap()
    }

    /// Word separator.
    func wordGap() {
        if mode == .translate {
            composer.wordBreak()
            feedback.keyTap()
            return
        }
        commitLiveCode()
        host?.insertText(" ")
        feedback.keyTap()
        refreshContext()
    }

    var liveLetter: String? {
        liveCode.isEmpty ? nil : MorseEngine.character(for: liveCode, language: prefs.morseLanguage)
    }

    /// Inserts the current Morse letter. Unknown codes are never inserted:
    /// the keyboard shows a warning instead.
    func commitLiveCode() {
        autoLetterTask?.cancel()
        autoLetterTask = nil
        guard !liveCode.isEmpty else { return }
        if let ch = MorseEngine.character(for: liveCode, language: prefs.morseLanguage) {
            host?.insertText(ch)
            lastInserted = ch
            flashError = nil
        } else {
            flashError = t("رمز غير معروف: ", "Unknown code: ") + MorseEngine.pretty(liveCode)
            feedback.error()
        }
        liveCode = ""
        refreshContext()
    }

    func clearAll() {
        autoLetterTask?.cancel()
        liveCode = ""
        composer.clear()
        translateText = ""
        flashError = nil
        feedback.strongTap()
    }

    private func scheduleAutoLetter() {
        autoLetterTask?.cancel()
        guard prefs.autoLetterGap, mode == .morse, !liveCode.isEmpty else { return }
        let delay = prefs.autoLetterDelay
        autoLetterTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.commitLiveCode()
        }
    }

    // MARK: Translate mode

    var translateResult: TranslationResult {
        translateDirection == .textToMorse
            ? MorseEngine.encode(translateText, language: prefs.morseLanguage)
            : composer.translation
    }

    var translateIsEmpty: Bool {
        translateDirection == .textToMorse ? translateText.isEmpty : composer.isEmpty
    }

    func insertTranslation() {
        if translateDirection == .textToMorse {
            let out = translateResult.output
            if !out.isEmpty { host?.insertText(out) }
            translateText = ""
        } else {
            let out = composer.commitText
            if !out.isEmpty { host?.insertText(out) }
            composer.clear()
        }
        feedback.strongTap()
        refreshContext()
    }

    func setTranslateDirection(_ d: TranslateDirection) {
        translateDirection = d
        feedback.keyTap()
    }
}
