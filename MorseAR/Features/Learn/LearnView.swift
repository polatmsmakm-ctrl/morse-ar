import SwiftUI
import Charts

struct LearnView: View {
    @EnvironmentObject var progress: ProgressStore
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        NavigationStack {
            ScreenScroll {
                statsHeader

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(text: L("الجداول", "Reference"), icon: "tablecells")
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                            tableLink(L("الحروف الإنجليزية A–Z", "English A–Z"), "textformat.abc", .english)
                            tableLink(L("الحروف العربية", "Arabic alphabet"), "character.textbox", .arabic)
                            tableLink(L("الأرقام", "Numbers"), "number", .digits)
                            tableLink(L("علامات الترقيم", "Punctuation"), "textformat", .punctuation)
                        }
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(text: L("التمارين", "Practice"), icon: "target")
                        ForEach(PracticeLevel.allCases) { level in
                            NavigationLink {
                                PracticeSetupView(level: level)
                            } label: {
                                levelRow(level)
                            }
                            .buttonStyle(.plain)
                        }
                        NavigationLink {
                            PracticeView(config: .random(language: settings.morseLanguage))
                        } label: {
                            HStack {
                                Image(systemName: "dice.fill").foregroundStyle(Theme.accent)
                                Text(L("تحدٍّ عشوائي", "Random challenge")).font(.headline)
                                Spacer()
                                Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Theme.accentSoft))
                        }
                        .buttonStyle(.plain)
                    }
                }

                NavigationLink {
                    StatsView()
                } label: {
                    GlassCard {
                        HStack {
                            Label(L("التقدم وسجل النتائج", "Progress & score history"), systemImage: "chart.line.uptrend.xyaxis")
                            Spacer()
                            Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)

                NavigationLink {
                    ConventionView()
                } label: {
                    GlassCard {
                        HStack {
                            Label(L("عن معايير مورس والتوقيت", "About the conventions & timing"), systemImage: "book")
                            Spacer()
                            Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .navigationTitle(L("التعلّم", "Learn"))
            .navigationBarTitleDisplayMode(.inline)
            .settingsButton()
        }
    }

    private var statsHeader: some View {
        HStack(spacing: 10) {
            statTile("\(progress.streak)", L("أيام متتالية", "Day streak"), "flame.fill")
            statTile("\(progress.averageScore)%", L("المعدل", "Average"), "percent")
            statTile("\(progress.sessions.count)", L("جلسات", "Sessions"), "checkmark.seal.fill")
        }
    }

    private func statTile(_ value: String, _ title: String, _ icon: String) -> some View {
        GlassCard(padding: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: icon).foregroundStyle(Theme.accent)
                Text(value).font(.title2.bold().monospacedDigit())
                Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }
        }
    }

    private func tableLink(_ title: String, _ icon: String, _ table: ReferenceTable) -> some View {
        NavigationLink {
            ReferenceView(table: table)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.title3).foregroundStyle(Theme.accent)
                Text(title).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 70, alignment: .leading)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.06)))
        }
        .buttonStyle(.plain)
    }

    private func levelRow(_ level: PracticeLevel) -> some View {
        HStack(spacing: 12) {
            Image(systemName: level.icon)
                .foregroundStyle(Theme.accent)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Theme.accentSoft))
            VStack(alignment: .leading, spacing: 2) {
                Text(level.title).font(.headline)
                Text(level.subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.forward").foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}

extension PracticeLevel {
    var title: String {
        switch self {
        case .beginner: return L("مبتدئ", "Beginner")
        case .intermediate: return L("متوسط", "Intermediate")
        case .advanced: return L("متقدم", "Advanced")
        }
    }
    var subtitle: String {
        switch self {
        case .beginner: return L("حروف مفردة بخيارات متعددة", "Single letters, multiple choice")
        case .intermediate: return L("حروف وأرقام وكلمات قصيرة", "Letters, numbers and short words")
        case .advanced: return L("كلمات وجمل، كتابة كاملة", "Words and sentences, free typing")
        }
    }
    var icon: String {
        switch self {
        case .beginner: return "1.circle"
        case .intermediate: return "2.circle"
        case .advanced: return "3.circle"
        }
    }
}

extension PracticeMode {
    var title: String {
        switch self {
        case .read: return L("قراءة", "Read")
        case .listen: return L("استماع", "Listen")
        case .send: return L("إرسال", "Send")
        }
    }
    var subtitle: String {
        switch self {
        case .read: return L("ترى الرمز وتكتب المعنى", "See the code, answer the text")
        case .listen: return L("تسمع الرمز وتكتب المعنى", "Hear the code, answer the text")
        case .send: return L("ترى الحرف وتنقر النقاط والشرطات", "See the text, tap dots and dashes")
        }
    }
    var icon: String {
        switch self {
        case .read: return "eye"
        case .listen: return "ear"
        case .send: return "hand.tap"
        }
    }
}

// MARK: - Reference tables

enum ReferenceTable { case english, arabic, digits, punctuation }

struct ReferenceView: View {
    let table: ReferenceTable
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var transmitter: MorseTransmitter
    @State var playing: String? = nil

    private var rows: [(String, String)] {
        switch table {
        case .english: return MorseTables.englishOrder.compactMap { c in MorseTables.english[c].map { (String(c), $0) } }
        case .arabic:
            var r = MorseTables.arabicOrder.compactMap { c in MorseTables.arabic[c].map { (String(c), $0) } }
            r.append((MorseTables.lamAlifText, MorseTables.lamAlifCode))
            return r
        case .digits: return MorseTables.digitOrder.compactMap { c in MorseTables.digits[c].map { (String(c), $0) } }
        case .punctuation:
            var r = MorseTables.punctuationOrder.compactMap { c in MorseTables.punctuation[c].map { (String(c), $0) } }
            r += MorseTables.arabicPunctuation.map { (String($0.key), $0.value) }.sorted { $0.0 < $1.0 }
            return r
        }
    }

    private var title: String {
        switch table {
        case .english: return L("مورس الدولي A–Z", "International Morse A–Z")
        case .arabic: return L("مورس العربي", "Arabic Morse")
        case .digits: return L("الأرقام", "Numbers")
        case .punctuation: return L("علامات الترقيم", "Punctuation")
        }
    }

    var body: some View {
        ScreenScroll {
            if table == .arabic {
                GlassCard {
                    Text(L("الهمزات (أ إ آ ؤ ئ) تُرسل كحروفها الأساسية، والتاء المربوطة ة كـ ه، والألف المقصورة ى كـ ي. لا (لام ألف) لها رمز خاص اختياري.",
                           "Hamza seats (أ إ آ ؤ ئ) are sent as their base letters, ة as ه and ى as ي. Lam-alif (لا) has an optional single sign."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            if table == .punctuation {
                GlassCard {
                    Text(L("! & ; _ $ رموز شائعة لكنها ليست ضمن توصية ITU الرسمية.", "! & ; _ $ are common conventions, not part of the ITU recommendation."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                ForEach(rows, id: \.0) { row in
                    Button {
                        playing = row.0
                        transmitter.preview(code: row.1, timing: settings.timing, frequency: settings.frequency, volume: settings.volume)
                        Haptics.tap()
                    } label: {
                        HStack(spacing: 10) {
                            Text(row.0)
                                .font(.system(size: 28, weight: .bold))
                                .frame(width: 44)
                            VStack(alignment: .leading, spacing: 6) {
                                MorseGlyph(code: row.1, dotSize: 8,
                                           color: playing == row.0 && transmitter.state != .idle ? Theme.accent : Color.primary.opacity(0.8))
                                Text(row.1).font(.caption.monospaced()).foregroundStyle(.secondary)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            Spacer(minLength: 0)
                            if table == .punctuation, let ch = row.0.first, MorseTables.nonITUPunctuation.contains(ch) {
                                Text("*").foregroundStyle(Theme.warning)
                            }
                        }
                        .padding(12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(playing == row.0 && transmitter.state != .idle ? Theme.accentSoft : Color.primary.opacity(0.06))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Conventions

struct ConventionView: View {
    var body: some View {
        ScreenScroll {
            GlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: L("مورس الدولي", "International Morse"), icon: "globe")
                    Text(L("الحروف A–Z والأرقام وعلامات الترقيم حسب توصية الاتحاد الدولي للاتصالات ITU-R M.1677-1. الرموز ! & ; _ $ أعراف شائعة غير رسمية.",
                           "Letters A–Z, digits and punctuation follow ITU-R M.1677-1. The signs ! & ; _ $ are common, non-ITU conventions."))
                }
            }
            GlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: L("مورس العربي", "Arabic Morse"), icon: "character.book.closed")
                    Text(L("يستخدم التطبيق جدول مورس العربي المنشور في جداول \"مورس للأبجديات غير اللاتينية\" والمتوافق مع نظام SATTS، حيث يُرسل كل حرف عربي بنفس نقاط وشرطات مكافئه اللاتيني. نفس الرمز يعني حرفاً مختلفاً حسب اللغة المختارة، لذلك يجب أن يتفق المرسل والمستقبل على اللغة.",
                           "The app uses the Arabic Morse table published in the \"Morse code for non-Latin alphabets\" tables, consistent with SATTS: each Arabic letter is sent with the dots and dashes of its Latin equivalent. The same code means a different letter depending on the selected language, so sender and receiver must agree on the language."))
                    Text(L("قواعد التوحيد (اصطلاح التطبيق):", "Normalization (app convention):")).font(.subheadline.bold())
                    Text("أ إ آ ٱ → ا   •   ؤ → و   •   ئ → ي   •   ى → ي   •   ة → ه   •   ﻻ → ل ا")
                        .font(.callout)
                    Text(L("يُحذف التشكيل والتطويل لأنه لا يوجد له رمز. الترجمة العكسية تعطي الحرف الأساسي، لذلك هذه التحويلات ليست قابلة للعكس وتظهر كتنبيه.",
                           "Diacritics and tatweel are removed because they have no sign. Decoding gives the base letter, so these mappings are not reversible and are always shown as a notice."))
                        .font(.footnote).foregroundStyle(.secondary)
                    Text(L("علامات الترقيم العربية ، ؟ ؛ تستخدم رموز , ? ; نفسها.", "Arabic punctuation ، ؟ ؛ uses the codes of , ? ;."))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            GlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: L("التوقيت", "Timing"), icon: "metronome")
                    Text(L("النقطة وحدة واحدة، الشرطة 3 وحدات، الفاصل داخل الحرف وحدة، بين الحروف 3 وحدات، وبين الكلمات 7 وحدات. مدة الوحدة = 1.2 ÷ السرعة (كلمة/دقيقة) حسب معيار PARIS. تباعد فارنزورث يطيل الفواصل فقط لتسهيل التعلم.",
                           "A dot is 1 unit, a dash 3, the gap inside a letter 1, between letters 3, between words 7. Unit = 1.2 / WPM seconds (PARIS standard). Farnsworth spacing stretches only the gaps to make learning easier."))
                }
            }
            GlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(text: L("كتابة المورس", "Writing Morse"), icon: "pencil")
                    Text(L("النقطة . أو •، الشرطة - أو −. مسافة بين الحروف، و / أو | أو سطر جديد أو 3 مسافات بين الكلمات. الرموز غير المعروفة تظهر كـ � مع تنبيه.",
                           "Dot . or •, dash - or −. One space between letters; / or | or a new line or 3 spaces between words. Unknown codes are shown as � with a warning."))
                }
            }
        }
        .navigationTitle(L("المعايير", "Conventions"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
