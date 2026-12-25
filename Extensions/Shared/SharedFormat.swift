import CoreText
import SwiftUI
import UIKit

// Shared by the widget and the sticker extension (add this folder to both targets).
// The app writes these files; its side is MATOPE/Services/SharedContainer.swift.

enum MatopeShared {
    /// Must match `SharedContainer.appGroupID` in the app.
    static let appGroupID = "group.com.benkeicreate.matope"

    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroupID) ?? .standard
    }

    private static var fontsRegistered = false

    /// Registers the fonts the app copied into the shared folder, so the words
    /// keep their own typefaces outside the app.
    static func registerFonts() {
        guard !fontsRegistered, let folder else { return }
        fontsRegistered = true
        let fonts = folder.appendingPathComponent("Fonts", isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: fonts.path)) ?? []
        for name in names where name.hasSuffix(".ttf") || name.hasSuffix(".otf") {
            CTFontManagerRegisterFontsForURL(fonts.appendingPathComponent(name) as CFURL, .process, nil)
        }
    }

    static func fontName(typeface: String) -> String {
        switch typeface {
        case "mincho": return "ZenOldMincho-Black"
        case "rounded": return "ZenMaruGothic-Black"
        default: return "ZenKakuGothicNew-Black"
        }
    }
}

/// One day of the widget. Same fields as `SharedWidgetDay` in the app.
struct WidgetDay: Codable, Hashable {
    var date: String
    var id: String
    var japanese: String
    var romaji: String
    var translation: String
    var background: String
    var primary: String
    var secondary: String
    var typeface: String
    var artworkFile: String?

    /// Shown before the app has written anything (and in the widget gallery).
    static let sample = WidgetDay(date: "", id: "00001", japanese: "キラキラ", romaji: "KIRA KIRA",
                                  translation: "Sparkling", background: "#0B1026", primary: "#FFF3C4",
                                  secondary: "#8C94C9", typeface: "gothic", artworkFile: nil)
}

struct WidgetFile: Codable {
    var version: Int
    var days: [WidgetDay]
}

/// The sticker drawer. Same fields as `SharedStickerIndex` in the app.
struct StickerIndex: Codable {
    struct Sticker: Codable {
        var id: String
        var file: String
        var label: String
    }
    var version: Int
    var stickers: [Sticker]
}

extension Color {
    /// "#RRGGBB" or "#RRGGBBAA"; mid grey if it can't be read.
    init(matopeHex hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6 || s.count == 8, let value = UInt64(s, radix: 16) else {
            self = Color(white: 0.5)
            return
        }
        let hasAlpha = s.count == 8
        let r = Double((value >> (hasAlpha ? 24 : 16)) & 0xFF) / 255
        let g = Double((value >> (hasAlpha ? 16 : 8)) & 0xFF) / 255
        let b = Double((value >> (hasAlpha ? 8 : 0)) & 0xFF) / 255
        let a = hasAlpha ? Double(value & 0xFF) / 255 : 1
        self = Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}
