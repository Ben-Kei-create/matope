import SwiftUI

/// Bundled Google Fonts (SIL Open Font License, see Resources/Fonts/OFL-*.txt).
enum MatopeFont {
    enum Name {
        static let gothicBlack = "ZenKakuGothicNew-Black"
        static let gothicMedium = "ZenKakuGothicNew-Medium"
        static let minchoBlack = "ZenOldMincho-Black"
        static let roundedBlack = "ZenMaruGothic-Black"
        static let serif = "InstrumentSerif-Regular"
        static let serifItalic = "InstrumentSerif-Italic"
        static let mono = "SpaceMono-Regular"
        static let monoBold = "SpaceMono-Bold"
    }

    /// The big Japanese word. Fixed size: it is artwork, not body text.
    static func display(_ face: JapaneseTypeface, size: CGFloat) -> Font {
        .custom(fontName(face), fixedSize: size)
    }

    static func fontName(_ face: JapaneseTypeface) -> String {
        switch face {
        case .gothic: return Name.gothicBlack
        case .mincho: return Name.minchoBlack
        case .rounded: return Name.roundedBlack
        }
    }

    /// Japanese example sentences and labels.
    static func japaneseText(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(Name.gothicMedium, size: size, relativeTo: style)
    }

    /// English meanings and editorial headlines.
    static func serif(_ size: CGFloat, italic: Bool = false, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(italic ? Name.serifItalic : Name.serif, size: size, relativeTo: style)
    }

    /// Romaji, labels, small UI.
    static func mono(_ size: CGFloat, bold: Bool = false, relativeTo style: Font.TextStyle = .caption) -> Font {
        .custom(bold ? Name.monoBold : Name.mono, size: size, relativeTo: style)
    }

    static func monoFixed(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? Name.monoBold : Name.mono, fixedSize: size)
    }
}

/// Neutral "paper" palette for the gallery, collection and store screens.
enum Paper {
    static let background = Color(hex: "#F2EFE8")
    static let ink = Color(hex: "#151515")
    static let muted = Color(hex: "#77736B")
    static let rule = Color(hex: "#D9D4C9")
}

/// Size of the Japanese word for a page width, so 2- and 6-character words both sit well.
func displaySize(for text: String, width: CGFloat, maxSize: CGFloat) -> CGFloat {
    let count = max(text.count, 2)
    return min(maxSize, width / CGFloat(count) * 0.92)
}
