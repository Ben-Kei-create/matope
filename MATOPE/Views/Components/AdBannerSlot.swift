import SwiftUI

/// The ad bar at the bottom of the viewer. Shows the connected ad provider's
/// banner, or a quiet placeholder until an ad SDK is set up.
struct AdBannerSlot: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let height = model.adBarHeight
        let item = model.currentItem
        let tint = item?.secondaryText ?? .white
        ZStack {
            AdBarBackground(item: item)
            if let provider = AdService.provider {
                provider.makeBanner(unitID: model.monetization.ads.bannerUnitID)
            } else {
                HStack(spacing: 10) {
                    Text("AD")
                        .font(MatopeFont.monoFixed(9, bold: true))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(tint.opacity(0.5), lineWidth: 0.5))
                    Text("Advertisement space · 320×50")
                        .font(MatopeFont.monoFixed(10))
                }
                .foregroundStyle(tint.opacity(0.7))
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            Rectangle().fill(tint.opacity(0.18)).frame(height: 0.5)
        }
        .animation(.easeInOut(duration: 0.35), value: model.currentID)
        .accessibilityLabel("Advertisement")
    }
}

/// The bar takes on the current word's colour, a shade deeper, so it sits
/// inside the artwork instead of cutting across it.
struct AdBarBackground: View {
    let item: Onomatopoeia?

    var body: some View {
        ZStack {
            (item?.background ?? .black)
            Color.black.opacity((item?.isDarkBackground ?? true) ? 0.25 : 0.06)
        }
    }
}
