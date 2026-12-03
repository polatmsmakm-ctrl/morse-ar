import SwiftUI
import UIKit

// MARK: - Colors

enum KBColor {
    static let accent = Color(red: 0.18, green: 0.90, blue: 0.77)

    static func keyFill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(white: 0.27) : Color.white
    }
    static func functionFill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(white: 0.16) : Color(red: 0.68, green: 0.70, blue: 0.74)
    }
    static func pressedFill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(white: 0.42) : Color(white: 0.82)
    }
    static func background(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.04, green: 0.05, blue: 0.06) : Color(red: 0.82, green: 0.84, blue: 0.87)
    }
}

enum KeyKind { case character, function, accent }

// MARK: - Key button

/// A keyboard key with press highlight, optional long-press and optional auto-repeat.
struct KeyButton<Content: View>: View {
    var kind: KeyKind = .character
    var height: CGFloat
    var repeats = false
    var onTap: () -> Void
    var onLongPress: (() -> Void)? = nil
    /// Called for each auto-repeat; the argument is the repeat count.
    var onRepeat: ((Int) -> Void)? = nil
    @ViewBuilder var content: Content

    @Environment(\.colorScheme) var scheme
    @State var pressed = false
    @State var handled = false
    @State var timerTask: Task<Void, Never>?

    var body: some View {
        content
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .foregroundStyle(kind == .accent ? Color.black : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(fill)
                    .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.25), radius: 0, x: 0, y: 1)
            )
            .scaleEffect(pressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        handled = false
                        startTimers()
                    }
                    .onEnded { _ in
                        timerTask?.cancel()
                        timerTask = nil
                        if !handled { onTap() }
                        pressed = false
                        handled = false
                    }
            )
    }

    private var fill: Color {
        if pressed { return kind == .accent ? KBColor.accent.opacity(0.7) : KBColor.pressedFill(scheme) }
        switch kind {
        case .character: return KBColor.keyFill(scheme)
        case .function: return KBColor.functionFill(scheme)
        case .accent: return KBColor.accent
        }
    }

    private func startTimers() {
        if repeats, let onRepeat {
            timerTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 420_000_000)
                var count = 0
                while !Task.isCancelled {
                    count += 1
                    if count == 1 { onTap() } else { onRepeat(count) }
                    handled = true
                    try? await Task.sleep(nanoseconds: count > 12 ? 160_000_000 : 85_000_000)
                }
            }
        } else if let onLongPress {
            timerTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                guard !Task.isCancelled else { return }
                handled = true
                onLongPress()
            }
        }
    }
}

// MARK: - Space bar with cursor dragging

struct SpaceBar: View {
    @ObservedObject var model: KeyboardModel
    var title: String

    @Environment(\.colorScheme) var scheme
    @State var pressed = false
    @State var cursorMode = false
    @State var lastStep = 0

    var body: some View {
        Text(cursorMode ? "◀︎ ▶︎" : title)
            .font(.system(size: 15))
            .frame(maxWidth: .infinity)
            .frame(height: model.keyHeight)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(pressed ? KBColor.pressedFill(scheme) : KBColor.keyFill(scheme))
                    .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.25), radius: 0, x: 0, y: 1)
            )
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        pressed = true
                        let dx = value.translation.width
                        if !cursorMode && abs(dx) > 14 {
                            cursorMode = true
                            lastStep = 0
                        }
                        if cursorMode {
                            let step = Int(dx / 11)
                            if step != lastStep {
                                // Visual direction: in Arabic text, moving right goes backwards.
                                let delta = step - lastStep
                                model.moveCursor(by: model.uiArabic ? -delta : delta)
                                lastStep = step
                            }
                        }
                    }
                    .onEnded { _ in
                        if !cursorMode { model.space() }
                        pressed = false
                        cursorMode = false
                        lastStep = 0
                    }
            )
            .accessibilityLabel("space")
    }
}

// MARK: - Globe key (system input mode list)

