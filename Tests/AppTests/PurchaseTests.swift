import StoreKit
import StoreKitTest
import XCTest
@testable import Roadquilt

/// Buys from Apple's pretend store.
@MainActor
final class PurchaseTests: XCTestCase {
    private var shelf: SKTestSession!
    private var till: Purchases!

    override func setUp() async throws {
        // On a simulator that has just started, the pretend store takes a while to open.
        let limit = Date.now + 40
        repeat {
            shelf = try SKTestSession(configurationFileNamed: "Roadquilt")
            shelf.resetToDefaultState()
            shelf.disableDialogs = true
            shelf.clearTransactions()
            till = Purchases()
            await till.load()
            if case .forSale = till.offer {
                // What the test before this one bought can take a moment to go away.
                try await wait { till.plan == .none }
                // Only start from a shelf that stays empty.
                try await Task.sleep(for: .seconds(1.5))
                await till.refresh()
                if till.plan == .none { return }
                continue
            }
            try await Task.sleep(for: .seconds(2))
        } while Date.now < limit
        // On iOS 27 Apple's pretend store doesn't open inside the app, only for the walkthroughs, where buying works.
        // So these run on iOS 26, and are listed as skipped on 27.
        if #available(iOS 27, *) { throw XCTSkip("Apple's pretend store didn't open on iOS 27") }
        throw StoreClosed()
    }

    private struct StoreClosed: Error {}

    /// The person cancels, and then the last paid day passes.
    private func letThePlanEnd() async throws {
        for sale in shelf.allTransactions() { try? shelf.disableAutoRenewForTransaction(identifier: sale.identifier) }
        try shelf.expireSubscription(productIdentifier: Purchases.monthly)
        try await wait { !till.isPaid }
        XCTAssertEqual(till.plan, .ended, "the pretend store says \(shelf.allTransactions().map { "\($0.purchaseDate) to \(String(describing: $0.expirationDate))" })")
    }

    func testOnePriceAMonthAndNothingBoughtYet() throws {
        guard case .forSale(let product) = till.offer else { return XCTFail("nothing for sale") }
        XCTAssertEqual(product.displayPrice, "$4.99")
        let plan = try XCTUnwrap(product.subscription, "a plan that renews")
        XCTAssertEqual(plan.subscriptionPeriod.unit, .month)
        XCTAssertEqual(plan.subscriptionPeriod.value, 1)
        XCTAssertNil(plan.introductoryOffer, "no trial")
        XCTAssertEqual(till.plan, .none)
        XCTAssertFalse(till.isPaid)
    }

    func testStartingOpensAndARefundCloses() async throws {
        let ending = await till.buy()
        XCTAssertEqual(ending, .opened)
        guard case .renews(let day) = till.plan else { return XCTFail("\(till.plan)") }
        XCTAssertEqual(day.timeIntervalSinceNow / 86_400, 30, accuracy: 2)
        XCTAssertFalse(till.group.isEmpty, "needed for Manage plan")

        let secondLaunch = Purchases()
        await secondLaunch.refresh()
        XCTAssertTrue(secondLaunch.isPaid)

        for sale in shelf.allTransactions() { try shelf.refundTransaction(identifier: sale.identifier) }
        let limit = Date.now + 10
        while till.isPaid, Date.now < limit {
            try await Task.sleep(for: .seconds(0.3))
            await till.refresh()
        }
        XCTAssertEqual(till.plan, .ended)
    }

    func testCancellingKeepsTheRestOfTheMonth() async throws {
        _ = await till.buy()
        let sale = try XCTUnwrap(shelf.allTransactions().first)
        try shelf.disableAutoRenewForTransaction(identifier: sale.identifier)
        try await wait { if case .open = till.plan { true } else { false } }
        guard case .open = till.plan else { return XCTFail("\(till.plan)") }
        XCTAssertTrue(till.isPaid)
    }

    func testWhenThePlanEndsItCanBeStartedAgain() async throws {
        _ = await till.buy()
        try await letThePlanEnd()
        let again = await till.buy()
        XCTAssertEqual(again, .opened)
    }

