import CoreText
import Foundation

/// Registers every bundled .ttf/.otf at launch, so a font only has to be
/// dropped into Resources/Fonts (no Info.plist edit needed).
enum FontRegistrar {
    static func registerBundledFonts() {
        var urls: [URL] = []
        for ext in ["ttf", "otf"] {
            for sub in [nil, "Fonts", "Resources/Fonts"] as [String?] {
                urls += Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: sub) ?? []
            }
        }
        var seen = Set<String>()
        for url in urls where seen.insert(url.lastPathComponent).inserted {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
