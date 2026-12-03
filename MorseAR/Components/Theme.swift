import SwiftUI

enum Theme {
    /// Signal cyan – the single accent color of the app.
    static let accent = Color("AccentColor")
    static let accentSoft = Color("AccentColor").opacity(0.18)
    static let warning = Color(red: 1.0, green: 0.72, blue: 0.30)
    static let danger = Color(red: 1.0, green: 0.42, blue: 0.42)
    static let corner: CGFloat = 22
}

/// Code-drawn animated dark background with a subtle glow in the accent color.
struct AppBackground: View {
    @Environment(\.colorScheme) var scheme

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: false)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let base: Color = scheme == .dark ? Color(red: 0.02, green: 0.03, blue: 0.04) : Color(red: 0.94, green: 0.96, blue: 0.97)
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
                let glowOpacity = scheme == .dark ? 0.22 : 0.16
                let blobs: [(Double, Double, Double, Double)] = [
                    (0.20, 0.15, 0.55, 0.00),
                    (0.85, 0.55, 0.45, 2.10),
                    (0.35, 0.95, 0.50, 4.20)
                ]
                for (x, y, r, p) in blobs {
                    let cx = size.width * (x + 0.05 * sin(t * 0.12 + p))
                    let cy = size.height * (y + 0.04 * cos(t * 0.10 + p))
                    let radius = max(size.width, size.height) * r
                    let rect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .radialGradient(
                        Gradient(colors: [Theme.accent.opacity(glowOpacity), .clear]),
                        center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: radius))
                }
                // faint Morse dot grid
                let dot = scheme == .dark ? Color.white.opacity(0.035) : Color.black.opacity(0.035)
                let step: CGFloat = 26
                var row = 0
                var y: CGFloat = 0
                while y < size.height {
                    var x: CGFloat = row % 2 == 0 ? 0 : step / 2
                    while x < size.width {
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)), with: .color(dot))
                        x += step
                    }
                    y += step
                    row += 1
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// Glassy rounded card.
struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 18, x: 0, y: 8)
    }
}

struct SectionTitle: View {
    let text: String
    var icon: String?

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon).foregroundStyle(Theme.accent)
            }
            Text(text).font(.headline)
            Spacer(minLength: 0)
        }
    }
}

/// Primary pill button style.
struct PillButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(prominent ? Color.black : Color.primary)
            .background(
                Capsule().fill(prominent ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Color.primary.opacity(0.08)))
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Screen wrapper: background, max readable width on iPad, scrolling.
struct ScreenScroll<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                content
            }
            .padding(16)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(AppBackground())
    }
}

/// Adds a "Done" button above the keyboard.
struct KeyboardDoneToolbar: ViewModifier {
    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L("تم", "Done")) {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
                .fontWeight(.semibold)
            }
        }
    }
}

extension View {
    func keyboardDoneButton() -> some View { modifier(KeyboardDoneToolbar()) }
}
