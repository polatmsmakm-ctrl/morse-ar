import SwiftUI

/// In-app host for the keyboard preview: the real keyboard UI types into this text.
@MainActor
final class PreviewKeyboardHost: ObservableObject, KeyboardHost {
    @Published var text = ""

    func insertText(_ s: String) { text += s }

    func deleteBackward(count: Int) {
        text.removeLast(min(max(1, count), text.count))
    }

    func moveCursor(by offset: Int) {}

    var contextBeforeInput: String? { text }
    var returnKeyType: UIReturnKeyType { .default }
    var autocapitalization: UITextAutocapitalizationType { .sentences }
    var hasFullAccess: Bool { true }
    var needsInputModeSwitchKey: Bool { false }
    var keyboardViewController: UIInputViewController? { nil }
    func savePreferences(_ prefs: KeyboardPreferences) {}
}

struct KeyboardSetupView: View {
    @EnvironmentObject var settings: AppSettings
    @StateObject var previewHost = PreviewKeyboardHost()
    @StateObject var previewModel = KeyboardModel(prefs: KeyboardPreferences(), isPreview: true)
    @State var testText = ""
    @State var showPreview = true

    var body: some View {
        NavigationStack {
            ScreenScroll {
                GlassCard {
                    VStack(alignment: .leading, spacing: 14) {
                        SectionTitle(text: L("تفعيل الكيبورد", "Enable the keyboard"), icon: "keyboard.badge.ellipsis")
                        step(1, L("افتح الإعدادات ← عام ← لوحة المفاتيح ← لوحات المفاتيح.", "Open Settings → General → Keyboard → Keyboards."))
                        step(2, L("اضغط \"إضافة لوحة مفاتيح جديدة\" واختر MORSE AR.", "Tap \"Add New Keyboard…\" and choose MORSE AR."))
                        step(3, L("اختياري: افتح MORSE AR وفعّل \"السماح بالوصول الكامل\" للاهتزاز والصوت ومزامنة الإعدادات.", "Optional: open MORSE AR and enable \"Allow Full Access\" for haptics, sound and settings sync."))
                        step(4, L("في أي تطبيق اضغط مطولاً على 🌐 واختر MORSE AR.", "In any app, long-press 🌐 and pick MORSE AR."))
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Label(L("فتح الإعدادات", "Open Settings"), systemImage: "gear")
                        }
                        .buttonStyle(PillButtonStyle(prominent: true))
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(text: L("جرّب الكيبورد الحقيقي", "Test the real keyboard"), icon: "text.cursor")
                        TextField(L("اضغط هنا ثم بدّل إلى MORSE AR عبر 🌐", "Tap here, then switch to MORSE AR with 🌐"), text: $testText, axis: .vertical)
                            .lineLimit(2...5)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.06)))
                        if !testText.isEmpty {
                            HStack {
                                Text(MorseEngine.pretty(MorseEngine.encode(testText, language: settings.keyboard.morseLanguage).output))
                                    .font(.system(.footnote, design: .monospaced))
                                    .foregroundStyle(Theme.accent)
                                    .lineLimit(2)
                                    .environment(\.layoutDirection, .leftToRight)
                                Spacer()
                                Button(L("مسح", "Clear")) { testText = "" }
                                    .buttonStyle(PillButtonStyle())
                            }
                        }
                    }
                }

                GlassCard(padding: 10) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            SectionTitle(text: L("معاينة الكيبورد", "Keyboard preview"), icon: "eye")
                            Button {
                                previewHost.text = ""
                                previewModel.clearAll()
                            } label: {
                                Image(systemName: "arrow.counterclockwise")
                            }
                            .buttonStyle(PillButtonStyle())
                        }
                        Text(previewHost.text.isEmpty ? L("النص المكتوب بالمعاينة يظهر هنا", "Text typed in the preview appears here") : previewHost.text)
                            .font(.body)
                            .foregroundStyle(previewHost.text.isEmpty ? Color.secondary : Color.primary)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.06)))
                        KeyboardRootView(model: previewModel)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .frame(maxWidth: 520)
                            .frame(maxWidth: .infinity)
                    }
                }

                NavigationLink {
                    KeyboardSettingsForm()
                } label: {
                    GlassCard {
                        HStack {
                            Label(L("إعدادات الكيبورد", "Keyboard settings"), systemImage: "slider.horizontal.3")
                            Spacer()
                            Image(systemName: "chevron.forward").foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)

                GlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle(text: L("حدود iOS", "iOS limitations"), icon: "info.circle")
                        bullet(L("iOS يستبدل أي كيبورد خارجي بكيبورد النظام في حقول كلمات المرور وأرقام الهاتف.", "iOS replaces third-party keyboards with the system keyboard in password and phone-number fields."))
                        bullet(L("لا يمكن للكيبورد استخدام الإملاء الصوتي أو الوصول للحافظة بدون الوصول الكامل.", "Keyboards cannot use dictation, and need Full Access for the clipboard."))
                        bullet(L("بعض التطبيقات تمنع الكيبوردات الخارجية بالكامل.", "Some apps block third-party keyboards entirely."))
                        bullet(L("الكيبورد لا يتصل بالإنترنت ولا يحفظ ما تكتبه.", "The keyboard has no network access and never stores what you type."))
                    }
                }
            }
            .navigationTitle(L("الكيبورد", "Keyboard"))
            .navigationBarTitleDisplayMode(.inline)
            .settingsButton()
            .keyboardDoneButton()
        }
        .onAppear {
            previewModel.host = previewHost
            previewModel.apply(prefs: settings.keyboard, resetMode: true)
        }
        .onChange(of: settings.keyboard) { _, newValue in
            previewModel.apply(prefs: newValue, resetMode: false)
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)")
                .font(.subheadline.bold())
                .foregroundStyle(.black)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Theme.accent))
            Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(Theme.accent).frame(width: 6, height: 6).padding(.top, 7)
            Text(text).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
