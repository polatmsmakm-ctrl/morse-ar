import SwiftUI

struct HomeView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var saved: SavedMessagesStore
    @EnvironmentObject var router: AppRouter
    @EnvironmentObject var transmitter: MorseTransmitter

    enum Direction: String, CaseIterable, Identifiable {
        case textToMorse, morseToText
        var id: String { rawValue }
        var title: String {
            self == .textToMorse ? L("نص ← مورس", "Text → Morse") : L("مورس ← نص", "Morse → Text")
        }
    }

    @State var direction: Direction = .textToMorse
    @State var language: MorseLanguage = .arabic
    @State var input = ""
    @State var copied = false
    @State var showSaveSheet = false
    @FocusState var inputFocused: Bool

    private var result: TranslationResult {
        direction == .textToMorse
            ? MorseEngine.encode(input, language: language)
            : MorseEngine.decode(input, language: language)
    }

    private var morseForPlayback: String {
        direction == .textToMorse ? result.output : MorseEngine.canonicalMorse(input)
    }

    private var inputDirection: LayoutDirection {
        if direction == .morseToText { return .leftToRight }
        return language == .arabic ? .rightToLeft : .leftToRight
    }

    private var plainText: String {
        direction == .textToMorse ? input : result.output
    }

    var body: some View {
        NavigationStack {
            ScreenScroll {
                header
                controls
                inputCard
                outputCard
                if direction == .textToMorse,
                   let detected = ArabicNormalizer.dominantLanguage(of: input),
                   detected != language, !input.isEmpty {
                    suggestionCard(detected)
                }
            }
            .navigationTitle("MORSE AR")
            .navigationBarTitleDisplayMode(.inline)
            .settingsButton()
            .keyboardDoneButton()
            .sheet(isPresented: $showSaveSheet) {
                EditMessageView(message: SavedMessage(
                    title: String(plainText.prefix(30)),
                    text: plainText,
                    language: language
                ))
            }
        }
        .onAppear {
            language = settings.morseLanguage
            consumePending()
        }
        .onChange(of: router.pendingHomeText?.text) { _, _ in consumePending() }
    }

    private func consumePending() {
        if let p = router.pendingHomeText {
            direction = .textToMorse
            language = p.language
            input = p.text
            router.pendingHomeText = nil
        }
    }

    // MARK: Sections

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "dot.radiowaves.left.and.right")
                .font(.title2)
                .foregroundStyle(Theme.accent)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Theme.accentSoft))
            VStack(alignment: .leading, spacing: 2) {
                Text(L("مترجم مورس", "Morse Translator")).font(.title3.bold())
                Text(language.standardName).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.top, 4)
    }

    private var controls: some View {
        GlassCard {
            VStack(spacing: 12) {
                Picker(L("اللغة", "Language"), selection: $language) {
                    ForEach(MorseLanguage.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                HStack {
                    Picker(L("الاتجاه", "Direction"), selection: $direction) {
                        ForEach(Direction.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    Button {
                        swapDirection()
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .frame(width: 36, height: 32)
                    }
                    .buttonStyle(PillButtonStyle())
                    .accessibilityLabel(L("تبديل", "Swap"))
                }
            }
        }
        .onChange(of: language) { _, _ in Haptics.select() }
        .onChange(of: direction) { _, _ in Haptics.select() }
    }

    private var inputCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: direction == .textToMorse ? L("النص", "Text") : L("رمز مورس", "Morse code"),
                             icon: direction == .textToMorse ? "text.alignleft" : "ellipsis")
                ZStack(alignment: .topLeading) {
                    if input.isEmpty {
                        Text(direction == .textToMorse
                             ? (language == .arabic ? "اكتب رسالتك هنا…" : "Type your message…")
                             : "... --- ...  /  .- .-.")
                            .foregroundStyle(.tertiary)
                            .padding(.top, 8)
                            .padding(.horizontal, 5)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $input)
                        .focused($inputFocused)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 110)
                        .font(direction == .morseToText ? Font.system(.body, design: .monospaced) : Font.body)
                        .environment(\.layoutDirection, inputDirection)
                        .autocorrectionDisabled(direction == .morseToText)
                        .textInputAutocapitalization(direction == .morseToText ? TextInputAutocapitalization.never : TextInputAutocapitalization.sentences)
                }
                if direction == .morseToText {
                    morseInputPad
                }
                HStack {
                    Text("\(input.count)").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        if let s = UIPasteboard.general.string { input = s }
                    } label: {
                        Label(L("لصق", "Paste"), systemImage: "doc.on.clipboard")
                    }
                    .buttonStyle(PillButtonStyle())
                    Button(role: .destructive) {
                        withAnimation { input = "" }
                        Haptics.tap()
                    } label: {
                        Label(L("مسح", "Clear"), systemImage: "trash")
                    }
                    .buttonStyle(PillButtonStyle())
                    .disabled(input.isEmpty)
                }
            }
        }
    }

    /// Quick buttons for typing Morse in the app.
    private var morseInputPad: some View {
        HStack(spacing: 8) {
            padButton("•") { input.append(".") }
            padButton("−") { input.append("-") }
            padButton(L("حرف", "Letter")) { input.append(" ") }
            padButton(L("كلمة", "Word")) { input.append(" / ") }
            padButton("⌫") { if !input.isEmpty { input.removeLast() } }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func padButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
            Haptics.tap()
        } label: {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 40)
        }
        .buttonStyle(PillButtonStyle())
    }

    private var outputCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: direction == .textToMorse ? L("رمز مورس", "Morse code") : L("النص", "Text"),
                             icon: "sparkles")
                Group {
                    if result.output.isEmpty {
                        Text(L("ستظهر الترجمة هنا مباشرة أثناء الكتابة.", "The translation appears here while you type."))
                            .foregroundStyle(.secondary)
                    } else if direction == .textToMorse {
                        HighlightedMorseText(morse: result.output,
                                             highlightIndex: transmitter.morse == result.output ? transmitter.currentLetterIndex : nil)
                            .textSelection(.enabled)
                    } else {
                        Text(result.output)
                            .font(.title3)
                            .textSelection(.enabled)
                            .environment(\.layoutDirection, language == .arabic ? .rightToLeft : .leftToRight)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.easeOut(duration: 0.15), value: result.output)

                if result.hasWarnings || !result.notes.isEmpty {
                    TranslationWarnings(result: result, language: language) {
                        language = language.other
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button {
                            UIPasteboard.general.string = result.output
                            Haptics.success()
                            withAnimation { copied = true }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { withAnimation { copied = false } }
                        } label: {
                            Label(copied ? L("تم النسخ", "Copied") : L("نسخ", "Copy"),
                                  systemImage: copied ? "checkmark" : "doc.on.doc")
                        }
                        .buttonStyle(PillButtonStyle(prominent: true))

                        ShareLink(item: result.output) {
                            Label(L("مشاركة", "Share"), systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(PillButtonStyle())

                        Button {
                            if transmitter.state != .idle && transmitter.morse == MorseEngine.canonicalMorse(morseForPlayback) {
                                transmitter.stop()
                            } else {
                                transmitter.play(morse: morseForPlayback, timing: settings.timing,
                                                 channels: .init(sound: true), frequency: settings.frequency,
                                                 volume: settings.volume, torchLevel: settings.torchLevel)
                            }
                        } label: {
                            Label(transmitter.state != .idle ? L("إيقاف", "Stop") : L("تشغيل", "Play"),
                                  systemImage: transmitter.state != .idle ? "stop.fill" : "play.fill")
                        }
                        .buttonStyle(PillButtonStyle())

                        Button {
                            router.transmit(plainText, language: language)
                        } label: {
                            Label(L("إرسال بالضوء", "Flash it"), systemImage: "flashlight.on.fill")
                        }
                        .buttonStyle(PillButtonStyle())

                        Button {
                            showSaveSheet = true
                        } label: {
                            Label(L("حفظ", "Save"), systemImage: "bookmark")
                        }
                        .buttonStyle(PillButtonStyle())
                    }
                }
                .disabled(result.output.isEmpty)
                .opacity(result.output.isEmpty ? 0.5 : 1)
            }
        }
    }

    private func suggestionCard(_ detected: MorseLanguage) -> some View {
        GlassCard {
            HStack {
                Image(systemName: "lightbulb").foregroundStyle(Theme.warning)
                Text(L("يبدو أن النص ", "This text looks ") + detected.title)
                    .font(.subheadline)
                Spacer()
                Button(L("تبديل", "Switch")) { language = detected }
                    .buttonStyle(PillButtonStyle(prominent: true))
            }
        }
    }

    private func swapDirection() {
        let out = result.output
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            direction = direction == .textToMorse ? .morseToText : .textToMorse
            input = out
        }
    }
}
