import StoreKit
import SwiftUI

/// More words: free ways first (a day's words, a reward video), then
/// one-time purchases, then MATOPE Plus when it is switched on.
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var notice: String?
    @State private var restoring = false
    @State private var showsManageSubscriptions = false

    private var oneTimeProducts: [Product] {
        let products = model.purchases.products.filter { product in
            guard let entry = model.purchases.config.entry(forProduct: product.id) else { return false }
            return entry.kind == .oneTime && model.offersSomething(entry)
        }
        guard let pack = model.paywallPackID else { return products }
        return products.sorted { a, b in
            let aHit = model.purchases.config.entry(forProduct: a.id)?.packIds.contains(pack) == true
            let bHit = model.purchases.config.entry(forProduct: b.id)?.packIds.contains(pack) == true
            if aHit != bHit { return aHit && !bHit }
            return false
        }
    }

    private var subscriptionProducts: [Product] {
        model.purchases.products.filter { product in
            guard let entry = model.purchases.config.entry(forProduct: product.id) else { return false }
            return entry.kind == .subscription && model.offersSomething(entry)
        }
    }

    var body: some View {
        let purchases = model.purchases

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    header
                    if !previewItems.isEmpty { previewStrip }
                    benefits

                    if purchases.isLoadingProducts {
                        ProgressView().frame(maxWidth: .infinity).padding(.vertical, 20)
                    } else if purchases.products.isEmpty {
                        storeUnavailable
                    } else if oneTimeProducts.isEmpty && subscriptionProducts.isEmpty {
                        nothingOffered
                    } else {
                        productList(oneTimeProducts)
                        if !subscriptionProducts.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("MATOPE PLUS")
                                    .font(MatopeFont.monoFixed(10, bold: true))
                                    .tracking(3)
                                    .foregroundStyle(Paper.muted)
                                    .accessibilityAddTraits(.isHeader)
                                productList(subscriptionProducts)
                            }
                        }
                    }

                    // Free ways come after the purchase cards, so the cards are seen first.
                    if model.paywallPackID == nil, model.lockedMainCount > 0,
                       model.monetization.freeWords.dailyUnlocks > 0 || model.rewardedAds.isAvailable {
                        freeWays
                    }

                    if let message = purchases.errorMessage {
                        Label(message, systemImage: "exclamationmark.circle")
                            .font(MatopeFont.mono(11))
                            .foregroundStyle(.red)
                    }
                    if let notice {
                        Label(notice, systemImage: "checkmark.circle")
                            .font(MatopeFont.mono(11))
                            .foregroundStyle(Paper.ink)
                    }

                    footer
                }
                .padding(26)
            }
            .background(Paper.background)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
            }
            .toolbarBackground(Paper.background, for: .navigationBar)
        }
        .paperScreen()
        .manageSubscriptionsSheet(isPresented: $showsManageSubscriptions)
        .onDisappear { model.unlockFocusID = nil }
        .task {
            model.ensureAdsPrepared()
            if purchases.products.isEmpty { await purchases.loadProducts() }
        }
    }

    /// Shows the ad promise only to people who still see the ad bar.
    private var promisesNoAds: Bool {
        model.purchaseRemovesAds && !model.purchases.hasPurchasedAnything
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(headerTitle)
                .font(MatopeFont.serif(44, relativeTo: .largeTitle))
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(MatopeFont.serif(19, italic: true))
                .foregroundStyle(Paper.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Paper.ink)
    }

    private var headerTitle: String {
        if model.paywallPackID == "dialect" { return String(localized: "Dialect words.\nA pack of their own.") }
        if model.paywallPackID == "kango" { return String(localized: "Kango words.\nA pack of their own.") }
        return promisesNoAds ? String(localized: "More words.\nNo interruptions.") : String(localized: "More words.\nMore worlds.")
    }

    private var subtitle: String {
        if let pack = model.paywallPackID {
            let locked = model.library.items.filter { ($0.packId ?? "") == pack && !model.isUnlocked($0) }.count
            if locked == 0 { return String(localized: "Every word in this pack is open. Thank you.") }
            return String(localized: "\(locked) more words in this pack. One purchase opens them, and Barney and Carla too.")
        }
        let locked = model.lockedMainCount
        guard locked > 0 else { return String(localized: "Every word in MATOPE is open. Thank you.") }
        if locked == 1 {
            return promisesNoAds ? String(localized: "1 more word is waiting. One purchase opens it and takes the ad bar away.")
                                 : String(localized: "1 more word is waiting. One purchase opens it.")
        }
        return promisesNoAds ? String(localized: "\(locked) more words are waiting. One purchase opens them all and takes the ad bar away.")
                             : String(localized: "\(locked) more words are waiting. One purchase opens them all.")
    }

    /// A few locked words whose artwork is finished (never a placeholder).
    private var previewItems: [Onomatopoeia] {
        let provider = ArtworkProvider.shared
        let pool: [Onomatopoeia]
        if let pack = model.paywallPackID {
            pool = model.library.items.filter { ($0.packId ?? "") == pack }
        } else {
            pool = model.library.items(in: .main)
        }
        return Array(pool.lazy
            .filter { !model.isUnlocked($0) && provider.hasArtwork(named: $0.primaryArtworkName) }
            .prefix(6))
    }

    private var previewStrip: some View {
        let items = previewItems
        return VStack(alignment: .leading, spacing: 10) {
            Text("WAITING FOR YOU")
                .font(MatopeFont.monoFixed(10, bold: true))
                .tracking(3)
                .foregroundStyle(Paper.muted)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(items) { item in
                        VStack(spacing: 6) {
                            ZStack {
                                item.background
                                ArtworkView(item: item, maxPixel: ArtworkProvider.Size.thumbnail)
                                    .padding(8)
                            }
                            .frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                            Text(item.japanese)
                                .font(MatopeFont.display(item.typeface, size: 12))
                                .foregroundStyle(Paper.ink)
                                .lineLimit(1)
                                .frame(width: 72)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(item.japanese), \(item.romaji)")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func productList(_ products: [Product]) -> some View {
        VStack(spacing: 12) {
            ForEach(products, id: \.id) { product in
                ProductRow(product: product,
                           entry: model.purchases.config.entry(forProduct: product.id),
                           owned: model.purchases.purchasedProductIDs.contains(product.id),
                           busy: model.purchases.purchasingProductID == product.id) {
                    Task {
                        if await model.buy(product) { dismiss() }
                    }
                }
            }
        }
    }

    /// Words that open without paying.
    private var freeWays: some View {
        let rewarded = model.monetization.rewarded
        let daily = model.monetization.freeWords.dailyUnlocks
        var videoNote: String
        if let current = model.videoTarget {
            videoNote = String(localized: "Optional. \(current.japanese) opens first. Unlocked words stay open.")
        } else {
            videoNote = String(localized: "Optional. Unlocked words stay open.")
        }
        if rewarded.maxVideosPerDay > 0 {
            videoNote += " " + (rewarded.maxVideosPerDay == 1 ? String(localized: "One video a day.")
                                                              : String(localized: "Up to \(rewarded.maxVideosPerDay) a day."))
        }
        return VStack(alignment: .leading, spacing: 14) {
            Rectangle().fill(Paper.rule).frame(height: 1)
            Text("OR UNLOCK SLOWLY")
                .font(MatopeFont.monoFixed(10, bold: true))
                .tracking(3)
                .foregroundStyle(Paper.muted)
                .accessibilityAddTraits(.isHeader)
            if daily > 0 {
                BenefitRow(symbol: "sunrise",
                           text: daily == 1 ? String(localized: "1 new word opens on its own every day.")
                                            : String(localized: "\(daily) new words open on their own every day."))
            }
            if model.canWatchRewardedVideo {
                Button {
                    model.watchRewardedVideo()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.rectangle")
                            .accessibilityHidden(true)
                        Text(rewarded.wordsPerVideo == 1 ? "Watch a short video · Open 1 word"
                                                         : "Watch a short video · Open \(rewarded.wordsPerVideo) words")
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if model.rewardedAds.isLoading && !model.rewardedAds.isReady {
                            ProgressView().controlSize(.small)
                        }
                    }
                    .font(MatopeFont.mono(12, bold: true))
                    .padding(.vertical, 12)
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(Paper.ink)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Paper.ink, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(!model.rewardedAds.isReady || model.rewardedAds.isShowing)
                .opacity(model.rewardedAds.isReady ? 1 : 0.5)
                Text(videoNote)
                    .font(MatopeFont.mono(10))
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let limit = model.dailyVideoLimitMessage {
                BenefitRow(symbol: "moon", text: limit)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// What a purchase gives, in a few short lines.
    private var benefits: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.paywallPackID == "dialect" {
                BenefitRow(symbol: "square.stack.3d.up", text: String(localized: "Every word in the Dialect Pack, each with its own design, region, meaning, examples and pronunciation"))
            } else if model.paywallPackID == "kango" {
                BenefitRow(symbol: "square.stack.3d.up", text: String(localized: "Every word in the Kango Pack, each with its reading, common phrase, design, meaning, examples and pronunciation"))
            } else {
                BenefitRow(symbol: "square.stack.3d.up", text: String(localized: "Every word in the main collection, each with its own design, meaning, examples and pronunciation, including words added in updates"))
            }
            BenefitRow(symbol: "waveform", text: String(localized: "Two more voices, Barney and Carla, to read every word"))
            if promisesNoAds {
                BenefitRow(symbol: "eye.slash", text: String(localized: "No ad bar, anywhere in MATOPE"))
            }
            if subscriptionProducts.isEmpty {
                BenefitRow(symbol: "infinity", text: String(localized: "Pay once, keep forever. No account, no subscription."))
            } else {
                BenefitRow(symbol: "infinity", text: String(localized: "Packs are yours to keep. MATOPE Plus can be cancelled anytime."))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Paper.rule, lineWidth: 1))
    }

    /// The store answered, but nothing it sells unlocks words in this version.
    private var nothingOffered: some View {
        Text(model.lockedCount > 0
             ? "Nothing is on sale right now. Words still open for free with a short video."
             : "There is nothing more to buy right now. New words arrive with updates.")
            .font(MatopeFont.serif(18, italic: true))
            .foregroundStyle(Paper.muted)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var storeUnavailable: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The store can't be reached right now. Check your connection and try again.")
                .font(MatopeFont.serif(18, italic: true))
                .foregroundStyle(Paper.muted)
            Button {
                Task { await model.purchases.loadProducts() }
            } label: {
                Label("Try Again", systemImage: "arrow.clockwise")
                    .font(MatopeFont.mono(12, bold: true))
            }
            .buttonStyle(.bordered)
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                restoring = true
                notice = nil
                Task {
                    let outcome = await model.purchases.restore()
                    restoring = false
                    switch outcome {
                    case .restored: notice = String(localized: "Purchases restored.")
                    case .nothingToRestore: notice = String(localized: "No earlier purchases were found for this Apple ID.")
                    case .failed: break
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Text("Restore Purchases")
                    if restoring { ProgressView().controlSize(.small) }
                }
                .font(MatopeFont.mono(12, bold: true))
            }
            .disabled(restoring)
            .foregroundStyle(Paper.ink)

            if subscriptionProducts.isEmpty {
                Text("One-time purchases, charged to your Apple ID. No subscription, no account, nothing renews.")
                    .font(MatopeFont.mono(10))
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Word packs are one-time purchases. MATOPE Plus unlocks every word while it is active. It renews automatically at the price shown unless you cancel at least 24 hours before the end of the current period, and your Apple ID is charged within 24 hours before each renewal. You can manage or cancel it in your App Store account settings.")
                    .font(MatopeFont.mono(10))
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Manage Subscription") { showsManageSubscriptions = true }
                    .font(MatopeFont.mono(12, bold: true))
                    .foregroundStyle(Paper.ink)
            }

            LegalLinks(info: model.appInfo)
        }
    }
}

private struct BenefitRow: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .light))
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(text)
                .font(MatopeFont.serif(17))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Paper.ink)
    }
}

