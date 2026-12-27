import SwiftUI
import UIKit
import WidgetKit

/// The folder the app shares with the widget and the iMessage stickers (an App Group).
///
/// Until the App Group is switched on in Xcode (docs/NEW_FEATURES.md), `url` is nil
/// and nothing is written: the app works as before, the widget shows its sample
/// word and the sticker drawer asks to open MATOPE.
enum SharedContainer {
    /// Must match the App Group added to the app, the widget and the sticker extension,
    /// and `appGroupID` in Extensions/Shared/SharedFormat.swift.
    static let appGroupID = "group.com.benkeicreate.matope"

    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }
}

/// One day of the "today's word" widget. Same fields as `WidgetDay` in the widget.
struct SharedWidgetDay: Codable, Equatable {
    var date: String          // "yyyy-MM-dd" in the device's time zone
    var id: String
    var japanese: String
    var romaji: String
    var translation: String
    var background: String
    var primary: String
    var secondary: String
    var typeface: String      // gothic / mincho / rounded
    var artworkFile: String?  // file name inside Widget/
}

struct SharedWidgetFile: Codable, Equatable {
    var version = 1
    var days: [SharedWidgetDay]
}

/// The words in the sticker drawer. Same fields as `StickerIndex` in the extension.
struct SharedStickerIndex: Codable, Equatable {
    struct Sticker: Codable, Equatable {
        var id: String
        var file: String
        var label: String
    }
    var version = 1
    var stickers: [Sticker]
}

/// Writes today's words for the widget and the sticker images for Messages.
/// Runs at launch, when the app comes back, and after words open or are kept.
@MainActor
final class SharedContentExporter {
    static let widgetDays = 14
    /// Stickers are made for kept words (♡) first; at most this many.
    static let maxStickers = 120
    /// With fewer kept words than this, open words fill the drawer up to it.
    static let minStickers = 24
    /// Bump to redraw every sticker after changing `StickerArtView`.
    static let stickerDesign = 1
    static let stickerPixels: CGFloat = 408

    private var running = false
    private var again = false

    func update(model: AppModel) async {
        guard let root = SharedContainer.url else { return }
        if running { again = true; return }
        running = true
        defer { running = false }
        repeat {
            again = false
            copyFontsIfNeeded(to: root)
            let days = Self.widgetDays(model: model)
            writeWidget(days: days, model: model, root: root)
            await writeStickers(ids: Self.stickerIDs(model: model, today: days.first?.id), model: model, root: root)
        } while again
    }

    // MARK: Choosing words