    /// A month that runs out by itself, thirty seconds long here. Then the plan is started again.
    func testStartingAgainAfterTheMonthRanOut() async throws {
        shelf.timeRate = .oneRenewalEveryThirtySeconds
        _ = await till.buy()
        XCTAssertTrue(till.isPaid)
        for sale in shelf.allTransactions() { try shelf.disableAutoRenewForTransaction(identifier: sale.identifier) }
        try await wait(90) { till.plan == .ended }
        XCTAssertEqual(till.plan, .ended)
        let again = await till.buy()
        XCTAssertEqual(again, .opened)
        XCTAssertTrue(till.isPaid)
    }

    /// The card is refused when the month is over, and there are no extra days.
    func testARefusedCardClosesThePlan() async throws {
        shelf.timeRate = .oneRenewalEveryThirtySeconds
        shelf.billingGracePeriodIsEnabled = false
        shelf.shouldEnterBillingRetryOnRenewal = true
        _ = await till.buy()
        XCTAssertTrue(till.isPaid)
        try await wait(90) { till.plan == .paymentFailed(stillOpen: false) }
        XCTAssertEqual(till.plan, .paymentFailed(stillOpen: false))
        XCTAssertFalse(till.isPaid)
    }

    func testARenewalKeepsEverythingOpen() async throws {
        _ = await till.buy()
        try shelf.forceRenewalOfSubscription(productIdentifier: Purchases.monthly)
        try await wait { shelf.allTransactions().count == 2 }
        await till.refresh()
        XCTAssertTrue(till.isPaid)
    }

    /// Every case Apple can report, without waiting a month for it.
    func testTheRuleBehindThePlan() {
        let now = Date.now, later = now + 86_400, earlier = now - 86_400
        func plan(_ paidUntil: Date, _ state: Product.SubscriptionInfo.RenewalState?, refunded: Bool = false, renews: Bool = true) -> Purchases.Plan {
            Purchases.plan(paidUntil: paidUntil, isRefunded: refunded, state: state, renews: renews, now: now)
        }
        XCTAssertEqual(plan(later, .subscribed), .renews(later))
        XCTAssertEqual(plan(later, .subscribed, renews: false), .open(until: later))
        XCTAssertEqual(plan(later, nil), .renews(later), "without a signal the receipt is enough")
        XCTAssertEqual(plan(earlier, .inGracePeriod), .paymentFailed(stillOpen: true))
        XCTAssertEqual(plan(earlier, .inBillingRetryPeriod), .paymentFailed(stillOpen: false))
        XCTAssertEqual(plan(later, .inBillingRetryPeriod), .paymentFailed(stillOpen: false), "iOS 27 can list the unpaid month")
        XCTAssertEqual(plan(later, .inGracePeriod), .paymentFailed(stillOpen: true))
        XCTAssertEqual(plan(earlier, .expired), .ended)
        XCTAssertEqual(plan(earlier, nil), .ended)
        XCTAssertEqual(plan(later, .revoked), .ended)
        XCTAssertEqual(plan(later, .subscribed, refunded: true), .ended)
        XCTAssertEqual(plan(later, .init(rawValue: 0)), .none, "a parent said no")
    }

    /// Nothing a person made may disappear with the plan.
    func testDrivesTurnGrayAgainButStayAndCanBeExported() async throws {
        let files = try DriveFiles(folder: URL.temporaryDirectory.appending(path: UUID().uuidString))
        for drive in Demo.drives(12) { try files.save(drive) }
        let box = UserDefaults(suiteName: "plan-test")!
        box.removePersistentDomain(forName: "plan-test")
        let model = Model(files: files, preferences: Preferences(box), purchases: till)
        XCTAssertEqual(model.list.gray.count, 2)
        _ = await till.buy()
        model.notePlan()
        XCTAssertTrue(model.list.gray.isEmpty)
        XCTAssertFalse(model.planJustEnded)
        try await letThePlanEnd()
        XCTAssertTrue(model.planJustEnded, "the person is told once")
        XCTAssertEqual(model.list.gray.count, 2)
        XCTAssertEqual(files.load().count, 12)
        XCTAssertEqual(GPX.file(model.list.drives).components(separatedBy: "<trk>").count - 1, 12)
    }