struct GlobeKey: UIViewRepresentable {
    weak var controller: UIInputViewController?

    func makeUIView(context: Context) -> UIButton {
        let b = UIButton(type: .system)
        b.setImage(UIImage(systemName: "globe"), for: .normal)
        b.tintColor = .label
        if let controller {
            b.addTarget(controller, action: #selector(UIInputViewController.handleInputModeList(from:with:)), for: .allTouchEvents)
        }
        return b
    }

    func updateUIView(_ uiView: UIButton, context: Context) {}
}

// MARK: - Root

struct KeyboardRootView: View {
    @ObservedObject var model: KeyboardModel
    @Environment(\.colorScheme) var scheme

    var body: some View {
        VStack(spacing: 0) {
            TopStrip(model: model)
                .frame(height: 44)
            ZStack {
                switch model.mode {
                case .letters:
                    LettersPad(model: model, typingIntoBuffer: false)
                case .morse:
                    MorsePad(model: model)
                case .translate:
                    if model.translateDirection == .textToMorse {
                        LettersPad(model: model, typingIntoBuffer: true)
                    } else {
                        MorsePad(model: model)
                    }
                }
                if model.showSettings {
                    KeyboardSettingsPanel(model: model)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 6)
        }
        .frame(height: model.totalHeight)
        .background(KBColor.background(scheme))
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - Top strip

struct TopStrip: View {
    @ObservedObject var model: KeyboardModel

    var body: some View {
        HStack(spacing: 6) {
            modeSwitcher
            Divider().frame(height: 24)
            Group {
                if let alts = model.alternates {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(alts, id: \.self) { a in
                                Button {
                                    model.chooseAlternate(a)
                                } label: {
                                    Text(a).font(.system(size: 20))
                                        .frame(minWidth: 34, minHeight: 32)
                                        .background(RoundedRectangle(cornerRadius: 8).fill(KBColor.accent.opacity(0.25)))
                                }
                                .buttonStyle(.plain)
                            }
                            Button {
                                model.alternates = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    preview
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { model.showSettings.toggle() }
            } label: {
                Image(systemName: model.showSettings ? "chevron.down.circle.fill" : "slider.horizontal.3")
                    .font(.system(size: 17))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .foregroundStyle(model.showSettings ? KBColor.accent : Color.secondary)
        }
        .padding(.horizontal, 8)
    }

    private var modeSwitcher: some View {
        HStack(spacing: 2) {
            modeButton(.letters, label: model.layout == .arabic ? "أب" : "Ab")
            modeButton(.morse, label: "•−")
            modeButton(.translate, label: "⇄")
        }
        .padding(2)
        .background(Capsule().fill(Color.primary.opacity(0.08)))
    }

    private func modeButton(_ m: KeyboardMode, label: String) -> some View {
        Button {
            model.setMode(m)
        } label: {
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 36, height: 28)
                .background(Capsule().fill(model.mode == m ? KBColor.accent : Color.clear))
                .foregroundStyle(model.mode == m ? Color.black : Color.primary)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var preview: some View {
        switch model.mode {
        case .letters:
            Text(model.contextTail.isEmpty ? "MORSE AR" : MorseEngine.pretty(MorseEngine.encode(lastWord, language: model.layout).output))
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(model.contextTail.isEmpty ? Color.secondary : KBColor.accent)
                .lineLimit(1)
                .truncationMode(.head)
        case .morse:
            HStack(spacing: 6) {
                languageChip
                if let err = model.flashError, model.liveCode.isEmpty {
                    Text(err).font(.system(size: 13)).foregroundStyle(.red).lineLimit(1)
                } else {
                    Text(model.liveCode.isEmpty ? (model.contextTail.isEmpty ? model.t("اكتب بالنقاط والشرطات", "Type with dots and dashes") : model.contextTail) : MorseEngine.pretty(model.liveCode))
                        .font(.system(size: model.liveCode.isEmpty ? 13 : 18, weight: .semibold, design: model.liveCode.isEmpty ? Font.Design.default : Font.Design.monospaced))
                        .foregroundStyle(model.liveCode.isEmpty ? Color.secondary : KBColor.accent)
                        .lineLimit(1)
                        .truncationMode(.head)
                    if model.prefs.showMorseHints, !model.liveCode.isEmpty {
                        Text("→ " + (model.liveLetter ?? "?"))
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(model.liveLetter == nil ? Color.red : Color.primary)
                    }
                }
            }
        case .translate:
            HStack(spacing: 6) {
                languageChip
                Button {
                    model.setTranslateDirection(model.translateDirection == .textToMorse ? .morseToText : .textToMorse)
                } label: {
                    Text(model.translateDirection == .textToMorse ? model.t("نص→مورس", "Text→Morse") : model.t("مورس→نص", "Morse→Text"))
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 8).frame(height: 26)
                        .background(Capsule().strokeBorder(KBColor.accent, lineWidth: 1))
                }
                .buttonStyle(.plain)
                Text(translatePreview)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(model.translateResult.hasWarnings ? Color.orange : KBColor.accent)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
        }
    }

    private var translatePreview: String {
        if model.translateIsEmpty { return model.t("اكتب ليتم التحويل…", "Type to convert…") }
        let r = model.translateResult
        let out = model.translateDirection == .textToMorse ? MorseEngine.pretty(r.output) : r.output
        if r.hasWarnings {
            let bad = (r.unsupported + r.otherScript + r.unknownCodes).prefix(3).joined(separator: " ")
            return "⚠︎ " + bad + "  " + out
        }
        return out
    }

    private var lastWord: String {
        let parts = model.contextTail.split(separator: " ")
        return parts.last.map { String($0) } ?? ""
    }

    private var languageChip: some View {
        Button {
            model.setMorseLanguage(model.prefs.morseLanguage.other)
        } label: {
            Text(model.prefs.morseLanguage == .arabic ? "ع" : "EN")
                .font(.system(size: 12, weight: .bold))
                .frame(width: 30, height: 26)
                .background(Capsule().fill(KBColor.accent.opacity(0.22)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Morse language")
    }
}

// MARK: - Letters

struct LettersPad: View {
    @ObservedObject var model: KeyboardModel
    var typingIntoBuffer: Bool

    private var rows: [[String]] {
        switch model.page {
        case .letters: return model.layout == .arabic ? KeyboardLayouts.arabicRows : KeyboardLayouts.englishRows
        case .numbers: return model.layout == .arabic ? KeyboardLayouts.arabicNumberRows : KeyboardLayouts.numberRows
        case .symbols: return KeyboardLayouts.symbolRows
        }
    }

    var body: some View {
        VStack(spacing: model.rowSpacing) {
            keyRow(rows[0])
            keyRow(rows[1])
                .padding(.horizontal, model.layout == .english && model.page == .letters ? 16 : 0)
            HStack(spacing: 5) {
                leftOfThirdRow
                keyRow(rows[2])
                KeyButton(kind: .function, height: model.keyHeight, repeats: true, onTap: {
                    model.backspace()
                }, onRepeat: { count in
                    model.backspace(wordMode: count > 10)
                }) {
                    Image(systemName: "delete.left").font(.system(size: 18))
                }
                .frame(width: model.page == .letters ? 46 : 54)
            }
            bottomRow
        }
        .environment(\.layoutDirection, model.layout == .arabic && model.page == .letters ? .rightToLeft : .leftToRight)
    }

    @ViewBuilder
    private var leftOfThirdRow: some View {
        if model.page == .letters {
            if model.layout == .english {
                KeyButton(kind: .function, height: model.keyHeight, onTap: { model.tapShift() }, onLongPress: { model.lockShift() }) {
                    Image(systemName: model.shift == .locked ? "capslock.fill" : (model.shift == .on ? "shift.fill" : "shift"))
                        .font(.system(size: 18))
                }
                .frame(width: 46)
            }
        } else {
            KeyButton(kind: .function, height: model.keyHeight, onTap: { model.toggleSymbols() }) {
                Text(model.page == .symbols ? "123" : "#+=").font(.system(size: 15))
            }
            .frame(width: 54)
        }
    }

    private func keyRow(_ keys: [String]) -> some View {
        HStack(spacing: 5) {
            ForEach(Array(keys.enumerated()), id: \.offset) { item in
                let key = item.element
                KeyButton(kind: .character, height: model.keyHeight, onTap: {
                    model.typeKey(key)
                }, onLongPress: KeyboardLayouts.alternates[key] == nil ? nil : {
                    model.showAlternates(for: key)
                }) {
                    Text(displayed(key))
                        .font(.system(size: model.layout == .arabic && model.page == .letters ? 21 : 22))
                        .minimumScaleFactor(0.6)
                }
            }
        }
    }

    private func displayed(_ key: String) -> String {
        if model.layout == .english && model.page == .letters && model.shift != .off { return key.uppercased() }
        return key
    }

    private var bottomRow: some View {
        HStack(spacing: 5) {
            KeyButton(kind: .function, height: model.keyHeight, onTap: { model.togglePage() }) {
                Text(model.page == .letters ? "123" : (model.layout == .arabic ? "أبج" : "ABC")).font(.system(size: 15))
            }
            .frame(width: 50)

            if let vc = model.host?.keyboardViewController, model.host?.needsInputModeSwitchKey == true {
                GlobeKey(controller: vc)
                    .frame(width: 40, height: model.keyHeight)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.12)))
            }

            KeyButton(kind: .function, height: model.keyHeight, onTap: { model.toggleLayout() }) {
                Text(model.layout == .arabic ? "EN" : "ع").font(.system(size: 15, weight: .semibold))
            }
            .frame(width: 40)

            SpaceBar(model: model, title: model.layout == .arabic ? "مسافة" : "space")

            if typingIntoBuffer {
                KeyButton(kind: .accent, height: model.keyHeight, onTap: { model.insertTranslation() }) {
                    Text(model.t("إدراج", "insert")).font(.system(size: 15, weight: .semibold))
                }
                .frame(width: 84)
            } else {
                KeyButton(kind: model.returnTitle.isEmpty ? .function : .accent, height: model.keyHeight, onTap: { model.returnKey() }) {
                    if model.returnTitle.isEmpty {
                        Image(systemName: "return").font(.system(size: 18))
                    } else {
                        Text(model.returnTitle).font(.system(size: 15, weight: .semibold))
                    }
                }
                .frame(width: 84)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - Morse pad

struct MorsePad: View {
    @ObservedObject var model: KeyboardModel

    var body: some View {
        VStack(spacing: model.rowSpacing) {
            if model.mode == .translate {
                composerStrip
            }
            HStack(spacing: 8) {
                KeyButton(kind: .character, height: padHeight, onTap: { model.dot() }) {
                    Circle().fill(KBColor.accent).frame(width: 18, height: 18)
                }
                .accessibilityLabel("dot")
                KeyButton(kind: .character, height: padHeight, onTap: { model.dash() }) {
                    Capsule().fill(KBColor.accent).frame(width: 54, height: 18)
                }
                .accessibilityLabel("dash")
            }
            HStack(spacing: 6) {
                KeyButton(kind: .function, height: model.keyHeight, onTap: { model.letterGap() }) {
                    labelStack("␣", model.t("حرف", "letter"))
                }
                KeyButton(kind: .function, height: model.keyHeight, onTap: { model.wordGap() }) {
                    labelStack("/", model.t("كلمة", "word"))
                }
                KeyButton(kind: .function, height: model.keyHeight, onTap: { model.clearAll() }) {
                    labelStack("⌧", model.t("مسح الكل", "clear"))
                }
                KeyButton(kind: .function, height: model.keyHeight, repeats: true, onTap: {
                    model.backspace()
                }, onRepeat: { count in
                    model.backspace(wordMode: count > 10)
                }) {
                    Image(systemName: "delete.left").font(.system(size: 18))
                }
            }
            HStack(spacing: 5) {
                if let vc = model.host?.keyboardViewController, model.host?.needsInputModeSwitchKey == true {
                    GlobeKey(controller: vc)
                        .frame(width: 40, height: model.keyHeight)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.12)))
                }
                SpaceBar(model: model, title: model.t("مسافة", "space"))
                if model.mode == .translate {
                    KeyButton(kind: .accent, height: model.keyHeight, onTap: { model.insertTranslation() }) {
                        Text(model.t("إدراج", "insert")).font(.system(size: 15, weight: .semibold))
                    }
                    .frame(width: 84)
                } else {
                    KeyButton(kind: model.returnTitle.isEmpty ? .function : .accent, height: model.keyHeight, onTap: { model.returnKey() }) {
                        if model.returnTitle.isEmpty {
                            Image(systemName: "return").font(.system(size: 18))
                        } else {
                            Text(model.returnTitle).font(.system(size: 15, weight: .semibold))
                        }
                    }
                    .frame(width: 84)
                }
            }
        }
    }

    private var padHeight: CGFloat {
        model.keyHeight * (model.mode == .translate ? 1.6 : 2.0)
    }

    private var composerStrip: some View {
        Text(model.composer.isEmpty ? model.t("مورس → نص: اضغط إدراج عند الانتهاء", "Morse → text: tap insert when done") : MorseEngine.pretty(model.composer.buffer))
            .font(.system(size: 13, design: .monospaced))
            .foregroundStyle(model.composer.isEmpty ? Color.secondary : Color.primary)
            .lineLimit(1)
            .truncationMode(.head)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: model.keyHeight * 0.4)
    }

    private func labelStack(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: 0) {
            Text(symbol).font(.system(size: 16, weight: .semibold))
            Text(title).font(.system(size: 10))
        }
    }
}

// MARK: - In-keyboard settings

struct KeyboardSettingsPanel: View {
    @ObservedObject var model: KeyboardModel
    @Environment(\.colorScheme) var scheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                toggle(model.t("اهتزاز", "Haptics"), isOn: model.prefs.haptics) { v in model.updatePrefs { $0.haptics = v } }
                toggle(model.t("صوت مورس", "Morse sound"), isOn: model.prefs.sound) { v in model.updatePrefs { $0.sound = v } }
                toggle(model.t("فاصل حروف تلقائي", "Auto letter gap"), isOn: model.prefs.autoLetterGap) { v in model.updatePrefs { $0.autoLetterGap = v } }
                toggle(model.t("تلميح الحرف", "Letter hint"), isOn: model.prefs.showMorseHints) { v in model.updatePrefs { $0.showMorseHints = v } }
                HStack {
                    Text(model.t("لغة مورس", "Morse language")).font(.system(size: 14))
                    Spacer()
                    Picker("", selection: Binding(get: { model.prefs.morseLanguage }, set: { model.setMorseLanguage($0) })) {
                        Text("عربي").tag(MorseLanguage.arabic)
                        Text("English").tag(MorseLanguage.english)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 160)
                }
                if !model.fullAccess {
                    Text(model.t("الاهتزاز والصوت ومزامنة إعدادات التطبيق تحتاج \"السماح بالوصول الكامل\" من الإعدادات. الكيبورد لا يرسل ولا يحفظ أي نص.",
                                 "Haptics, sound and syncing app settings need \"Allow Full Access\" in Settings. The keyboard never sends or stores text."))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(KBColor.background(scheme))
                .shadow(color: .black.opacity(0.3), radius: 8)
        )
    }

    private func toggle(_ title: String, isOn: Bool, set: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: set)) {
            Text(title).font(.system(size: 14))
        }
        .tint(KBColor.accent)
    }
}