    /// The word for each of the next days, chosen from the open words in a fixed
    /// order, so the widget can change at midnight without the app running.
    static func widgetDays(model: AppModel, now: Date = Date(), calendar: Calendar = .current) -> [SharedWidgetDay] {
        let open = model.library.items(in: .main).filter { model.isUnlocked($0) }.sorted { $0.id < $1.id }
        guard !open.isEmpty else { return [] }
        let start = calendar.startOfDay(for: now)
        return (0..<widgetDays).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            let item = open[dayIndex(date, calendar: calendar, count: open.count)]
            return SharedWidgetDay(date: UserLibraryStore.dayKey(date, calendar: calendar),
                                   id: item.id, japanese: item.japanese, romaji: item.romaji,
                                   translation: item.primaryTranslation,
                                   background: item.backgroundColor, primary: item.primaryTextColor,
                                   secondary: item.secondaryTextColor, typeface: item.typeface.rawValue,
                                   artworkFile: item.primaryArtworkName.map { "\($0).png" })
        }
    }

    /// Steps through the list with a large prime, so neighbours in the list
    /// don't come on neighbouring days.
    static func dayIndex(_ date: Date, calendar: Calendar, count: Int) -> Int {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let reference = gregorian.date(from: DateComponents(year: 2026, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 0)
        let days = gregorian.dateComponents([.day], from: reference, to: date).day ?? 0
        return ((days * 7919 + 13) % count + count) % count
    }

    static func stickerIDs(model: AppModel, today: String?) -> [String] {
        var ids: [String] = []
        var seen = Set<String>()
        func add(_ id: String) {
            guard ids.count < maxStickers, seen.insert(id).inserted,
                  let item = model.library.item(id: id), model.isUnlocked(item) else { return }
            ids.append(id)
        }
        model.store.favorites.forEach { add($0.id) }
        if let today { add(today) }
        for item in model.library.items(in: .main) where ids.count < minStickers { add(item.id) }
        return ids
    }

    // MARK: Widget

    private func writeWidget(days: [SharedWidgetDay], model: AppModel, root: URL) {
        let folder = root.appendingPathComponent("Widget", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var keep = Set(["days.json"])
        for day in days {
            guard let file = day.artworkFile, let item = model.library.item(id: day.id),
                  let name = item.primaryArtworkName else { continue }
            keep.insert(file)
            let url = folder.appendingPathComponent(file)
            if FileManager.default.fileExists(atPath: url.path) { continue }
            if let image = ArtworkProvider.shared.loadSync(named: name, maxPixel: 360),
               let data = image.pngData() {
                try? data.write(to: url, options: .atomic)
            }
        }
        removeFiles(in: folder, except: keep)

        let file = SharedWidgetFile(days: days)
        let url = folder.appendingPathComponent("days.json")
        guard let data = try? JSONEncoder().encode(file) else { return }
        if (try? Data(contentsOf: url)) == data { return }
        try? data.write(to: url, options: .atomic)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Stickers

    private func writeStickers(ids: [String], model: AppModel, root: URL) async {
        let folder = root.appendingPathComponent("Stickers", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var stickers: [SharedStickerIndex.Sticker] = []
        for id in ids {
            guard let item = model.library.item(id: id) else { continue }
            let file = "\(id)_d\(Self.stickerDesign).png"
            let url = folder.appendingPathComponent(file)
            if !FileManager.default.fileExists(atPath: url.path) {
                guard let data = Self.renderSticker(item) else { continue }
                try? data.write(to: url, options: .atomic)
                // A short pause between images keeps scrolling smooth; the drawer fills in over a few seconds.
                try? await Task.sleep(nanoseconds: 40_000_000)
            }
            let label = item.primaryTranslation.isEmpty ? item.japanese : "\(item.japanese), \(item.primaryTranslation)"
            stickers.append(.init(id: id, file: file, label: label))
        }
        removeFiles(in: folder, except: Set(stickers.map(\.file) + ["index.json"]))

        let index = SharedStickerIndex(stickers: stickers)
        let url = folder.appendingPathComponent("index.json")
        guard let data = try? JSONEncoder().encode(index), (try? Data(contentsOf: url)) != data else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// A 408 × 408 PNG with see-through corners: the word in its own design.
    static func renderSticker(_ item: Onomatopoeia) -> Data? {
        let artwork = item.primaryArtworkName.flatMap {
            ArtworkProvider.shared.loadSync(named: $0, maxPixel: stickerPixels)
        }
        let view = StickerArtView(item: item, artwork: artwork)
            .frame(width: stickerPixels, height: stickerPixels)
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: stickerPixels, height: stickerPixels)
        renderer.scale = 1
        renderer.isOpaque = false
        return renderer.uiImage?.pngData()
    }

    // MARK: Files

    private func copyFontsIfNeeded(to root: URL) {
        let folder = root.appendingPathComponent("Fonts", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var urls: [URL] = []
        for sub in [nil, "Fonts", "Resources/Fonts"] as [String?] {
            urls += Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: sub) ?? []
        }
        for url in urls {
            let target = folder.appendingPathComponent(url.lastPathComponent)
            if !FileManager.default.fileExists(atPath: target.path) {
                try? FileManager.default.copyItem(at: url, to: target)
            }
        }
    }

    private func removeFiles(in folder: URL, except keep: Set<String>) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names where !keep.contains(name) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}

/// The sticker: a rounded card in the word's colours, its artwork and the word
/// in its own typeface. Drawn at 408 px; the corners stay see-through.
struct StickerArtView: View {
    let item: Onomatopoeia
    let artwork: UIImage?

    var body: some View {
        let size = SharedContentExporter.stickerPixels
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
                .fill(item.background)
            VStack(spacing: size * 0.02) {
                Group {
                    if let artwork {
                        Image(uiImage: artwork).resizable().scaledToFit()
                    } else {
                        PlaceholderArtwork(item: item)
                    }
                }
                .frame(width: size * 0.56, height: size * 0.5)
                Text(item.japanese)
                    .font(MatopeFont.display(item.typeface, size: displaySize(for: item.japanese, width: size * 0.84,
                                                                              maxSize: size * 0.2)))
                    .tracking(CGFloat(item.style?.tracking ?? 0))
                    .foregroundStyle(item.primaryText)
                    .lineLimit(1)
                Text(item.romaji)
                    .font(MatopeFont.monoFixed(size * 0.04))
                    .tracking(size * 0.012)
                    .foregroundStyle(item.secondaryText)
                    .lineLimit(1)
            }
            .padding(size * 0.06)
        }
        .padding(size * 0.02)
    }
}
