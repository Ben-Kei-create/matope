import SwiftUI
import WidgetKit

// "Today's word": one open word a day, in its own colours and typeface.
// The app writes the next 14 days into the shared folder (Widget/days.json),
// so the word changes at midnight even if MATOPE isn't opened.

@main
struct MATOPEWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayWordWidget()
    }
}

struct TodayWordWidget: Widget {
    let kind = "TodayWord"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TodayWordProvider()) { entry in
            TodayWordView(entry: entry)
                .widgetURL(URL(string: "matope://word/\(entry.day.id)"))
                .containerBackground(for: .widget) {
                    Color(matopeHex: entry.day.background)
                }
        }
        .configurationDisplayName("Today's Word")
        .description("One Japanese sound a day, in its own design.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct TodayWordEntry: TimelineEntry {
    let date: Date
    let day: WidgetDay
    let artwork: UIImage?
}

struct TodayWordProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayWordEntry {
        TodayWordEntry(date: Date(), day: .sample, artwork: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayWordEntry) -> Void) {
        MatopeShared.registerFonts()
        let days = loadDays()
        let day = days.first { $0.date == Self.key(Date()) } ?? days.first ?? .sample
        completion(TodayWordEntry(date: Date(), day: day, artwork: artwork(for: day)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayWordEntry>) -> Void) {
        MatopeShared.registerFonts()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let days = loadDays()
        var entries: [TodayWordEntry] = []
        for offset in 0..<14 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            guard let day = days.first(where: { $0.date == Self.key(date) }) else { continue }
            // Midnight for later days; "now" for today, so the widget updates at once.
            entries.append(TodayWordEntry(date: offset == 0 ? Date() : date, day: day, artwork: artwork(for: day)))
        }
        if entries.isEmpty {
            entries = [TodayWordEntry(date: Date(), day: days.last ?? .sample, artwork: nil)]
        }
        // Ask again a day after the last word, in case the app hasn't been opened.
        let next = calendar.date(byAdding: .day, value: 1, to: entries.last?.date ?? today) ?? today
        completion(Timeline(entries: entries, policy: .after(next)))
    }

    private func loadDays() -> [WidgetDay] {
        guard let folder = MatopeShared.folder,
              let data = try? Data(contentsOf: folder.appendingPathComponent("Widget/days.json")),
              let file = try? JSONDecoder().decode(WidgetFile.self, from: data) else { return [] }
        return file.days
    }

    private func artwork(for day: WidgetDay) -> UIImage? {
        guard let name = day.artworkFile, let folder = MatopeShared.folder else { return nil }
        return UIImage(contentsOfFile: folder.appendingPathComponent("Widget/\(name)").path)
    }

    /// Same day key as the app writes (UserLibraryStore.dayKey).
    static func key(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

struct TodayWordView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayWordEntry

    private var day: WidgetDay { entry.day }
    private var primary: Color { Color(matopeHex: day.primary) }
    private var secondary: Color { Color(matopeHex: day.secondary) }

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(day.japanese) · \(day.translation)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(day.japanese)
                    .font(.custom(MatopeShared.fontName(typeface: day.typeface), size: 20))
                    .widgetAccentable()
                Text(day.translation)
                    .font(.system(size: 13, weight: .medium, design: .serif))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 14) {
                art.frame(width: 118, height: 118)
                VStack(alignment: .leading, spacing: 4) {
                    label
                    word(size: 34)
                    Text(day.romaji)
                        .font(.custom("SpaceMono-Regular", size: 10))
                        .tracking(2)
                        .foregroundStyle(secondary)
                    Text(day.translation)
                        .font(.custom("InstrumentSerif-Italic", size: 18))
                        .foregroundStyle(secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
        default:
            VStack(spacing: 4) {
                label.frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                if entry.artwork != nil { art.frame(width: 64, height: 64) }
                word(size: 30)
                Text(day.romaji)
                    .font(.custom("SpaceMono-Regular", size: 9))
                    .tracking(2)
                    .foregroundStyle(secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
        }
    }

    private var label: some View {
        Text("TODAY")
            .font(.custom("SpaceMono-Bold", size: 8))
            .tracking(3)
            .foregroundStyle(secondary)
    }

    private func word(size: CGFloat) -> some View {
        Text(day.japanese)
            .font(.custom(MatopeShared.fontName(typeface: day.typeface), size: size))
            .foregroundStyle(primary)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    @ViewBuilder
    private var art: some View {
        if let image = entry.artwork {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            Circle()
                .stroke(secondary.opacity(0.45), lineWidth: 1)
                .padding(12)
        }
    }
}
