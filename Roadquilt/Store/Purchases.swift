import Observation
import StoreKit
import UIKit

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

    typealias Plan = PlanState

    /// How a tap on the buy button ended. A note is something to tell the person.
    enum Ending: Equatable {
        case opened
        case changedMind
        case note(String)
    }

    private(set) var offer = Offer.asking
    var log = ""
    func note(_ what: String) {
        let t = Date.now.formatted(.iso8601.time(includingFractionalSeconds: true))
        log += "\n\(t) \(what)"
    }
    func probe() async {
        for name in [UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification, UIApplication.willEnterForegroundNotification, UIApplication.didBecomeActiveNotification, UIScene.willDeactivateNotification, UIScene.didEnterBackgroundNotification, UIScene.didActivateNotification] {
            Task { [weak self] in for await _ in NotificationCenter.default.notifications(named: name).map({ _ in 0 }) { self?.note("** \(name.rawValue)") } }
        }
        while true {
            try? await Task.sleep(for: .seconds(4))
            var words = "PROBE app \(UIApplication.shared.applicationState.rawValue) scenes \(UIApplication.shared.connectedScenes.map { $0.activationState.rawValue })"
            if case .verified(let r)? = await Transaction.latest(for: Self.monthly) {
                let s = await r.subscriptionStatus
                words += " latest \(r.id) end \(r.expirationDate?.formatted(.iso8601) ?? "-") state \(s?.state.rawValue ?? -1)"
            } else { words += " no latest" }
            var n = 0
            for await _ in Transaction.currentEntitlements { n += 1 }
            words += " entitlements \(n)"
            let all = (try? await Product.SubscriptionInfo.status(for: group)) ?? []
            words += " group \(all.map { "\($0.state.rawValue)" })"
            note(words)
        }
    }
    private(set) var plan = Plan.none
    /// Apple's number for the plan, needed to open its "Manage" sheet.
    private(set) var group = ""
    /// False for the first moment after opening the app.
    private(set) var hasLooked = false
    @ObservationIgnored private var listeners: [Task<Void, Never>] = []
    @ObservationIgnored private var alarm: Task<Void, Never>?

    var isPaid: Bool { plan.isPaid }

    init() {
        // Renewals, a parent's approval, a refund or a failed payment can arrive at any time.
        listeners = [
            Task { [weak self] in
                for await news in Transaction.updates { self?.note("NEWS"); await self?.settle(news) }
            },
            Task { [weak self] in
                for await _ in Product.SubscriptionInfo.Status.updates { self?.note("STATUS"); await self?.refresh() }
            },
        ]
    }

    deinit {
        listeners.forEach { $0.cancel() }
        alarm?.cancel()
    }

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
        let hadPlan = plan.isRunning
        let latest = await Self.askTwiceMore(hadPlan) { await Transaction.latest(for: Self.monthly) } good: { answer in
            if case .verified(let receipt) = answer { receipt } else { nil }
        }
        guard let receipt = [new, latest].compactMap({ $0 }).max(by: { $0.purchaseDate < $1.purchaseDate }) else { return plan = .none }
        group = receipt.subscriptionGroupID ?? ""
        var status = await receipt.subscriptionStatus
        if case .verified(let about)? = status?.transaction, about.purchaseDate < receipt.purchaseDate { status = nil }
        var renewal: Product.SubscriptionInfo.RenewalInfo?
        if case .verified(let info)? = status?.renewalInfo { renewal = info }
        plan = Self.plan(paidUntil: receipt.expirationDate ?? .distantPast, isRefunded: receipt.revocationDate != nil,
                         state: status?.state, renews: renewal?.willAutoRenew ?? true, now: .now)
        note("refresh \(receipt.id) end \(receipt.expirationDate?.formatted(.iso8601) ?? "-") state \(status?.state.rawValue ?? -1) -> \(plan)")
        lookAgain(at: plan.nextLook(extraDaysEnd: renewal?.gracePeriodExpirationDate))
    }

    /// Apple sends no news at the moment a month runs out, and the app may stay open past it.
    private func lookAgain(at moment: Date?) {
        alarm?.cancel()
        guard let wait = moment?.timeIntervalSinceNow, wait > 0 else { return }
        alarm = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            if !Task.isCancelled { await self?.refresh() }
        }
    }

    /// The rule behind the plan, apart from the store so every case can be tested.
    nonisolated static func plan(paidUntil: Date, isRefunded: Bool, state: Product.SubscriptionInfo.RenewalState?, renews: Bool, now: Date) -> Plan {
        if isRefunded || state == .revoked { return .ended }
        // On iOS 27 a purchase that a parent refused still comes with a good receipt. Only its state, 0, says it never counted.
        if let state, ![.subscribed, .expired, .inBillingRetryPeriod, .inGracePeriod, .revoked].contains(state) { return .none }
        if state == .inGracePeriod { return .paymentFailed(stillOpen: true) }
        // On iOS 27 the receipt can already be for the month that wasn't paid, so this goes before its end date.
        if state == .inBillingRetryPeriod { return .paymentFailed(stillOpen: false) }
        if paidUntil > now, state != .expired { return renews ? .renews(paidUntil) : .open(until: paidUntil) }
        return .ended
    }

    func buy() async -> Ending {
        guard case .forSale(let product) = offer else { return .changedMind }
        let answer = await Self.askAnew { try? await product.purchase() } old: { answer in
            if case .success(.verified(let receipt))? = answer, Self.isOver(receipt.expirationDate, now: .now) { receipt } else { nil }
        } putAway: { await $0.finish() }
        guard let answer else {
            return .note(say("The purchase didn’t go through. Try again in a moment."))
        }
        if case .success(let receipt) = answer {
            await settle(receipt)
            return isPaid ? .opened : .note(say("Apple couldn’t confirm this purchase. Your plan hasn’t started yet. Try Restore in a minute."))
        }
        if case .pending = answer { return .note(say("This purchase is waiting for approval. Your plan starts as soon as it comes through.")) }
        return .changedMind
    }

    /// After a plan has ended, iOS 27 can answer with the old month instead of asking. Once that is put away, it asks.
    /// Apart from the store, because its pretend version does this only now and then.
    static func askAnew<Answer, Old>(_ ask: () async -> Answer, old: (Answer) -> Old?, putAway: (Old) async -> Void) async -> Answer {
        let answer = await ask()
        guard let month = old(answer) else { return answer }
        await putAway(month)
        return await ask()
    }

    /// For a moment Apple can say that there is no receipt, or that it isn't sure of it, although all is well.
    /// Nobody's older drives should turn gray over that, so it is asked again before it is believed.
    static func askTwiceMore<Answer, Good>(_ hadPlan: Bool, pause: Duration = .seconds(1), _ ask: () async -> Answer?, good: (Answer) -> Good?) async -> Good? {
        for attempt in 1...3 {
            let answer = await ask()
            if let found = answer.flatMap(good) { return found }
            if attempt == 3 || (answer == nil && !hadPlan) { break }
            try? await Task.sleep(for: pause)
        }
        return nil
    }

    nonisolated static func isOver(_ end: Date?, now: Date) -> Bool { end.map { $0 <= now } ?? false }

    /// For a new iPhone. Says how the plan stands afterwards.
    func restore() async -> Plan {
        try? await AppStore.sync()
        await refresh()
        return plan
    }

    private func settle(_ receipt: VerificationResult<Transaction>) async {
        guard case .verified(let good) = receipt else { return await refresh() }
        await good.finish()
        await refresh(new: good)
    }
}
