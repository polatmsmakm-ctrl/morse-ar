import SwiftUI

/// Draws a Morse code as dots and dashes (capsules).
struct MorseGlyph: View {
    let code: String
    var dotSize: CGFloat = 10
    var color: Color = Theme.accent

    var body: some View {
        HStack(spacing: dotSize * 0.6) {
            ForEach(Array(code.enumerated()), id: \.offset) { item in
                Capsule()
                    .fill(color)
                    .frame(width: item.element == "-" ? dotSize * 3 : dotSize, height: dotSize)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityLabel(code.map { $0 == "." ? "dot" : "dash" }.joined(separator: " "))
    }
}

/// Morse text with the currently transmitted letter highlighted.
struct HighlightedMorseText: View {
    let morse: String
    let highlightIndex: Int?

    var body: some View {
        let words = MorseEngine.tokenize(morse).words
        var index = 0
        var text = Text("")
        for (wi, word) in words.enumerated() {
            if wi > 0 { text = text + Text("  /  ").foregroundColor(.secondary) }
            for (li, code) in word.enumerated() {
                if li > 0 { text = text + Text("  ") }
                let isCurrent = highlightIndex == index
                text = text + Text(MorseEngine.pretty(code))
                    .foregroundColor(isCurrent ? Theme.accent : .primary)
                    .fontWeight(isCurrent ? .heavy : .regular)
                index += 1
            }
        }
        return text
            .font(.system(.title3, design: .monospaced))
            .environment(\.layoutDirection, .leftToRight)
    }
}

/// Warnings for unsupported input – never silent.
struct TranslationWarnings: View {
    let result: TranslationResult
    var language: MorseLanguage
    var onSwitchLanguage: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !result.otherScript.isEmpty {
                warningRow(
                    icon: "character.bubble",
                    text: L("أحرف من اللغة الأخرى لم تُترجم: ", "Characters from the other language were skipped: ") + result.otherScript.joined(separator: " "),
                    color: Theme.warning
                )
                if let onSwitchLanguage {
                    Button {
                        onSwitchLanguage()
                    } label: {
                        Label(L("التبديل إلى ", "Switch to ") + language.other.title, systemImage: "arrow.left.arrow.right")
                    }
                    .buttonStyle(PillButtonStyle())
                }
            }
            if !result.unsupported.isEmpty {
                warningRow(
                    icon: "exclamationmark.triangle.fill",
                    text: L("رموز غير مدعومة في مورس (تم تجاهلها): ", "Unsupported in Morse (skipped): ") + result.unsupported.map { $0 == " " ? "␣" : $0 }.joined(separator: " "),
                    color: Theme.danger
                )
            }
            if !result.unknownCodes.isEmpty {
                warningRow(
                    icon: "questionmark.diamond.fill",
                    text: L("رموز مورس غير معروفة في ", "Unknown Morse codes in ") + language.standardName + " (\(MorseEngine.unknownMarker)): " + result.unknownCodes.joined(separator: "  "),
                    color: Theme.danger
                )
            }
            if !result.invalidSymbols.isEmpty {
                warningRow(
                    icon: "xmark.octagon.fill",
                    text: L("أحرف ليست نقطة أو شرطة (تم تجاهلها): ", "Not dots or dashes (ignored): ") + result.invalidSymbols.joined(separator: " "),
                    color: Theme.danger
                )
            }
            if !result.notes.isEmpty {
                warningRow(
                    icon: "info.circle",
                    text: L("توحيد الحروف: ", "Normalized: ") + result.notes.map(\.text).joined(separator: "، "),
                    color: .secondary
                )
            }
        }
    }

    private func warningRow(icon: String, text: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon).foregroundStyle(color)
            Text(text).font(.footnote).foregroundStyle(color == .secondary ? Color.secondary : Color.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.10)))
    }
}

/// Empty state view.
struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Theme.accent)
            Text(title).font(.headline)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}
