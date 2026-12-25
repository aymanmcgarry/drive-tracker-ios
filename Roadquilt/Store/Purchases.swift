import Observation
import StoreKit

/// Sells one thing: All Roads, a monthly plan with every older drive and the road posters.
@MainActor
@Observable
final class Purchases {
    nonisolated static let monthly = "roadquilt.allroads.month"

    /// What the sales screen can offer right now.
    enum Offer {
        case asking
        case unreachable
        case forSale(Product)
    }

    /// Where the person stands with the plan.
    enum Plan: Equatable {
        case none
        case renews(Date)
        /// Cancelled, but paid until this day.
        case open(until: Date)
        /// Apple couldn't take the payment. During Apple's extra days everything stays open.
        case paymentFailed(stillOpen: Bool)
        case ended
    }

    /// How a tap on the buy button ended. A note is something to tell the person.
    enum Ending: Equatable {
        case opened
        case changedMind
        case note(String)
    }

    private(set) var offer = Offer.asking
    private(set) var plan = Plan.none
    /// Apple's number for the plan, needed to open its "Manage" sheet.
    private(set) var group = ""
    /// False for the first moment after opening the app.
    private(set) var hasLooked = false
    @ObservationIgnored private var listeners: [Task<Void, Never>] = []

    var isPaid: Bool {
        switch plan {
        case .renews, .open, .paymentFailed(stillOpen: true): true
        case .none, .paymentFailed(stillOpen: false), .ended: false
        }
    }

    init() {
        // Renewals, a parent's approval, a refund or a failed payment can arrive at any time.
        listeners = [
            Task { [weak self] in
                for await news in Transaction.updates { await self?.settle(news) }
            },
            Task { [weak self] in
                for await _ in Product.SubscriptionInfo.Status.updates { await self?.refresh() }
            },
        ]
    }

    deinit { listeners.forEach { $0.cancel() } }

    var price: String {
        if case .forSale(let product) = offer { product.displayPrice } else { "" }
    }

    func load() async {
        await refresh()
        offer = .asking
        let found = try? await Product.products(for: [Self.monthly])
        offer = found?.first.map(Offer.forSale) ?? .unreachable
    }

    /// Asks the iPhone for the last receipt and how it stands with Apple. The receipt also works without a signal.
    /// Right after a purchase the iPhone can still hand out the receipt or the standing of an earlier month, so the new receipt goes first.
    func refresh(new: Transaction? = nil) async {
        defer { hasLooked = true }
        var latest: Transaction?
        if case .verified(let receipt)? = await Transaction.latest(for: Self.monthly) { latest = receipt }
        guard let receipt = [new, latest].compactMap({ $0 }).max(by: { $0.purchaseDate < $1.purchaseDate }) else { return plan = .none }
        group = receipt.subscriptionGroupID ?? ""
        var status = await receipt.subscriptionStatus
        if case .verified(let about)? = status?.transaction, about.purchaseDate < receipt.purchaseDate { status = nil }
        var renewal: Product.SubscriptionInfo.RenewalInfo?
        if case .verified(let info)? = status?.renewalInfo { renewal = info }
        plan = Self.plan(paidUntil: receipt.expirationDate ?? .distantPast, isRefunded: receipt.revocationDate != nil,
                         state: status?.state, renews: renewal?.willAutoRenew ?? true, now: .now)
    }

    /// The rule behind the plan, apart from the store so every case can be tested.
    nonisolated static func plan(paidUntil: Date, isRefunded: Bool, state: Product.SubscriptionInfo.RenewalState?, renews: Bool, now: Date) -> Plan {
        if isRefunded || state == .revoked { return .ended }
        // On iOS 27 a purchase that a parent refused still comes with a good receipt. Only its state, 0, says it never counted.
        if let state, ![.subscribed, .expired, .inBillingRetryPeriod, .inGracePeriod, .revoked].contains(state) { return .none }
        if state == .inGracePeriod { return .paymentFailed(stillOpen: true) }
        if paidUntil > now, state != .expired { return renews ? .renews(paidUntil) : .open(until: paidUntil) }
        return state == .inBillingRetryPeriod ? .paymentFailed(stillOpen: false) : .ended
    }

    func buy() async -> Ending {
        guard case .forSale(let product) = offer else { return .changedMind }
        guard let answer = try? await product.purchase() else {
            return .note(say("The purchase didn’t go through. Try again in a moment."))
        }
        if case .success(let receipt) = answer {
            await settle(receipt)
            return isPaid ? .opened : .note(say("Apple couldn’t confirm this purchase. Your plan hasn’t started yet. Try Restore in a minute."))
        }
        if case .pending = answer { return .note(say("This purchase is waiting for approval. Your plan starts as soon as it comes through.")) }
        return .changedMind
    }

    /// For a new iPhone. Says whether a running plan was found.
    func restore() async -> Bool {
        try? await AppStore.sync()
        await refresh()
        return isPaid
    }

    private func settle(_ receipt: VerificationResult<Transaction>) async {
        guard case .verified(let good) = receipt else { return await refresh() }
        await good.finish()
        await refresh(new: good)
    }
}
