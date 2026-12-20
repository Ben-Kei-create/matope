import SwiftUI

/// Adapter for an ad network. Add an ad SDK later (e.g. Google AdMob),
/// write a provider that returns its banner view, and set
/// `AdService.provider` at launch. No other screen needs to change.
protocol AdBannerProvider {
    /// Banner height in points (320×50 standard banner = 50).
    var bannerHeight: CGFloat { get }
    @MainActor func makeBanner(unitID: String) -> AnyView
}

enum AdService {
    /// Replace with a real provider once an ad SDK is connected.
    @MainActor static var provider: AdBannerProvider?
}
