import Observation
import StoreKit

/// Sells one thing: older drives, open for good.
@MainActor
@Observable
final class Purchases {
    nonisolated static let olderDrives = "roadprint.map.once"

    /// What the sales screen can offer right now.
    enum Offer {
        case asking
        case unreachable
        case forSale(Product)
    }

    /// How a tap on the buy button ended. A note is something to tell the person.
    enum Ending: Equatable {
        case opened
        case changedMind
        case note(String)
    }

    private(set) var offer = Offer.asking
    private(set) var isPaid = false
    @ObservationIgnored private var listener: Task<Void, Never>?

    init() {
        // A parent's approval or a refund can arrive at any time.
        listener = Task { [weak self] in
            for await news in Transaction.updates { await self?.settle(news) }
        }
    }

    deinit { listener?.cancel() }

    var price: String {
        if case .forSale(let product) = offer { product.displayPrice } else { "" }
    }

    func load() async {
        await refresh()
        offer = .asking
        let found = try? await Product.products(for: [Self.olderDrives])
        offer = found?.first.map(Offer.forSale) ?? .unreachable
    }

    /// Asks the iPhone for the last receipt. It works without a signal.
    func refresh() async {
        if case .verified(let receipt)? = await Transaction.latest(for: Self.olderDrives) {
            isPaid = receipt.revocationDate == nil
        } else {
            isPaid = false
        }
    }

    func buy() async -> Ending {
        guard case .forSale(let product) = offer else { return .changedMind }
        guard let answer = try? await product.purchase() else {
            return .note("The purchase didn’t go through. Try again in a moment.")
        }
        if case .success(let receipt) = answer {
            await settle(receipt)
            return isPaid ? .opened : .note("Apple couldn’t confirm this purchase. Your older drives aren’t open yet. Try Restore in a minute.")
        }
        if case .pending = answer { return .note("This purchase is waiting for approval. Your older drives open as soon as it comes through.") }
        return .changedMind
    }

    /// For a new iPhone. Says whether a purchase was found.
    func restore() async -> Bool {
        try? await AppStore.sync()
        await refresh()
        return isPaid
    }

    private func settle(_ receipt: VerificationResult<Transaction>) async {
        if case .verified(let good) = receipt { await good.finish() }
        await refresh()
    }
}
