import SwiftUI
import Charts

struct PracticeSetupView: View {
    let level: PracticeLevel
    @EnvironmentObject var settings: AppSettings
    @State var language: MorseLanguage = .arabic
    @State var mode: PracticeMode = .read
    @State var count = 10
    @State var didLoad = false

    var body: some View {
        ScreenScroll {
            GlassCard {
                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(text: level.title, icon: level.icon)
                    Text(level.subtitle).font(.subheadline).foregroundStyle(.secondary)
                    Picker(L("اللغة", "Language"), selection: $language) {
                        ForEach(MorseLanguage.allCases) { Text($0.standardName).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Picker(L("عدد الأسئلة", "Questions"), selection: $count) {
                        Text("10").tag(10)
                        Text("20").tag(20)
                        Text("30").tag(30)
                    }
                    .pickerStyle(.segmented)
                }
            }
            ForEach(PracticeMode.allCases) { m in
                NavigationLink {
                    PracticeView(config: PracticeConfig(language: language, level: level, mode: m, count: count))
                } label: {
                    GlassCard {
                        HStack(spacing: 12) {
                            Image(systemName: m.icon)
                                .font(.title3)
                                .foregroundStyle(Theme.accent)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Theme.accentSoft))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(m.title).font(.headline)
                                Text(m.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "play.circle.fill").font(.title2).foregroundStyle(Theme.accent)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle(level.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !didLoad {
                language = settings.morseLanguage
                didLoad = true
            }
        }
    }
}

struct PracticeView: View {
    let config: PracticeConfig

    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var progress: ProgressStore
    @EnvironmentObject var transmitter: MorseTransmitter
    @Environment(\.dismiss) var dismiss

    @State var questions: [PracticeQuestion] = []
    @State var index = 0
    @State var correct = 0
    @State var selected: String? = nil
    @State var typed = ""
    @State var tapped = ""
    @State var answeredCorrectly: Bool? = nil
    @State var startDate = Date()
    @State var finished = false
    @FocusState var typingFocused: Bool

    private var current: PracticeQuestion? {
        questions.indices.contains(index) ? questions[index] : nil
    }

    var body: some View {
        ScreenScroll {
            if finished {
                summary
            } else if let q = current {
                header
                questionCard(q)
                answerArea(q)
                if answeredCorrectly != nil {
                    feedback(q)
                }
            }
        }
        .navigationTitle(config.mode.title + " • " + config.level.title)
        .navigationBarTitleDisplayMode(.inline)
        .keyboardDoneButton()
        .onAppear {
            if questions.isEmpty { restart() }
        }
        .onDisappear { transmitter.stop() }
    }

    // MARK: Parts

    private var header: some View {
        VStack(spacing: 8) {
            HStack {
                Text("\(index + 1) / \(questions.count)").font(.subheadline.monospacedDigit())
                Spacer()
                Label("\(correct)", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Theme.accent)
            }
            ProgressView(value: Double(index), total: Double(max(1, questions.count)))
                .tint(Theme.accent)
        }
    }

    @ViewBuilder
    private func questionCard(_ q: PracticeQuestion) -> some View {
        GlassCard {
            VStack(spacing: 16) {
                switch config.mode {
                case .read:
                    Text(L("ما معنى هذا الرمز؟", "What does this code mean?"))
                        .font(.subheadline).foregroundStyle(.secondary)
                    codeView(q.code)
                case .listen:
                    Text(L("استمع ثم أجب", "Listen, then answer"))
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button {
                        play(q)
                    } label: {
                        Image(systemName: transmitter.state == .idle ? "play.circle.fill" : "speaker.wave.3.fill")
                            .font(.system(size: 64))
                            .foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                    if answeredCorrectly != nil { codeView(q.code) }
                case .send:
                    Text(L("أرسل هذا بالنقاط والشرطات", "Send this with dots and dashes"))
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text(q.text)
                        .font(.system(size: 52, weight: .bold))
                        .minimumScaleFactor(0.4)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func codeView(_ code: String) -> some View {
        VStack(spacing: 10) {
            ForEach(Array(MorseEngine.tokenize(code).words.enumerated()), id: \.offset) { w in
                HStack(spacing: 14) {
                    ForEach(Array(w.element.enumerated()), id: \.offset) { l in
                        MorseGlyph(code: l.element, dotSize: 12)
                    }
                }
            }
            Text(MorseEngine.pretty(code))
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder
    private func answerArea(_ q: PracticeQuestion) -> some View {
        if config.mode == .send {
            GlassCard {
                VStack(spacing: 12) {
                    Text(tapped.isEmpty ? " " : MorseEngine.pretty(tapped))
                        .font(.system(.title3, design: .monospaced))
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .environment(\.layoutDirection, .leftToRight)
                    HStack(spacing: 10) {
                        sendKey("•") { tapped.append("."); tone(dash: false) }
                        sendKey("−") { tapped.append("-"); tone(dash: true) }
                    }
                    HStack(spacing: 10) {
                        sendKey(L("حرف", "Letter"), small: true) { if !tapped.isEmpty && !tapped.hasSuffix(" ") { tapped.append(" ") } }
                        sendKey(L("كلمة", "Word"), small: true) { if !tapped.isEmpty { tapped = tapped.trimmingCharacters(in: .whitespaces) + " / " } }
                        sendKey("⌫", small: true) { if !tapped.isEmpty { tapped.removeLast() } }
                    }
                    Button {
                        check(q, answer: tapped, isMorse: true)
                    } label: {
                        Text(L("تحقق", "Check")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PillButtonStyle(prominent: true))
                    .disabled(tapped.isEmpty || answeredCorrectly != nil)
                }
                .environment(\.layoutDirection, .leftToRight)
            }
        } else if let options = q.options {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(options, id: \.self) { o in
                    Button {
                        selected = o
                        check(q, answer: o, isMorse: false)
                    } label: {
                        Text(o)
                            .font(.title2.bold())
                            .frame(maxWidth: .infinity, minHeight: 64)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(optionColor(o, q))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(answeredCorrectly != nil)
                }
            }
        } else {
            GlassCard {
                VStack(spacing: 10) {
                    TextField(L("اكتب الإجابة", "Type the answer"), text: $typed)
                        .font(.title3)
                        .focused($typingFocused)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit { if !typed.isEmpty && answeredCorrectly == nil { check(q, answer: typed, isMorse: false) } }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.06)))
                    Button {
                        check(q, answer: typed, isMorse: false)
                    } label: {
                        Text(L("تحقق", "Check")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PillButtonStyle(prominent: true))
                    .disabled(typed.isEmpty || answeredCorrectly != nil)
                }
            }
        }
    }

    private func feedback(_ q: PracticeQuestion) -> some View {
        GlassCard {
            VStack(spacing: 12) {
                Label(answeredCorrectly == true ? L("صحيح!", "Correct!") : L("خطأ", "Not quite"),
                      systemImage: answeredCorrectly == true ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.title3.bold())
                    .foregroundStyle(answeredCorrectly == true ? Theme.accent : Theme.danger)
                if answeredCorrectly == false {
                    Text(q.text).font(.title2.bold())
                    Text(MorseEngine.pretty(q.code))
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(Theme.accent)
                        .environment(\.layoutDirection, .leftToRight)
                }
                HStack {
                    Button {
                        play(q)
                    } label: {
                        Label(L("استمع", "Listen"), systemImage: "speaker.wave.2.fill")
                    }
                    .buttonStyle(PillButtonStyle())
                    Button {
                        next()
                    } label: {
                        Label(index + 1 < questions.count ? L("التالي", "Next") : L("النتيجة", "Results"),
                              systemImage: "arrow.forward")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PillButtonStyle(prominent: true))
                }
            }
        }
    }

    private var summary: some View {
        let score = questions.isEmpty ? 0 : Int((Double(correct) / Double(questions.count) * 100).rounded())
        return VStack(spacing: 16) {
            GlassCard {
                VStack(spacing: 12) {
                    Image(systemName: score >= 80 ? "trophy.fill" : (score >= 50 ? "hand.thumbsup.fill" : "arrow.clockwise.circle.fill"))
                        .font(.system(size: 56))
                        .foregroundStyle(Theme.accent)
                    Text("\(score)%").font(.system(size: 54, weight: .bold).monospacedDigit())
                    Text(L("\(correct) من \(questions.count) إجابات صحيحة", "\(correct) of \(questions.count) correct"))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            HStack(spacing: 12) {
                Button {
                    restart()
                } label: {
                    Label(L("مرة أخرى", "Again"), systemImage: "arrow.clockwise").frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle())
                Button {
                    dismiss()
                } label: {
                    Label(L("تم", "Done"), systemImage: "checkmark").frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle(prominent: true))
            }
        }
    }

    // MARK: Logic

    private func restart() {
        let weak = progress.weakest(language: config.language).map { $0.0 }
        questions = PracticeEngine.makeQuestions(config: config, weak: weak)
        index = 0
        correct = 0
        finished = false
        startDate = Date()
        resetAnswer()
        autoPlayIfNeeded()
    }

    private func resetAnswer() {
        selected = nil
        typed = ""
        tapped = ""
        answeredCorrectly = nil
    }

    private func check(_ q: PracticeQuestion, answer: String, isMorse: Bool) {
        let ok = isMorse
            ? PracticeEngine.morseMatches(answer, q.code)
            : PracticeEngine.matches(answer, q.text, language: config.language)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            answeredCorrectly = ok
        }
        if ok { correct += 1; Haptics.success() } else { Haptics.error() }
        let letters = Array(PracticeEngine.normalize(q.text, config.language).replacingOccurrences(of: " ", with: ""))
        for ch in Set(letters) {
            progress.record(character: String(ch), language: config.language, correct: ok)
        }
        typingFocused = false
    }

    private func next() {
        transmitter.stop()
        if index + 1 < questions.count {
            withAnimation { index += 1 }
            resetAnswer()
            autoPlayIfNeeded()
        } else {
            progress.add(PracticeSession(language: config.language, level: config.level, mode: config.mode,
                                         correct: correct, total: questions.count,
                                         duration: Date().timeIntervalSince(startDate)))
            withAnimation { finished = true }
        }
    }

    private func autoPlayIfNeeded() {
        guard config.mode == .listen, let q = current else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { play(q) }
    }

    private func play(_ q: PracticeQuestion) {
        transmitter.preview(code: q.code, timing: settings.timing, frequency: settings.frequency, volume: settings.volume)
    }

    private func tone(dash: Bool) {
        Haptics.tap()
    }

    private func optionColor(_ o: String, _ q: PracticeQuestion) -> Color {
        guard answeredCorrectly != nil else { return Color.primary.opacity(0.07) }
        if o == q.text { return Theme.accent.opacity(0.35) }
        if o == selected { return Theme.danger.opacity(0.35) }
        return Color.primary.opacity(0.05)
    }

    private func sendKey(_ title: String, small: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(small ? Font.headline : Font.system(size: 34, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: small ? 44 : 70)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.08)))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Stats

struct StatsView: View {
    @EnvironmentObject var progress: ProgressStore
    @State var language: MorseLanguage = .arabic

    var body: some View {
        ScreenScroll {
            HStack(spacing: 10) {
                tile("\(progress.bestScore)%", L("أفضل نتيجة", "Best"))
                tile("\(progress.averageScore)%", L("المعدل", "Average"))
                tile("\(progress.totalCorrect)/\(progress.totalAnswers)", L("صحيحة", "Correct"))
            }
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(text: L("سجل النتائج", "Score history"), icon: "chart.xyaxis.line")
                    if progress.sessions.isEmpty {
                        Text(L("ابدأ تمريناً لتظهر نتائجك هنا.", "Start a practice to see your scores here."))
                            .foregroundStyle(.secondary)
                    } else {
                        Chart(Array(progress.sessions.suffix(30).enumerated()), id: \.offset) { item in
                            LineMark(x: .value("#", item.offset + 1), y: .value("%", item.element.score))
                                .interpolationMethod(.catmullRom)
                                .foregroundStyle(Theme.accent)
                            PointMark(x: .value("#", item.offset + 1), y: .value("%", item.element.score))
                                .foregroundStyle(Theme.accent)
                        }
                        .chartYScale(domain: 0...100)
                        .frame(height: 180)
                        .environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
            GlassCard {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(text: L("دقة الحروف", "Character accuracy"), icon: "character")
                    Picker("", selection: $language) {
                        ForEach(MorseLanguage.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 54), spacing: 8)], spacing: 8) {
                        ForEach(PracticeEngine.characters(for: language), id: \.self) { c in
                            let s = progress.stat(for: c, language: language)
                            VStack(spacing: 2) {
                                Text(c).font(.title3.bold())
                                Text(s.attempts == 0 ? "—" : "\(Int(s.accuracy * 100))%")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(RoundedRectangle(cornerRadius: 10).fill(color(for: s)))
                        }
                    }
                }
            }
            if !progress.sessions.isEmpty {
                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: L("آخر الجلسات", "Recent sessions"), icon: "clock")
                        ForEach(Array(progress.sessions.suffix(15).reversed())) { s in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(s.level.title) • \(s.mode.title) • \(s.language.title)").font(.subheadline)
                                    Text(s.date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("\(s.score)%").font(.headline.monospacedDigit())
                                    .foregroundStyle(s.score >= 80 ? Theme.accent : (s.score >= 50 ? Theme.warning : Theme.danger))
                            }
                            Divider()
                        }
                    }
                }
            }
        }
        .navigationTitle(L("التقدم", "Progress"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func tile(_ value: String, _ title: String) -> some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(value).font(.title3.bold().monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func color(for s: CharacterStat) -> Color {
        guard s.attempts > 0 else { return Color.primary.opacity(0.05) }
        if s.accuracy >= 0.8 { return Theme.accent.opacity(0.30) }
        if s.accuracy >= 0.5 { return Theme.warning.opacity(0.30) }
        return Theme.danger.opacity(0.30)
    }
}
