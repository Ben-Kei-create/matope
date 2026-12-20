import Foundation
import UIKit

/// Links and IDs from Resources/Data/app.json, so they can be filled in
/// without touching Swift code. Empty values hide their row.
struct AppInfo: Decodable {
    let supportEmail: String?
    let privacyPolicyURL: String?
    let termsURL: String?
    let websiteURL: String?
    let appStoreID: String?

    static let fallback = AppInfo(
        supportEmail: nil,
        privacyPolicyURL: nil,
        termsURL: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/",
        websiteURL: nil,
        appStoreID: nil
    )

    static func load(locator: AssetLocator = .shared) -> AppInfo {
        guard let url = locator.url(for: "app", kind: .data),
              let data = try? Data(contentsOf: url),
              let info = try? JSONDecoder().decode(AppInfo.self, from: data) else {
            return .fallback
        }
        return info
    }

    var privacyPolicy: URL? { Self.link(privacyPolicyURL) }
    var terms: URL? { Self.link(termsURL) }
    var website: URL? { Self.link(websiteURL) }

    /// App Store page, for sharing the app.
    var appStorePage: URL? {
        guard let id = Self.clean(appStoreID) else { return nil }
        return URL(string: "https://apps.apple.com/app/id\(id)")
    }

    /// Opens the App Store's "Write a Review" sheet for this app.
    var writeReview: URL? {
        guard let id = Self.clean(appStoreID) else { return nil }
        return URL(string: "https://apps.apple.com/app/id\(id)?action=write-review")
    }

    /// mailto: with the version and device filled in, so replies can help quickly.
    func contactMail(subject: String = "MATOPE feedback") -> URL? {
        guard let email = Self.clean(supportEmail) else { return nil }
        let device = UIDevice.current
        let body = "\n\n\n—\nMATOPE \(Self.versionString)\n\(device.model), iOS \(device.systemVersion)"
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = email
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body)
        ]
        return components.url
    }

    /// "1.0 (1)"
    static var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    static var shortVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private static func clean(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty, !value.uppercased().contains("REPLACE") else { return nil }
        return value
    }

    private static func link(_ value: String?) -> URL? {
        guard let value = clean(value), let url = URL(string: value), url.scheme != nil else { return nil }
        return url
    }
}
