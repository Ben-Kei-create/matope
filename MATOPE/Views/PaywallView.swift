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
        model.purchases.products.filter { product in
            guard let entry = model.purchases.config.entry(forProduct: product.id) else { return false }
            return entry.kind == .oneTime && model.offersSomething(entry)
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
                    if model.lockedCount > 0 { freeWays }
                    benefits

                    if purchases.isLoadingProducts {
                        ProgressView().frame(maxWidth: .infinity).padding(.vertical, 20)
                    } else if purchases.products.isEmpty {
                        storeUnavailable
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
        .task {
            if purchases.products.isEmpty { await purchases.loadProducts() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("More words.\nMore worlds.")
                .font(MatopeFont.serif(44, relativeTo: .largeTitle))
                .accessibilityAddTraits(.isHeader)
            Text(model.lockedCount > 0
                 ? "\(model.lockedCount) more artworks are waiting in this edition."
                 : "Everything in this edition is unlocked. Thank you.")
                .font(MatopeFont.serif(19, italic: true))
                .foregroundStyle(Paper.muted)
        }
        .foregroundStyle(Paper.ink)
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
        return VStack(alignment: .leading, spacing: 14) {
            Text("FREE")
                .font(MatopeFont.monoFixed(10, bold: true))
                .tracking(3)
                .foregroundStyle(Paper.muted)
                .accessibilityAddTraits(.isHeader)
            if daily > 0 {
                BenefitRow(symbol: "sunrise",
                           text: daily == 1 ? "A new word opens every day, on its own."
                                            : "\(daily) new words open every day, on their own.")
            }
            if model.canWatchRewardedVideo {
                Button {
                    model.watchRewardedVideo()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.rectangle")
                            .accessibilityHidden(true)
                        Text("Watch a short video, keep \(rewarded.wordsPerVideo) words")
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
                Text("Only when you choose. Words opened this way stay open.")
                    .font(MatopeFont.mono(10))
                    .foregroundStyle(Paper.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// What a purchase gives, in three short lines.
    private var benefits: some View {
        VStack(alignment: .leading, spacing: 12) {
            BenefitRow(symbol: "square.stack.3d.up", text: "Every locked word, with its own artwork, meaning and examples")
            BenefitRow(symbol: "speaker.wave.2", text: "Pronunciation for each word")
            BenefitRow(symbol: "infinity", text: "Yours to keep: pay once, no account")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Paper.rule, lineWidth: 1))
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
                    case .restored: notice = "Purchases restored."
                    case .nothingToRestore: notice = "No earlier purchases were found for this Apple ID."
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
        let unit: String
        switch period.unit {
        case .day: unit = "day"
        case .week: unit = "week"
        case .month: unit = "month"
        case .year: unit = "year"
        @unknown default: unit = "period"
        }
        let length = period.value == 1 ? unit : "\(period.value) \(unit)s"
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
