import SwiftUI

struct TransmitView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var transmitter: MorseTransmitter
    @EnvironmentObject var router: AppRouter

    @State var text = "SOS"
    @State var language: MorseLanguage = .english
    @State var fullScreenSignal = false

    private var encoded: TranslationResult { MorseEngine.encode(text, language: language) }
    private var isActive: Bool { transmitter.state != .idle }

    var body: some View {
        NavigationStack {
            ScreenScroll {
                signalLamp
                messageCard
                channelsCard
                timingCard
                controls
            }
            .navigationTitle(L("صوت وضوء", "Sound & Light"))
            .navigationBarTitleDisplayMode(.inline)
            .settingsButton()
            .keyboardDoneButton()
            .fullScreenCover(isPresented: $fullScreenSignal) {
                ScreenSignalView()
            }
        }
        .onAppear(perform: consumePending)
        .onChange(of: router.pendingTransmit?.text) { _, _ in consumePending() }
        .onChange(of: transmitter.state) { _, newState in
            if newState == .idle { fullScreenSignal = false }
        }
    }

    private func consumePending() {
        if let p = router.pendingTransmit {
            text = p.text
            language = p.language
            router.pendingTransmit = nil
        }
    }

    // MARK: Sections

    private var signalLamp: some View {
        GlassCard {
            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(transmitter.signalOn ? Theme.accent : Color.primary.opacity(0.08))
                        .frame(width: 120, height: 120)
                        .shadow(color: Theme.accent.opacity(transmitter.signalOn ? 0.8 : 0), radius: 40)
                    Image(systemName: transmitter.signalOn ? "light.max" : "light.min")
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(transmitter.signalOn ? Color.black : Color.secondary)
                }
                .animation(.easeOut(duration: 0.05), value: transmitter.signalOn)
                .frame(maxWidth: .infinity)

                if isActive {
                    HighlightedMorseText(morse: transmitter.morse, highlightIndex: transmitter.currentLetterIndex)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity)
                    ProgressView(value: transmitter.progress)
                        .tint(Theme.accent)
                    HStack {
                        Text(format(transmitter.elapsed))
                        Spacer()
                        Text(format(transmitter.timeline.totalDuration))
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                } else {
                    Text(L("جاهز للإرسال", "Ready to transmit"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let w = transmitter.torchWarning {
                    Label(w, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(Theme.warning)
                }
            }
        }
    }

    private var messageCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: L("الرسالة", "Message"), icon: "text.bubble")
                Picker(L("اللغة", "Language"), selection: $language) {
                    ForEach(MorseLanguage.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                TextField(L("اكتب الرسالة", "Message"), text: $text, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.06)))
                    .disabled(isActive)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(quickMessages, id: \.self) { q in
                            Button(q) {
                                text = q
                                language = ArabicNormalizer.dominantLanguage(of: q) ?? language
                            }
                            .buttonStyle(PillButtonStyle())
                        }
                    }
                }
                .disabled(isActive)
                Text(MorseEngine.pretty(encoded.output))
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(Theme.accent)
                    .environment(\.layoutDirection, .leftToRight)
                if encoded.hasWarnings {
                    TranslationWarnings(result: encoded, language: language) { language = language.other }
                }
            }
        }
    }

    private var quickMessages: [String] {
        ["SOS", "OK", "HELLO", "CQ", "مرحبا", "نعم", "لا", "ساعدني"]
    }

    private var channelsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 4) {
                SectionTitle(text: L("طريقة الإرسال", "Outputs"), icon: "antenna.radiowaves.left.and.right")
                Toggle(isOn: $settings.useSound) { Label(L("صوت", "Sound"), systemImage: "speaker.wave.2.fill") }
                Toggle(isOn: $settings.useTorch) { Label(L("فلاش الكاميرا", "Flashlight"), systemImage: "flashlight.on.fill") }
                    .disabled(!TorchController.isAvailable)
                if !TorchController.isAvailable {
                    Text(L("هذا الجهاز لا يحتوي على فلاش. استخدم وميض الشاشة.", "This device has no flashlight. Use screen flash."))
                        .font(.caption).foregroundStyle(Theme.warning)
                }
                Toggle(isOn: $settings.useScreen) { Label(L("وميض الشاشة (ملء الشاشة)", "Screen flash (full screen)"), systemImage: "iphone.gen3.radiowaves.left.and.right") }
                Toggle(isOn: $settings.useVibration) { Label(L("اهتزاز", "Vibration"), systemImage: "iphone.radiowaves.left.and.right") }
                    .disabled(!VibrationController.isAvailable)
                Toggle(isOn: $settings.repeatPlayback) { Label(L("تكرار", "Repeat"), systemImage: "repeat") }
                Text(L("الفلاش يعتمد على الجهاز وحالة iOS، وقد يتوقف عند ارتفاع حرارة الجهاز أو إذا كانت الكاميرا مستخدمة.", "Flashlight depends on the device and iOS state; it may stop when the device is hot or the camera is in use."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
            .tint(Theme.accent)
            .disabled(isActive)
        }
    }

    private var timingCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: L("السرعة والنغمة", "Speed & tone"), icon: "metronome")
                labeledSlider(L("السرعة", "Speed"), "\(Int(settings.wpm)) WPM", value: $settings.wpm, range: 5...40, step: 1)
                labeledSlider(L("التردد", "Frequency"), "\(Int(settings.frequency)) Hz", value: $settings.frequency, range: 300...1200, step: 10)
                labeledSlider(L("الصوت", "Volume"), "\(Int(settings.volume * 100))%", value: $settings.volume, range: 0...1, step: 0.05)
                if settings.useTorch {
                    labeledSlider(L("شدة الفلاش", "Flash level"), "\(Int(settings.torchLevel * 100))%", value: $settings.torchLevel, range: 0.1...1, step: 0.05)
                }
                let t = settings.timing
                HStack(spacing: 12) {
                    timingChip(L("نقطة", "Dot"), t.dot)
                    timingChip(L("شرطة", "Dash"), t.dash)
                    timingChip(L("بين الحروف", "Letter gap"), t.letterGap)
                    timingChip(L("بين الكلمات", "Word gap"), t.wordGap)
                }
            }
            .disabled(isActive)
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            if isActive {
                Button {
                    transmitter.togglePause()
                    Haptics.tap()
                } label: {
                    Label(transmitter.state == .paused ? L("متابعة", "Resume") : L("إيقاف مؤقت", "Pause"),
                          systemImage: transmitter.state == .paused ? "play.fill" : "pause.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle())
                Button {
                    transmitter.stop()
                    Haptics.tap()
                } label: {
                    Label(L("إيقاف", "Stop"), systemImage: "stop.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle(prominent: true))
            } else {
                Button {
                    start()
                } label: {
                    Label(L("ابدأ الإرسال", "Start transmitting"), systemImage: "dot.radiowaves.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle(prominent: true))
                .disabled(encoded.output.isEmpty || noChannel)
            }
        }
        .font(.headline)
    }

    private var noChannel: Bool {
        !settings.useSound && !settings.useTorch && !settings.useScreen && !settings.useVibration
    }

    private func start() {
        let channels = MorseTransmitter.Channels(
            sound: settings.useSound,
            torch: settings.useTorch && TorchController.isAvailable,
            screen: settings.useScreen,
            vibration: settings.useVibration && VibrationController.isAvailable)
        transmitter.play(morse: encoded.output, timing: settings.timing, channels: channels,
                         frequency: settings.frequency, volume: settings.volume,
                         torchLevel: settings.torchLevel, repeats: settings.repeatPlayback)
        Haptics.success()
        if settings.useScreen { fullScreenSignal = true }
    }

    private func labeledSlider(_ title: String, _ value: String, value binding: Binding<Double>,
                               range: ClosedRange<Double>, step: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text(value).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            Slider(value: binding, in: range, step: step)
        }
    }

    private func timingChip(_ title: String, _ seconds: TimeInterval) -> some View {
        VStack(spacing: 2) {
            Text("\(Int((seconds * 1000).rounded()))ms").font(.caption.bold().monospacedDigit())
            Text(title).font(.caption2).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func format(_ t: TimeInterval) -> String {
        let s = Int(t.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Full-screen light used for screen-flash transmission. Tap to stop.
struct ScreenSignalView: View {
    @EnvironmentObject var transmitter: MorseTransmitter
    @Environment(\.dismiss) var dismiss

    var body: some View {
        ZStack {
            (transmitter.signalOn ? Color.white : Color.black)
                .ignoresSafeArea()
            VStack {
                Spacer()
                Text(L("اضغط للإيقاف", "Tap to stop"))
                    .font(.footnote)
                    .foregroundStyle(transmitter.signalOn ? Color.black.opacity(0.4) : Color.white.opacity(0.4))
                    .padding(.bottom, 30)
            }
        }
        .statusBarHidden()
        .contentShape(Rectangle())
        .onTapGesture {
            transmitter.stop()
            dismiss()
        }
    }
}
