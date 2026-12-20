import AppTrackingTransparency
import UIKit

/// App Tracking Transparency. Asked once, only when a real ad network is
/// connected (AdService.provider is set) and monetization.json allows it.
/// With the placeholder ad bar nothing tracks, so nothing is asked.
@MainActor
enum TrackingConsent {
    static var status: ATTrackingManager.AuthorizationStatus {
        ATTrackingManager.trackingAuthorizationStatus
    }

    static var statusTitle: String {
        switch status {
        case .authorized: return "Allowed"
        case .denied: return "Not allowed"
        case .restricted: return "Restricted"
        case .notDetermined: return "Not asked yet"
        @unknown default: return "Unknown"
        }
    }

    /// Call after the start screen, once the app is on screen and active.
    static func requestIfNeeded(config: MonetizationConfig) async {
        guard config.ads.enabled,
              config.ads.requestTrackingAuthorization ?? true,
              AdService.provider != nil,
              status == .notDetermined,
              UIApplication.shared.applicationState == .active else { return }
        // A short pause so the prompt doesn't land on top of the first artwork.
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }
}
