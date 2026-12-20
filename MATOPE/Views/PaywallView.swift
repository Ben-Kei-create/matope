import StoreKit
import SwiftUI

/// In-app purchase that unlocks more words. One-time purchases only.
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var notice: String?
    @State private var restoring = false

    var body: some View {
        let purchases = model.purchases

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    header
                    benefits

                    if purchases.isLoadingProducts {
                        ProgressView().frame(maxWidth: .infinity).padding(.vertical, 20)
                    } else if purchases.products.isEmpty {
                        storeUnavailable
                    } else {
                        VStack(spacing: 12) {
                            ForEach(purchases.products, id: \.id) { product in
                                ProductRow(product: product,
                                           entry: purchases.config.entry(forProduct: product.id),
                                           owned: purchases.purchasedProductIDs.contains(product.id),
                                           busy: purchases.purchasingProductID == product.id) {
                                    Task {
                                        if await model.buy(product) { dismiss() }
                                    }
                                }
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

    /// What a purchase gives, in three short lines.
    private var benefits: some View {
        VStack(alignment: .leading, spacing: 12) {
            BenefitRow(symbol: "square.stack.3d.up", text: "Every locked word, with its own artwork, meaning and examples")
            BenefitRow(symbol: "speaker.wave.2", text: "Pronunciation for each word")
            BenefitRow(symbol: "infinity", text: "Yours to keep: pay once, no subscription")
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

            Text("One-time purchases, charged to your Apple ID. No subscription, no account, nothing renews.")
                .font(MatopeFont.mono(10))
                .foregroundStyle(Paper.muted)
                .fixedSize(horizontal: false, vertical: true)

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
                        Label("Owned", systemImage: "checkmark")
                            .font(MatopeFont.mono(12, bold: true))
                    } else {
                        Text(product.displayPrice)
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
            .accessibilityLabel(owned ? "Owned" : "Buy \(entry?.headline ?? product.displayName) for \(product.displayPrice)")
        }
        .padding(18)
        .background(Paper.card, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6)
            .stroke(entry?.badge != nil && !owned ? Paper.ink : Color.clear, lineWidth: 1))
    }
}
