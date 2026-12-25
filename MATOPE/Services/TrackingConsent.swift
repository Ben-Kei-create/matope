import AppTrackingTransparency
import UIKit

/// App Tracking Transparency. Asked once, right before the first ad request
/// (after Google's consent message, if one was needed). The answer only
/// decides whether the optional reward videos can be personalised.
@MainActor
enum TrackingConsent {
    static var status: ATTrackingManager.AuthorizationStatus {
        ATTrackingManager.trackingAuthorizationStatus
    }

    static var statusTitle: String {
        switch status {
        case .authorized: return String(localized: "Allowed")
        case .denied: return String(localized: "Not allowed")
        case .restricted: return String(localized: "Restricted")
        case .notDetermined: return String(localized: "Not asked yet")
        @unknown default: return String(localized: "Unknown")
        }
    }

    static func requestIfNeeded() async {
        guard status == .notDetermined,
              UIApplication.shared.applicationState == .active else { return }
        // A short pause so the prompt doesn't land on top of the first artwork.
        try? await Task.sleep(nanoseconds: 1_200_000_000)
        guard UIApplication.shared.applicationState == .active else { return }
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }
}
