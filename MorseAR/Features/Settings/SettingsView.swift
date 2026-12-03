import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var saved: SavedMessagesStore
    @EnvironmentObject var progress: ProgressStore
    @EnvironmentObject var transmitter: MorseTransmitter
    @Environment(\.dismiss) var dismiss

    @State var exporting = false
    @State var importing = false
    @State var backupDoc: BackupDocument? = nil
    @State var alertMessage: String? = nil
    @State var confirmReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section(L("العامة", "General")) {
                    Picker(L("لغة الواجهة", "Interface language"), selection: $settings.language) {
                        ForEach(AppLanguage.allCases) { Text($0.displayName).tag($0) }
                    }
                    Picker(L("المظهر", "Appearance"), selection: $settings.appearance) {
                        ForEach(AppAppearance.allCases) { Text($0.title).tag($0) }
                    }
                    Picker(L("لغة مورس الافتراضية", "Default Morse language"), selection: $settings.morseLanguage) {
                        ForEach(MorseLanguage.allCases) { Text($0.standardName).tag($0) }
                    }
                    Toggle(L("الاهتزاز عند اللمس", "Haptic feedback"), isOn: $settings.haptics)
                }

                Section {
                    sliderRow(L("السرعة", "Speed"), value: $settings.wpm, range: 5...40, step: 1, unit: "WPM")
                    Toggle(L("تباعد فارنزورث للتعلّم", "Farnsworth spacing"), isOn: Binding(
                        get: { settings.farnsworthWPM > 0 },
                        set: { settings.farnsworthWPM = $0 ? max(5, min(settings.wpm - 3, 10)) : 0 }
                    ))
                    if settings.farnsworthWPM > 0 {
                        sliderRow(L("السرعة الفعلية", "Effective speed"), value: $settings.farnsworthWPM,
                                  range: 3...max(4, settings.wpm - 1), step: 1, unit: "WPM")
                    }
                    sliderRow(L("تردد النغمة", "Tone frequency"), value: $settings.frequency, range: 300...1200, step: 10, unit: "Hz")
                    sliderRow(L("مستوى الصوت", "Volume"), value: $settings.volume, range: 0...1, step: 0.05, unit: "%", percent: true)
                    Button {
                        transmitter.play(morse: "-- --- .-. ... .", timing: settings.timing, channels: .init(sound: true),
                                         frequency: settings.frequency, volume: settings.volume, torchLevel: 1)
                    } label: {
                        Label(L("تجربة الصوت", "Test sound"), systemImage: "speaker.wave.2.fill")
                    }
                    Button(L("استعادة القيم الافتراضية", "Reset playback defaults")) { settings.resetPlayback() }
                } header: {
                    Text(L("الصوت والتوقيت", "Sound & timing"))
                } footer: {
                    Text(L("النقطة = وحدة، الشرطة = 3 وحدات، بين الرموز وحدة، بين الحروف 3، بين الكلمات 7. الوحدة = 1.2 ÷ السرعة ثانية.",
                           "Dot = 1 unit, dash = 3, gap inside a letter = 1, between letters = 3, between words = 7. Unit = 1.2 / WPM seconds."))
                }

                Section {
                    sliderRow(L("شدة الفلاش", "Flash brightness"), value: $settings.torchLevel, range: 0.1...1, step: 0.05, unit: "%", percent: true)
                    Toggle(L("تكرار الإرسال", "Repeat transmission"), isOn: $settings.repeatPlayback)
                } header: {
                    Text(L("الفلاش", "Flashlight"))
                } footer: {
                    Text(L("توفر الفلاش يعتمد على الجهاز وحالة iOS (معظم أجهزة iPad بدون فلاش، وقد يتوقف عند ارتفاع الحرارة أو استخدام الكاميرا). استخدم وميض الشاشة كبديل.",
                           "Flashlight availability depends on the device and iOS state (most iPads have none; it may stop when hot or when the camera is in use). Use screen flash as an alternative."))
                }

                Section(L("الكيبورد", "Keyboard")) {
                    NavigationLink {
                        KeyboardSettingsForm()
                    } label: {
                        Label(L("إعدادات كيبورد مورس", "Morse keyboard settings"), systemImage: "keyboard")
                    }
                }

                Section {
                    Button {
                        backupDoc = BackupDocument(payload: BackupPayload(
                            messages: saved.messages,
                            sessions: progress.sessions,
                            characterStats: progress.characterStats))
                        exporting = true
                    } label: {
                        Label(L("تصدير نسخة احتياطية", "Export backup"), systemImage: "square.and.arrow.up")
                    }
                    Button {
                        importing = true
                    } label: {
                        Label(L("استيراد نسخة احتياطية", "Import backup"), systemImage: "square.and.arrow.down")
                    }
                    Button(role: .destructive) {
                        confirmReset = true
                    } label: {
                        Label(L("مسح سجل التعلّم", "Reset learning progress"), systemImage: "arrow.counterclockwise")
                    }
                } header: {
                    Text(L("النسخ الاحتياطي", "Backup"))
                } footer: {
                    Text(L("ملف JSON يحتوي على الرسائل المحفوظة وسجل التعلّم. احفظه في تطبيق الملفات.",
                           "A JSON file with saved messages and learning history. Save it in the Files app."))
                }

                Section(L("الخصوصية", "Privacy")) {
                    privacyRow("wifi.slash", L("الترجمة تعمل بالكامل بدون إنترنت.", "Translation works fully offline."))
                    privacyRow("person.crop.circle.badge.xmark", L("لا يوجد حساب ولا تسجيل دخول.", "No account, no sign-in."))
                    privacyRow("eye.slash", L("الكيبورد لا يحفظ ولا يرسل أي شيء تكتبه.", "The keyboard never stores or sends what you type."))
                    privacyRow("lock.shield", L("iOS يمنع الكيبوردات الخارجية في حقول كلمات المرور تلقائياً.", "iOS automatically blocks third-party keyboards in password fields."))
                    privacyRow("megaphone.fill", L("بدون إعلانات.", "No ads."))
                }

                Section(L("حول", "About")) {
                    NavigationLink {
                        ConventionView()
                    } label: {
                        Label(L("جداول ومعايير مورس المستخدمة", "Morse tables & conventions"), systemImage: "book")
                    }
                    HStack {
                        Text(L("الإصدار", "Version"))
                        Spacer()
                        Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle(L("الإعدادات", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("تم", "Done")) { dismiss() }
                }
            }
            .fileExporter(isPresented: $exporting, document: backupDoc, contentType: .json,
                          defaultFilename: "MorseAR-Backup") { result in
                switch result {
                case .success: alertMessage = L("تم حفظ النسخة الاحتياطية.", "Backup saved.")
                case .failure(let e): alertMessage = e.localizedDescription
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                handleImport(result)
            }
            .alert(alertMessage ?? "", isPresented: Binding(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } })) {
                Button(L("حسناً", "OK"), role: .cancel) {}
            }
            .confirmationDialog(L("مسح كل سجل التعلّم؟", "Reset all learning progress?"), isPresented: $confirmReset, titleVisibility: .visible) {
                Button(L("مسح", "Reset"), role: .destructive) { progress.reset() }
            }
        }
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let e):
            alertMessage = e.localizedDescription
        case .success(let url):
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let payload = try BackupDocument.decode(data)
                // Merge messages by id, keep the newest.
                var byId: [UUID: SavedMessage] = [:]
                for m in saved.messages { byId[m.id] = m }
                for m in payload.messages {
                    if let existing = byId[m.id], existing.updatedAt > m.updatedAt { continue }
                    byId[m.id] = m
                }
                saved.replaceAll(Array(byId.values))
                var sessions = progress.sessions
                let known = Set(sessions.map(\.id))
                sessions.append(contentsOf: payload.sessions.filter { !known.contains($0.id) })
                var stats = progress.characterStats
                for (k, v) in payload.characterStats {
                    if let cur = stats[k], cur.attempts >= v.attempts { continue }
                    stats[k] = v
                }
                progress.replaceAll(sessions: sessions.sorted { $0.date < $1.date }, stats: stats)
                Haptics.success()
                alertMessage = L("تم استيراد \(payload.messages.count) رسالة و\(payload.sessions.count) جلسة.",
                                 "Imported \(payload.messages.count) messages and \(payload.sessions.count) sessions.")
            } catch {
                Haptics.error()
                alertMessage = L("الملف غير صالح.", "Invalid backup file.")
            }
        }
    }

    private func sliderRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double,
                           unit: String, percent: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(percent ? "\(Int((value.wrappedValue * 100).rounded()))%" : "\(Int(value.wrappedValue.rounded())) \(unit)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range, step: step)
        }
    }

    private func privacyRow(_ icon: String, _ text: String) -> some View {
        Label {
            Text(text).font(.subheadline)
        } icon: {
            Image(systemName: icon).foregroundStyle(Theme.accent)
        }
    }
}

