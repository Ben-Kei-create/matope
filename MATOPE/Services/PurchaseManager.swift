import Foundation
import Observation
import StoreKit

/// StoreKit 2 purchases that unlock more words.
///
/// Products are non-consumables listed in monetization.json; each one unlocks
/// one or more packs (`packId` on a word). Product IDs there are placeholders
/// until the products exist in App Store Connect.
@MainActor
@Observable
final class PurchaseManager {
    private(set) var products: [Product] = []
    private(set) var unlockedPackIDs: Set<String> = []
    private(set) var purchasedProductIDs: Set<String> = []
    private(set) var isLoadingProducts = false
    private(set) var purchasingProductID: String?
    var errorMessage: String?

    let config: MonetizationConfig
    @ObservationIgnored private var updatesTask: Task<Void, Never>?
    @ObservationIgnored private var started = false

    init(config: MonetizationConfig) {
        self.config = config
    }

    var hasPurchasedAnything: Bool { !purchasedProductIDs.isEmpty }

    func isUnlocked(_ item: Onomatopoeia) -> Bool {
        guard let pack = item.packId, !pack.isEmpty else { return true }
        return unlockedPackIDs.contains("*") || unlockedPackIDs.contains(pack)
    }

    func start() async {
        guard !started else { return }
        started = true
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                guard case .verified(let transaction) = update else { continue }
                await transaction.finish()
                await self?.refreshEntitlements()
            }
        }
        await refreshEntitlements()
        await loadProducts()
    }

    func loadProducts() async {
        guard !config.productIDs.isEmpty else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let fetched = try await Product.products(for: config.productIDs)
            let order = config.productIDs
            products = fetched.sorted {
                (order.firstIndex(of: $0.id) ?? .max) < (order.firstIndex(of: $1.id) ?? .max)
            }
        } catch {
            errorMessage = String(localized: "The store isn't available right now.")
        }
    }

    enum PurchaseOutcome {
        case purchased
        case pending
        case cancelled
        case failed
    }

    enum RestoreOutcome {
        case restored
        case nothingToRestore
        case failed
    }

    @discardableResult
    func purchase(_ product: Product) async -> PurchaseOutcome {
        purchasingProductID = product.id
        errorMessage = nil
        defer { purchasingProductID = nil }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    await refreshEntitlements()
                    return .purchased
                }
                errorMessage = String(localized: "The purchase couldn't be verified.")
                return .failed
            case .pending:
                // Ask to Buy or a payment check: it unlocks by itself once approved.
                errorMessage = String(localized: "Waiting for approval. The words unlock as soon as it goes through.")
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .cancelled
            }
        } catch {
            errorMessage = String(localized: "The purchase didn't go through.")
            return .failed
        }
    }

    @discardableResult
    func restore() async -> RestoreOutcome {
        errorMessage = nil
        do {
            try await AppStore.sync()
        } catch {
            errorMessage = String(localized: "Purchases couldn't be restored right now.")
            await refreshEntitlements()
            return .failed
        }
        await refreshEntitlements()
        return purchasedProductIDs.isEmpty ? .nothingToRestore : .restored
    }

    func refreshEntitlements() async {
        var packs = Set<String>()
        var purchased = Set<String>()
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil else { continue }
            purchased.insert(transaction.productID)
            packs.formUnion(config.packIDs(forProduct: transaction.productID))
        }
        unlockedPackIDs = packs
        purchasedProductIDs = purchased
    }
}
