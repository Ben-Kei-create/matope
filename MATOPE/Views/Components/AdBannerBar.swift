import SwiftUI
import UIKit
#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif

/// Size of the AdMob adaptive banner for the screen width.
enum BannerAdSize {
    @MainActor static var width: CGFloat { UIScreen.main.bounds.width }

    /// 0 when the Google Mobile Ads SDK isn't in the build.
    @MainActor static var height: CGFloat {
        #if canImport(GoogleMobileAds)
        return largeAnchoredAdaptiveBanner(width: width).size.height
        #else
        return 0
        #endif
    }
}

/// The ad bar at the bottom of the viewer. The bar takes on the current
/// word's colour, so it sits inside the artwork instead of cutting across it.
struct AdBannerBar: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let item = model.currentItem
        let tint = item?.secondaryText ?? .white
        ZStack {
            AdBarBackground(item: item)
            #if canImport(GoogleMobileAds)
            if let unitID = model.monetization.banner.effectiveAdUnitID {
                BannerAdView(unitID: unitID, width: BannerAdSize.width)
                    .frame(width: BannerAdSize.width, height: BannerAdSize.height)
            }
            #endif
        }
        .frame(height: BannerAdSize.height)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            Rectangle().fill(tint.opacity(0.18)).frame(height: 0.5)
        }
        .animation(.easeInOut(duration: 0.35), value: model.currentID)
        .accessibilityLabel("Advertisement")
    }
}

struct AdBarBackground: View {
    let item: Onomatopoeia?

    var body: some View {
        ZStack {
            (item?.background ?? .black)
            Color.black.opacity((item?.isDarkBackground ?? true) ? 0.25 : 0.06)
        }
    }
}

#if canImport(GoogleMobileAds)
/// Google's banner, created once and kept while the bar is on screen.
private struct BannerAdView: UIViewRepresentable {
    let unitID: String
    let width: CGFloat

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: largeAnchoredAdaptiveBanner(width: width))
        banner.adUnitID = unitID
        banner.rootViewController = UIApplication.topViewController()
        banner.load(Request())
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {
        if uiView.rootViewController == nil {
            uiView.rootViewController = UIApplication.topViewController()
        }
    }
}
#endif