/// Keyboard preferences (shared with the keyboard via the App Group).
struct KeyboardSettingsForm: View {
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        Form {
            Section {
                Picker(L("الوضع عند الفتح", "Opening mode"), selection: $settings.keyboard.defaultMode) {
                    ForEach(KeyboardMode.allCases) { Text($0.appTitle).tag($0) }
                }
                Picker(L("لغة مورس", "Morse language"), selection: $settings.keyboard.morseLanguage) {
                    ForEach(MorseLanguage.allCases) { Text($0.standardName).tag($0) }
                }
                Picker(L("تخطيط الأحرف", "Letter layout"), selection: $settings.keyboard.letterLayout) {
                    ForEach(MorseLanguage.allCases) { Text($0.title).tag($0) }
                }
            }
            Section {
                Toggle(L("اهتزاز اللمس", "Haptic feedback"), isOn: $settings.keyboard.haptics)
                Toggle(L("صوت مورس عند الكتابة", "Morse sound while typing"), isOn: $settings.keyboard.sound)
                if settings.keyboard.sound {
                    VStack(alignment: .leading) {
                        Text(L("تردد النغمة", "Tone") + " \(Int(settings.keyboard.toneFrequency)) Hz")
                        Slider(value: $settings.keyboard.toneFrequency, in: 400...1000, step: 10)
                    }
                }
                Toggle(L("فاصل حروف تلقائي", "Automatic letter gap"), isOn: $settings.keyboard.autoLetterGap)
                if settings.keyboard.autoLetterGap {
                    VStack(alignment: .leading) {
                        Text(L("مدة التوقف", "Pause") + String(format: " %.1f s", settings.keyboard.autoLetterDelay))
                        Slider(value: $settings.keyboard.autoLetterDelay, in: 0.4...2.5, step: 0.1)
                    }
                }
                Toggle(L("إظهار تلميح الحرف الحالي", "Show current letter hint"), isOn: $settings.keyboard.showMorseHints)
            } footer: {
                Text(L("الاهتزاز والصوت ومزامنة هذه الإعدادات مع الكيبورد تحتاج تفعيل \"السماح بالوصول الكامل\". بدونه يعمل الكيبورد بالكامل بإعداداته الداخلية.",
                       "Haptics, sound and syncing these settings to the keyboard need \"Allow Full Access\". Without it the keyboard still works fully with its own settings."))
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle(L("إعدادات الكيبورد", "Keyboard settings"))
    }
}

extension KeyboardMode {
    var appTitle: String {
        switch self {
        case .letters: return L("الأحرف", "Letters")
        case .morse: return L("مورس", "Morse")
        case .translate: return L("ترجمة", "Translate")
        }
    }
}
