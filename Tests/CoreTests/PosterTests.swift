import Foundation
import XCTest
@testable import DriveCore

final class PosterTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!

    private func drive(_ day: String, from latitude: Double = 37.8, _ longitude: Double = -122.4, meters: Double = 5000) -> Drive {
        let start = ISO8601DateFormatter().date(from: "\(day)T12:00:00Z")!
        let path = [Spot(latitude: latitude, longitude: longitude), Spot(latitude: latitude + 0.03, longitude: longitude + 0.05)]
        return Drive(name: day, start: start, end: start + 600, meters: meters, path: path, color: 0)
    }

    func testMonthsAreTheSameInEveryCalendarAndZone() {
        let edge = ISO8601DateFormatter().date(from: "2027-02-01T03:00:00Z")!
        XCTAssertEqual(Month(edge, zone: utc), Month(year: 2027, month: 2))
        XCTAssertEqual(Month(edge, zone: TimeZone(identifier: "America/Chicago")!), Month(year: 2027, month: 1))
        XCTAssertEqual(Month(year: 2028, month: 2).days, 29)
        // An iPhone set to another calendar still gets the month that is drawn.
        XCTAssertEqual(Month(year: 2026, month: 12).name(in: Locale(identifier: "en_US@calendar=islamic-umalqura")), "December")
        XCTAssertEqual(Month(year: 2026, month: 12).name(in: Locale(identifier: "ar_SA@calendar=islamic-umalqura")), "ديسمبر")
        XCTAssertEqual(Month(year: 2026, month: 12).lead(firstWeekday: 1), 2)
        XCTAssertEqual(Month(year: 2026, month: 12).lead(firstWeekday: 2), 1)
        XCTAssertLessThan(Month(year: 2026, month: 12), Month(year: 2027, month: 1))
    }

    func testDrivesAreSortedIntoMonths() {
        let months = RoadMonth.all([drive("2026-12-02"), drive("2026-10-30"), drive("2026-12-01", meters: 7000)], zone: utc)
        XCTAssertEqual(months.map(\.month), [Month(year: 2026, month: 12), Month(year: 2026, month: 10)])
        XCTAssertEqual(months[0].drives.map(\.name), ["2026-12-01", "2026-12-02"])
        XCTAssertEqual(months[0].meters, 12_000)
        XCTAssertEqual(months[0].seconds, 1200)
        XCTAssertTrue(RoadMonth.all([]).isEmpty)
    }

    private func bounds(_ lines: [[RoadDrawing.Point]]) -> (x: ClosedRange<Double>, y: ClosedRange<Double>) {
        let all = lines.flatMap { $0 }
        return (all.map(\.x).min()!...all.map(\.x).max()!, all.map(\.y).min()!...all.map(\.y).max()!)
    }

    func testRoadsFillTheSpaceWithNorthUp() {
        let lines = RoadDrawing.fit([drive("2026-12-02").path], width: 300, height: 240)
        let edge = bounds(lines)
        XCTAssertEqual(edge.x.lowerBound, 0, accuracy: 0.5)
        XCTAssertEqual(edge.x.upperBound, 300, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(edge.y.lowerBound, 0)
        XCTAssertLessThanOrEqual(edge.y.upperBound, 240)
        XCTAssertGreaterThan(lines[0].first!.y, lines[0].last!.y, "driving north goes up")
        XCTAssertLessThan(lines[0].first!.x, lines[0].last!.x, "driving east goes right")
    }

    func testATripFarAwayDoesNotShrinkTheRest() {
        let near = [drive("2026-12-02"), drive("2026-12-03", from: 37.9, -122.5)].map(\.path), far = drive("2026-12-20", from: 47.6, -122.3).path
        let lines = RoadDrawing.fit(near + [far], width: 300, height: 300)
        XCTAssertEqual(lines.count, 3)
        let home = bounds(Array(lines[0...1])), trip = bounds([lines[2]])
        XCTAssertGreaterThan(home.x.upperBound - home.x.lowerBound, 150)
        XCTAssertGreaterThan(trip.x.upperBound - trip.x.lowerBound, 80)
        XCTAssertGreaterThan(trip.y.lowerBound, home.y.upperBound, "in its own corner")
        let all = bounds(lines)
        XCTAssertTrue(all.x.lowerBound >= -0.01 && all.x.upperBound <= 300.01 && all.y.lowerBound >= -0.01 && all.y.upperBound <= 300.01)
    }

    /// A straight road to the east that begins at a longitude and is some degrees long, near the equator, where a degree is as long as everywhere.
    private func road(_ longitude: Double, long: Double = 1, latitude: Double = 0) -> [Spot] {
        [Spot(latitude: latitude, longitude: longitude), Spot(latitude: latitude, longitude: longitude + long)]
    }

    /// The longest group gets the big place on top. The others share a row under it, side by side.
    func testWhereEveryGroupGoes() {
        let lines = RoadDrawing.fit([road(60), road(0, long: 1.4), road(30, long: 2), road(1.5, long: 1.6)], width: 300, height: 200)
        XCTAssertEqual(lines.count, 4)
        let home = bounds(Array(lines[0...1])), second = bounds([lines[2]]), third = bounds([lines[3]])
        for (found, right) in [(home.x, 0.0...300), (home.y, 64...64), (second.x, 0...144), (second.y, 170...170), (third.x, 156...300), (third.y, 170...170)] {
            XCTAssertEqual(found.lowerBound, right.lowerBound, accuracy: 0.2)
            XCTAssertEqual(found.upperBound, right.upperBound, accuracy: 0.2)
        }
        XCTAssertEqual(RoadDrawing.fit((0..<7).map { road(Double($0) * 20) }, width: 300, height: 200).count, 5, "one big and four small")
        let alone = bounds(RoadDrawing.fit([road(-100)], width: 300, height: 200))
        XCTAssertEqual(alone.y.lowerBound, 100, accuracy: 0.2)
        XCTAssertEqual(alone.x.upperBound, 300, accuracy: 0.2)
    }

    /// 250 kilometers between two roads is far away, in every direction. Roads in between hold a group together.
    func testWhatBelongsTogether() {
        // Whatever is apart gets a place in the lower row, with its middle at 170.
        func isOneGroup(_ paths: [[Spot]]) -> Bool { !RoadDrawing.fit(paths, width: 300, height: 200).contains { abs(bounds([$0]).y.lowerBound - 170) < 0.2 } }
        for start in [-100.0, 20] {
            XCTAssertTrue(isOneGroup([road(start), road(start + 3.1)]), "233 km to the east")
            XCTAssertFalse(isOneGroup([road(start), road(start + 3.4)]), "267 km to the east")
        }
        XCTAssertFalse(isOneGroup([road(20, latitude: 2.4), road(20)]), "267 km to the south")
        XCTAssertFalse(isOneGroup([road(20, latitude: 2.4), road(20, latitude: 4.8)]), "267 km to the north")
        XCTAssertFalse(isOneGroup([road(20, latitude: -2.4), road(20, latitude: -4.8)]))
        XCTAssertFalse(isOneGroup([road(20), road(23, latitude: 2)]), "223 km to the east and 223 to the north")
        XCTAssertTrue(isOneGroup([road(20), road(22.5), road(17.5)]), "one on each side")
        XCTAssertTrue(isOneGroup([road(20), road(25), road(22.5)]), "the last one joins the two")
    }

    /// Bends smaller than a hair are left out, and only those. The end is always there.
    func testFineBendsAreLeftOut() {
        func circle(_ count: Int) -> [RoadDrawing.Point] {
            RoadDrawing.fit([(0...count).map { step in Spot(latitude: 0.1 * sin(Double(step) / Double(count) * 2 * .pi), longitude: 0.1 * cos(Double(step) / Double(count) * 2 * .pi)) }], width: 300, height: 300)[0]
        }
        func steps(_ line: [RoadDrawing.Point]) -> [Double] { zip(line, line.dropFirst()).map { hypot($0.x - $1.x, $0.y - $1.y) } }
        XCTAssertEqual(circle(1472).count, 1473, "0.64 apart")
        let fine = circle(1999), apart = steps(fine)
        XCTAssertTrue(apart.dropLast().allSatisfy { $0 >= 0.6 && $0 < 1 }, "0.47 apart, so every second one goes")
        XCTAssertLessThan(apart.last!, 0.6)
        XCTAssertTrue(steps(circle(2000)).allSatisfy { $0 >= 0.6 }, "nothing extra just before the end")
        XCTAssertEqual(fine.last!.x, 300, accuracy: 0.01)
        XCTAssertEqual(fine.last!.y, 150, accuracy: 0.01)
    }

    func testOddRoadsDontBreakTheDrawing() {
        let spot = Spot(latitude: 37.8, longitude: -122.4)
        XCTAssertTrue(RoadDrawing.fit([], width: 100, height: 100).isEmpty)
        XCTAssertTrue(RoadDrawing.fit([[spot]], width: 100, height: 100).isEmpty)
        for point in RoadDrawing.fit([[spot, spot]], width: 100, height: 100).flatMap({ $0 }) {
            XCTAssertTrue(point.x.isFinite && point.y.isFinite)
        }
        let pole = RoadDrawing.fit([[Spot(latitude: 89.9, longitude: 0), Spot(latitude: 89.8, longitude: 90)]], width: 100, height: 100)
        XCTAssertTrue(pole.flatMap { $0 }.allSatisfy { $0.x.isFinite && $0.y.isFinite })
    }
}
