import SwiftUI
import WidgetKit

/// "Letter of the day" – alternates between the English and Arabic Morse alphabets.
struct LetterEntry: TimelineEntry {
    let date: Date
    let english: (String, String)
    let arabic: (String, String)
}

enum LetterOfDay {
    static func entry(for date: Date) -> LetterEntry {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        let en = MorseTables.englishOrder
        let ar = MorseTables.arabicOrder
        let e = en[day % en.count]
        let a = ar[day % ar.count]
        return LetterEntry(date: date,
                           english: (String(e), MorseTables.english[e] ?? ""),
                           arabic: (String(a), MorseTables.arabic[a] ?? ""))
    }
}

struct LetterProvider: TimelineProvider {
    func placeholder(in context: Context) -> LetterEntry { LetterOfDay.entry(for: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (LetterEntry) -> Void) {
        completion(LetterOfDay.entry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LetterEntry>) -> Void) {
        let cal = Calendar.current
        let now = Date()
        var entries: [LetterEntry] = []
        for i in 0..<3 {
            if let d = cal.date(byAdding: .day, value: i, to: cal.startOfDay(for: now)) {
                entries.append(LetterOfDay.entry(for: i == 0 ? now : d))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

private let widgetAccent = Color(red: 0.18, green: 0.90, blue: 0.77)

struct DotsView: View {
    let code: String
    var size: CGFloat

    var body: some View {
        HStack(spacing: size * 0.55) {
            ForEach(Array(code.enumerated()), id: \.offset) { item in
                Capsule()
                    .fill(widgetAccent)
                    .frame(width: item.element == "-" ? size * 3 : size, height: size)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

struct MorseWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: LetterEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(entry.arabic.0) \(MorseEngine.pretty(entry.arabic.1))  •  \(entry.english.0) \(MorseEngine.pretty(entry.english.1))")
        case .accessoryCircular:
            VStack(spacing: 2) {
                Text(entry.arabic.0).font(.system(size: 22, weight: .bold))
                Text(MorseEngine.pretty(entry.arabic.1)).font(.system(size: 10, weight: .bold, design: .monospaced))
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("حرف اليوم • Letter of the day").font(.caption2)
                HStack {
                    Text(entry.arabic.0).font(.headline)
                    Text(MorseEngine.pretty(entry.arabic.1)).font(.system(.caption, design: .monospaced))
                    Spacer()
                    Text(entry.english.0).font(.headline)
                    Text(MorseEngine.pretty(entry.english.1)).font(.system(.caption, design: .monospaced))
                }
            }
        case .systemMedium:
            HStack(spacing: 0) {
                letterBlock(entry.arabic, title: "عربي")
                Divider().overlay(Color.white.opacity(0.2))
                letterBlock(entry.english, title: "English")
            }
        default:
            letterBlock(entry.arabic, title: "حرف اليوم")
        }
    }

    private func letterBlock(_ item: (String, String), title: String) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.caption).foregroundStyle(.white.opacity(0.6))
            Text(item.0).font(.system(size: 46, weight: .bold)).foregroundStyle(.white)
            DotsView(code: item.1, size: 8)
            Text(item.1).font(.system(.caption2, design: .monospaced)).foregroundStyle(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct MorseARWidget: Widget {
    let kind = "MorseLetterOfDay"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LetterProvider()) { entry in
            MorseWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(red: 0.03, green: 0.05, blue: 0.06), Color(red: 0.02, green: 0.12, blue: 0.11)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
        }
        .configurationDisplayName("حرف اليوم • Letter of the day")
        .description("حرف مورس جديد كل يوم بالعربي والإنجليزي.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

@main
struct MorseARWidgetBundle: WidgetBundle {
    var body: some Widget {
        MorseARWidget()
    }
}
