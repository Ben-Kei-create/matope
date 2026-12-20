import SwiftUI

/// The ad bar at the bottom of the viewer. Shows the connected ad provider's
/// banner, or a quiet placeholder until an ad SDK is set up.
struct AdBannerSlot: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let height = model.adBarHeight
        ZStack {
            Color.black.opacity(0.92)
            if let provider = AdService.provider {
                provider.makeBanner(unitID: model.monetization.ads.bannerUnitID)
            } else {
                HStack(spacing: 10) {
                    Text("AD")
                        .font(MatopeFont.monoFixed(9, bold: true))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(.white.opacity(0.4), lineWidth: 0.5))
                    Text("Advertisement space · 320×50")
                        .font(MatopeFont.monoFixed(10))
                }
                .foregroundStyle(.white.opacity(0.45))
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Advertisement")
    }
}
