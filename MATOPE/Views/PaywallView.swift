import StoreKit
import SwiftUI

/// In-app purchase that unlocks more words.
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let purchases = model.purchases

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("More words.\nMore worlds.")
                            .font(MatopeFont.serif(44, relativeTo: .largeTitle))
                        Text(model.lockedCount > 0
                             ? "\(model.lockedCount) more artworks are waiting in this edition, and new ones arrive with each volume."
                             : "Everything in this edition is unlocked. Thank you.")
                            .font(MatopeFont.serif(19, italic: true))
                            .foregroundStyle(Paper.muted)
                    }
                    .foregroundStyle(Paper.ink)

                    if purchases.isLoadingProducts {
                        ProgressView().frame(maxWidth: .infinity)
                    } else if purchases.products.isEmpty {
                        Text("The store isn't connected yet. Products appear here once they're set up in App Store Connect (or a StoreKit configuration file is selected in Xcode).")
                            .font(MatopeFont.mono(11))
                            .foregroundStyle(Paper.muted)
                    } else {
                        ForEach(purchases.products, id: \.id) { product in
                            ProductRow(product: product,
                                       entry: purchases.config.entry(forProduct: product.id),
                                       owned: purchases.purchasedProductIDs.contains(product.id),
                                       busy: purchases.purchasingProductID == product.id) {
                                Task { await purchases.purchase(product) }
                            }
                        }
                    }

                    if let message = purchases.errorMessage {
                        Text(message)
                            .font(MatopeFont.mono(11))
                            .foregroundStyle(.red)
                    }

                    Button("Restore Purchases") {
                        Task { await purchases.restore() }
                    }
                    .font(MatopeFont.mono(12, bold: true))
                    .foregroundStyle(Paper.ink)

                    Text("One-time purchases. No subscription. No account needed.")
                        .font(MatopeFont.mono(10))
                        .foregroundStyle(Paper.muted)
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
        .tint(Paper.ink)
        .preferredColorScheme(.light)
        .task {
            if purchases.products.isEmpty { await purchases.loadProducts() }
        }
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
            VStack(alignment: .leading, spacing: 4) {
                Text(entry?.headline ?? product.displayName)
                    .font(MatopeFont.serif(24))
                    .foregroundStyle(Paper.ink)
                Text(entry?.detail ?? product.description)
                    .font(MatopeFont.mono(11))
                    .foregroundStyle(Paper.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button(action: buy) {
                Group {
                    if busy {
                        ProgressView()
                    } else {
                        Text(owned ? "Owned" : product.displayPrice)
                            .font(MatopeFont.mono(12, bold: true))
                    }
                }
                .frame(minWidth: 72)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .foregroundStyle(owned ? Paper.ink : Paper.background)
                .background(owned ? Color.clear : Paper.ink, in: Capsule())
                .overlay(Capsule().stroke(Paper.ink, lineWidth: owned ? 1 : 0))
            }
            .buttonStyle(.plain)
            .disabled(owned || busy)
        }
        .padding(18)
        .background(Color.white.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))
    }
}
