import StoreKit
import StoreKitTest
import XCTest
@testable import Roadprint

@MainActor
final class PurchaseTests: XCTestCase {
    private func session() throws -> SKTestSession {
        let store = try SKTestSession(configurationFileNamed: "Roadprint")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
        return store
    }

    /// The test store takes a moment to pass changes on.
    private func waitUntilFree(_ shop: Purchases) async {
        for _ in 0..<40 {
            await shop.refresh()
            if !shop.isPaid { return }
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    func testThePriceLoads() async throws {
        _ = try session()
        let shop = Purchases()
        await shop.load()
        XCTAssertEqual(shop.shelf, .ready)
        XCTAssertEqual(shop.map?.price, Decimal(string: "34.99"))
        XCTAssertFalse(shop.isPaid)
    }

    func testPaidOnceIsForGoodUntilRefunded() async throws {
        let store = try session()
        let shop = Purchases()
        await shop.load()
        let result = await shop.buy(try XCTUnwrap(shop.map))
        XCTAssertEqual(result, .bought)
        XCTAssertTrue(shop.isPaid)
        let bought = try XCTUnwrap(store.allTransactions().first)
        try store.refundTransaction(identifier: bought.identifier)
        await waitUntilFree(shop)
        XCTAssertFalse(shop.isPaid)
    }
}
