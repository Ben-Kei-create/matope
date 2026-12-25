import Foundation

/// The language the app's own buttons and labels are running in. It follows
/// the iPhone (or MATOPE's own language in iOS Settings) and is set at launch.
/// Not to be confused with `MeaningLanguage`, which the person picks in the app.
enum AppLanguage {
    /// "en", "es", "pt-BR" ...: the localization iOS chose for this launch.
    static var current: String { Bundle.main.preferredLocalizations.first ?? "en" }

    /// The text for the current language from a `{ "es": "...", "pt-BR": "..." }`
    /// table in a data file, or `fallback` (the English) when there is none.
    static func pick(_ table: [String: String]?, fallback: String) -> String {
        guard let table, !table.isEmpty else { return fallback }
        let code = current
        if let exact = table[code], !exact.isEmpty { return exact }
        let base = code.split(separator: "-").first.map(String.init) ?? code
        if let match = table.first(where: { $0.key.split(separator: "-").first.map(String.init) == base }),
           !match.value.isEmpty {
            return match.value
        }
        return fallback
    }
}
