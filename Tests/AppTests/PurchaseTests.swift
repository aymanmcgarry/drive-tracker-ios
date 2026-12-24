import StoreKit
import StoreKitTest
import XCTest
@testable import Roadprint

/// Buys from Apple's pretend store.
@MainActor
final class PurchaseTests: XCTestCase {
    private var shelf: SKTestSession!
    private var till: Purchases!

    override func setUp() async throws {
        shelf = try SKTestSession(configurationFileNamed: "Roadprint")
        shelf.resetToDefaultState()
        shelf.disableDialogs = true
        shelf.clearTransactions()
        till = Purchases()
        await till.load()
    }

    func testOnePriceAndNothingBoughtYet() {
        guard case .forSale(let product) = till.offer else { return XCTFail("nothing for sale") }
        XCTAssertEqual(product.price, Decimal(string: "34.99"))
        XCTAssertEqual(product.type, .nonConsumable, "paid once, never a subscription")
        XCTAssertFalse(till.isPaid)
    }

    func testBuyingOpensAndARefundCloses() async throws {
        let ending = await till.buy()
        XCTAssertEqual(ending, .opened)

        let secondLaunch = Purchases()
        await secondLaunch.refresh()
        XCTAssertTrue(secondLaunch.isPaid)

        for sale in shelf.allTransactions() { try shelf.refundTransaction(identifier: sale.identifier) }
        let limit = Date.now + 10
        while till.isPaid, Date.now < limit {
            try await Task.sleep(for: .seconds(0.3))
            await till.refresh()
        }
        XCTAssertFalse(till.isPaid)
    }

    /// The pretend store passes news on a moment later.
    private func wait(until isDone: () -> Bool) async throws {
        let limit = Date.now + 10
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
        let request = try XCTUnwrap(shelf.allTransactions().first { $0.pendingAskToBuyConfirmation })
        try shelf.declineAskToBuyTransaction(identifier: request.identifier)
        try await Task.sleep(for: .seconds(1))
        await till.refresh()
        XCTAssertFalse(till.isPaid)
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
        XCTAssertTrue(till.isPaid)
        XCTAssertEqual(shelf.allTransactions().filter { $0.state == .purchased }.count, 1)
    }

    func testAFailedPaymentChangesNothing() async throws {
        try await shelf.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        guard case .note(let words) = await till.buy() else { return XCTFail("should say it didn’t work") }
        XCTAssertTrue(words.contains("Try again"))
        XCTAssertFalse(till.isPaid)
        XCTAssertTrue(shelf.allTransactions().isEmpty)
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
        XCTAssertEqual(offline.price, "$34.99")
    }

    func testRestoringWithNothingBought() async {
        let found = await till.restore()
        XCTAssertFalse(found)
    }
}
