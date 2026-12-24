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

    func testOneStyleIsAlwaysThereAndSixComeOneAMonth() {
        let december = Month(year: 2026, month: 12)
        XCTAssertEqual(PosterStyle.open(in: december), [.guideSign])
        XCTAssertNil(PosterStyle.new(in: december))
        XCTAssertEqual(PosterStyle.coming(after: december).count, 6)
        let months = PosterStyle.allCases.compactMap(\.opens)
        XCTAssertEqual(months.count, 6)
        for (one, next) in zip(months, months.dropFirst()) { XCTAssertEqual(next.id, one.id + 1, "no month is left out") }
        XCTAssertEqual(Set(PosterStyle.allCases.map(\.name)).count, PosterStyle.allCases.count)
    }

    func testANewStyleOpensInItsMonthAndStaysOpen() {
        let march = Month(year: 2027, month: 3)
        XCTAssertEqual(PosterStyle.open(in: march), [.calendar, .trailBoard, .nightDrive, .guideSign])
        XCTAssertEqual(PosterStyle.new(in: march), .calendar)
        XCTAssertEqual(PosterStyle.coming(after: march), [.roadWork, .sunset, .mileposts])
        let later = Month(year: 2028, month: 1)
        XCTAssertEqual(PosterStyle.open(in: later).count, 7)
        XCTAssertNil(PosterStyle.new(in: later), "so the app can stop promising")
    }

    func testMonthsAreTheSameInEveryCalendarAndZone() {
        let edge = ISO8601DateFormatter().date(from: "2027-02-01T03:00:00Z")!
        XCTAssertEqual(Month(edge, zone: utc), Month(year: 2027, month: 2))
        XCTAssertEqual(Month(edge, zone: TimeZone(identifier: "America/Chicago")!), Month(year: 2027, month: 1))
        XCTAssertEqual(Month(year: 2028, month: 2).days, 29)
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
