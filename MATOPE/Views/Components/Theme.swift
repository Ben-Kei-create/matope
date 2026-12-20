import SwiftUI
import UIKit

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

/// Neutral "paper" palette for the gallery, collection, store and settings screens.
/// Light is warm paper; dark is a gallery wall at night. Follows the Appearance setting.
enum Paper {
    static let background = dynamic(light: "#F2EFE8", dark: "#141413")
    static let ink = dynamic(light: "#151515", dark: "#EDEAE3")
    static let muted = dynamic(light: "#77736B", dark: "#9A958B")
    static let rule = dynamic(light: "#D9D4C9", dark: "#34322E")
    /// Cards and rows that sit on the paper.
    static let card = dynamic(light: "#FFFFFF99", dark: "#FFFFFF12")

    private static func dynamic(light: String, dark: String) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

/// Applies the person's Appearance choice to a paper screen.
struct PaperScreen: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content
            .tint(Paper.ink)
            // Text grows with Dynamic Type, up to a size the layouts still hold.
            .dynamicTypeSize(...DynamicTypeSize.accessibility3)
            .preferredColorScheme(model.store.appearance.colorScheme ?? Self.deviceScheme)
    }

    /// The device's own light/dark setting. The viewer overrides the window's
    /// scheme to match each word, so "System" has to read the screen instead.
    static var deviceScheme: ColorScheme {
        UIScreen.main.traitCollection.userInterfaceStyle == .dark ? .dark : .light
    }
}

/// Haptic feedback that respects the Haptics setting.
struct MatopeHaptic<T: Equatable>: ViewModifier {
    @Environment(AppModel.self) private var model
    let feedback: SensoryFeedback
    let trigger: T

    func body(content: Content) -> some View {
        content.sensoryFeedback(feedback, trigger: trigger) { _, _ in
            model.store.hapticsEnabled
        }
    }
}

extension View {
    func paperScreen() -> some View { modifier(PaperScreen()) }

    func matopeHaptic<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View {
        modifier(MatopeHaptic(feedback: feedback, trigger: trigger))
    }
}

/// Size of the Japanese word for a page width, so 2- and 6-character words both sit well.
func displaySize(for text: String, width: CGFloat, maxSize: CGFloat) -> CGFloat {
    let count = max(text.count, 2)
    return min(maxSize, width / CGFloat(count) * 0.92)
}
