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
}
