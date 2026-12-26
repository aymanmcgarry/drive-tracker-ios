import Foundation
import XCTest
@testable import DriveCore

final class PriceMomentTests: XCTestCase {
    private let end = Date(timeIntervalSince1970: 1_797_600_000)

    private func isNow(seen: Bool = false, plan: Bool = false, price: Bool = true, recording: Bool = false, after: TimeInterval = 600) -> Bool {
        PriceMoment.isNow(alreadySeen: seen, hasPlan: plan, hasPrice: price, isRecording: recording, driveEnded: end, now: end + after)
    }

    func testThePriceShowsByItselfOnlyAtACalmMomentAndOnlyOnce() {
        XCTAssertTrue(isNow())
        XCTAssertFalse(isNow(seen: true))
        XCTAssertFalse(isNow(plan: true))
        XCTAssertFalse(isNow(price: false), "no signal, so nothing to show")
        XCTAssertFalse(isNow(recording: true))
        XCTAssertFalse(isNow(after: 179), "the car may still be moving")
        XCTAssertTrue(isNow(after: 180))
    }
}
