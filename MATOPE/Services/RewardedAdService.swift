import Foundation
import Observation
import UIKit
#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif
#if canImport(UserMessagingPlatform)
import UserMessagingPlatform
#endif

/// The opt-in reward video (Google AdMob).
///
/// Order at launch, as Google and Apple expect:
/// 1. Google's consent message (UMP), shown only where the law needs it (EEA, UK, etc.)
/// 2. App Tracking Transparency, once
/// 3. Start the Mobile Ads SDK and load one video in the background
///
/// A video plays only when the person taps "Watch a video". Nothing is shown
/// while they browse. Debug builds always use Google's test ads.
@MainActor
@Observable
final class RewardedAdService: NSObject {
    /// A video is loaded and can play now.
    private(set) var isReady = false
    private(set) var isLoading = false
    private(set) var isShowing = false
    /// Google's privacy choices form must be reachable from Settings (EEA/UK).
    private(set) var privacyOptionsRequired = false
    /// The SDK is in the build and the config allows reward videos.
    private(set) var isAvailable = false
    /// Google's SDK has started (after consent), so ads such as the banner may load.
    private(set) var sdkReady = false

    @ObservationIgnored private var config: MonetizationConfig.Rewarded = .fallback
    @ObservationIgnored private var prepared = false
    @ObservationIgnored private var sdkStarted = false
    @ObservationIgnored private var onReward: (() -> Void)?
    @ObservationIgnored private var onFinish: ((Bool) -> Void)?
    @ObservationIgnored private var earnedThisShow = false
    @ObservationIgnored private var retryDelay: UInt64 = 5
    /// The loaded RewardedAd (kept untyped so this file builds without the SDK).
    @ObservationIgnored private var loadedAd: AnyObject?

    /// Call once the start screen has gone.
    func prepare(config: MonetizationConfig.Rewarded, bannerWanted: Bool = false) async {
        guard !prepared else { return }
        prepared = true
        self.config = config
        #if canImport(GoogleMobileAds)
        let rewardedWanted = config.enabled && config.effectiveAdUnitID != nil
        guard rewardedWanted || bannerWanted else { return }
        isAvailable = rewardedWanted
        await gatherConsent()
        if config.requestTrackingAuthorization {
            await TrackingConsent.requestIfNeeded()
        }
        startSDKIfAllowed()
        await load()
        #endif
    }

    /// Plays the video. `onReward` runs once if the person watched to the end;
    /// `onFinish` runs when the video closes (true = reward earned).
    func show(onReward: @escaping () -> Void, onFinish: @escaping (Bool) -> Void) {
        #if canImport(GoogleMobileAds)
        guard let ad = rewardedAd, !isShowing, let presenter = UIApplication.topViewController() else {
            onFinish(false)
            Task { await load() }
            return
        }
        self.onReward = onReward
        self.onFinish = onFinish
        earnedThisShow = false
        isShowing = true
        ad.present(from: presenter) { [weak self] in
            Task { @MainActor in self?.grantReward() }
        }
        #else
        onFinish(false)
        #endif
    }

    /// Google's form for changing ad privacy choices (shown from Settings).
    func presentPrivacyOptions() async {
        #if canImport(UserMessagingPlatform)
        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: UIApplication.topViewController())
        } catch {
            // Nothing to do: the form couldn't open right now.
        }
        refreshPrivacyStatus()
        startSDKIfAllowed()
        #endif
    }

    // MARK: Private

    private func grantReward() {
        guard !earnedThisShow else { return }
        earnedThisShow = true
        onReward?()
    }

    private func finishShow() {
        isShowing = false
        isReady = false
        let earned = earnedThisShow
        let finish = onFinish
        onReward = nil
        onFinish = nil
        finish?(earned)
        Task { await load() }
    }

    private func gatherConsent() async {
        #if canImport(UserMessagingPlatform)
        do {
            try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
            try await ConsentForm.loadAndPresentIfRequired(from: UIApplication.topViewController())
        } catch {
            // Keep going: canRequestAds below still reflects any earlier choice.
        }
        refreshPrivacyStatus()
        #endif
    }

    private func refreshPrivacyStatus() {
        #if canImport(UserMessagingPlatform)
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        #endif
    }

    private var canRequestAds: Bool {
        #if canImport(UserMessagingPlatform)
        return ConsentInformation.shared.canRequestAds
        #else
        return true
        #endif
    }

    private func startSDKIfAllowed() {
        #if canImport(GoogleMobileAds)
        guard !sdkStarted, canRequestAds else { return }
        sdkStarted = true
        MobileAds.shared.start(completionHandler: nil)
        sdkReady = true
        #endif
    }

    private func load() async {
        #if canImport(GoogleMobileAds)
        guard isAvailable, sdkStarted, !isLoading, rewardedAd == nil,
              let unitID = config.effectiveAdUnitID else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let ad = try await RewardedAd.load(with: unitID, request: Request())
            ad.fullScreenContentDelegate = self
            rewardedAd = ad
            isReady = true
            retryDelay = 5
        } catch {
            isReady = false
            // No fill or no network: try again later, waiting longer each time (max 5 minutes).
            let wait = retryDelay
            retryDelay = min(retryDelay * 2, 300)
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: wait * 1_000_000_000)
                await self?.load()
            }
        }
        #endif
    }
}

#if canImport(GoogleMobileAds)
extension RewardedAdService {
    fileprivate var rewardedAd: RewardedAd? {
        get { loadedAd as? RewardedAd }
        set { loadedAd = newValue }
    }
}

extension RewardedAdService: FullScreenContentDelegate {
    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in
            self.rewardedAd = nil
            self.finishShow()
        }
    }

    nonisolated func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in
            self.rewardedAd = nil
            self.finishShow()
        }
    }
}
#endif

extension UIApplication {
    /// The view controller on top (inside any sheet), to present full-screen content from.
    @MainActor
    static func topViewController() -> UIViewController? {
        let scenes = shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes
            .filter { $0.activationState == .foregroundActive }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
            ?? scenes.flatMap(\.windows).first { $0.isKeyWindow }
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}