    /// Gray drives can be deleted without the plan, and tidying up doesn't bring the note about them back.
    func testTidyingUpGrayDrives() throws {
        let files = try DriveFiles(folder: URL.temporaryDirectory.appending(path: UUID().uuidString))
        for drive in Demo.drives(13) { try files.save(drive) }
        let box = UserDefaults(suiteName: "plan-test")!
        box.removePersistentDomain(forName: "plan-test")
        let model = Model(files: files, preferences: Preferences(box), purchases: till)
        XCTAssertEqual(model.list.gray.count, 3)
        model.delete(model.list.gray[1].id)
        XCTAssertEqual(model.preferences.knownGray, "", "not told yet, so the note still comes")
        model.preferences.knownGray = model.list.gray[0].id.uuidString
        model.delete(model.list.gray[0].id)
        XCTAssertEqual(model.list.gray.map(\.id.uuidString), [model.preferences.knownGray])
        model.delete(model.list.gray[0].id)
        XCTAssertTrue(model.list.gray.isEmpty)
        XCTAssertEqual(files.load().count, 10)
    }

    /// The pretend store passes news on a moment later.
    private func wait(_ seconds: TimeInterval = 10, until isDone: () -> Bool) async throws {
        let limit = Date.now + seconds
        while !isDone(), Date.now < limit {
            try await Task.sleep(for: .seconds(0.3))
            await till.refresh()
        }
    }

    func testAParentSaysYes() async throws {
        shelf.askToBuyEnabled = true
        guard case .note(let words) = await till.buy() else { return XCTFail("should be waiting") }
        XCTAssertTrue(words.contains("waiting for approval"))
        XCTAssertFalse(till.isPaid)
        let request = try XCTUnwrap(shelf.allTransactions().first { $0.pendingAskToBuyConfirmation })
        try shelf.approveAskToBuyTransaction(identifier: request.identifier)
        try await wait { till.isPaid }
        XCTAssertTrue(till.isPaid)
    }

    func testAParentSaysNo() async throws {
        shelf.askToBuyEnabled = true
        _ = await till.buy()
        XCTAssertEqual(till.plan, .none, "nothing is open while the parent decides")
        let request = try XCTUnwrap(shelf.allTransactions().first { $0.pendingAskToBuyConfirmation })
        try shelf.declineAskToBuyTransaction(identifier: request.identifier)
        // iOS 27 can hand out a receipt for it anyway, sometimes a little later.
        for _ in 1...6 {
            try await Task.sleep(for: .seconds(1))
            await till.refresh()
            XCTAssertEqual(till.plan, .none)
        }
    }

    /// Apple sometimes stops a purchase to ask for something first, like new terms.
    func testAnInterruptedPurchaseFinishesLaterAndOnlyOnce() async throws {
        shelf.interruptedPurchasesEnabled = true
        let ending = await till.buy()
        XCTAssertNotEqual(ending, .opened)
        XCTAssertFalse(till.isPaid)
        shelf.interruptedPurchasesEnabled = false
        let stuck = try XCTUnwrap(shelf.allTransactions().first { $0.hasPurchaseIssue })
        try shelf.resolveIssueForTransaction(identifier: stuck.identifier)
        try await wait { till.isPaid }
        // The iOS 27 pretend store can keep the news to itself. Coming back to the app looks again, as it does here.
        if !till.isPaid { await till.refresh() }
        XCTAssertTrue(till.isPaid)
        XCTAssertEqual(shelf.allTransactions().filter { $0.state == .purchased }.count, 1)
    }

    func testAFailedPaymentChangesNothing() async throws {
        try await shelf.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        guard case .note(let words) = await till.buy() else { return XCTFail("should say it didn’t work") }
        XCTAssertTrue(words.contains("Try again"))
        XCTAssertFalse(till.isPaid)
        // The pretend store keeps a note of the try. What counts is that nothing was bought.
        let tries = shelf.allTransactions()
        XCTAssertFalse(tries.contains { $0.state == .purchased || $0.state == .restored }, "\(tries.map { "\($0.state.rawValue) \($0.purchaseDate)" })")
    }

    func testWithoutAConnectionPaidStaysOpenAndOthersCanTryAgain() async throws {
        _ = await till.buy()
        try await shelf.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        let offline = Purchases()
        await offline.load()
        XCTAssertTrue(offline.isPaid)
        guard case .unreachable = offline.offer else { return XCTFail("no price can be shown") }
        try await shelf.setSimulatedError(nil, forAPI: .loadProducts)
        await offline.load()
        XCTAssertEqual(offline.price, "$4.99")
    }

    func testRestoringWithNothingBought() async {
        let found = await till.restore()
        XCTAssertFalse(found)
    }
}