/// Terms and privacy links, shown wherever money is involved.
struct LegalLinks: View {
    let info: AppInfo

    var body: some View {
        HStack(spacing: 18) {
            if let terms = info.terms {
                Link("Terms of Use", destination: terms)
            }
            if let privacy = info.privacyPolicy {
                Link("Privacy Policy", destination: privacy)
            }
        }
        .font(MatopeFont.mono(10, bold: true))
        .foregroundStyle(Paper.muted)
    }
}

private struct ProductRow: View {
    let product: Product
    let entry: MonetizationConfig.ProductEntry?
    let owned: Bool
    let busy: Bool
    let buy: () -> Void

    private var isSubscription: Bool { product.subscription != nil }

    /// "$0.99", or "$2.99 / month" for MATOPE Plus.
    private var priceLabel: String {
        guard let period = product.subscription?.subscriptionPeriod else { return product.displayPrice }
        let n = period.value
        let length: String
        switch period.unit {
        case .day: length = n == 1 ? String(localized: "day") : String(localized: "\(n) days")
        case .week: length = n == 1 ? String(localized: "week") : String(localized: "\(n) weeks")
        case .month: length = n == 1 ? String(localized: "month") : String(localized: "\(n) months")
        case .year: length = n == 1 ? String(localized: "year") : String(localized: "\(n) years")
        @unknown default: length = String(localized: "period")
        }
        return "\(product.displayPrice) / \(length)"
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                if let badge = entry?.badge, !owned {
                    Text(badge.uppercased())
                        .font(MatopeFont.monoFixed(9, bold: true))
                        .tracking(2)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .foregroundStyle(Paper.background)
                        .background(Paper.ink, in: Capsule())
                }
                Text(entry?.headline ?? product.displayName)
                    .font(MatopeFont.serif(24))
                    .foregroundStyle(Paper.ink)
                Text(entry?.detail ?? product.description)
                    .font(MatopeFont.mono(11))
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Button(action: buy) {
                Group {
                    if busy {
                        ProgressView()
                    } else if owned {
                        Label(isSubscription ? "Active" : "Owned", systemImage: "checkmark")
                            .font(MatopeFont.mono(12, bold: true))
                    } else {
                        Text(priceLabel)
                            .font(MatopeFont.mono(12, bold: true))
                    }
                }
                .frame(minWidth: 78)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .foregroundStyle(owned ? Paper.ink : Paper.background)
                .background(owned ? Color.clear : Paper.ink, in: Capsule())
                .overlay(Capsule().stroke(Paper.ink, lineWidth: owned ? 1 : 0))
            }
            .buttonStyle(.plain)
            .disabled(owned || busy)
            .accessibilityLabel(owned ? (isSubscription ? "Active" : "Owned")
                                      : "Buy \(entry?.headline ?? product.displayName) for \(priceLabel)")
        }
        .padding(18)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6)
            .stroke(entry?.badge != nil && !owned ? Paper.ink : Color.clear, lineWidth: 1))
    }
}
