import SwiftUI
import XCTest
@testable import Roadquilt

/// Draws every poster for real and keeps the pictures to look at, also the ones that wait in `Later/`.
@MainActor
final class PosterTests: XCTestCase {
    private let styles = PosterStyle.all + [.trailBoard, .calendar, .roadWork, .sunset, .mileposts]

    func testEveryStyleHasItsOwnName() {
        XCTAssertGreaterThan(PosterStyle.all.count, 1)
        XCTAssertEqual(Set(styles.map(\.id)).count, styles.count)
        XCTAssertEqual(Set(styles.map(\.name)).count, styles.count)
    }

    private func content(_ drives: [Drive], hidesEnds: Bool = true, distance: Distance = .miles) throws -> PosterContent {
        PosterContent(try XCTUnwrap(RoadMonth.all(drives).first), distance: distance, hidesEnds: hidesEnds)
    }

    func testEveryStyleDrawsTheMonth() throws {
        let month = try content(Demo.drives(21))
        XCTAssertEqual(month.month.drives.count, 10)
        var seen = Set<Data>()
        for style in styles {
            let picture = PosterPainter.image(style, month)
            XCTAssertEqual(picture.cgImage?.width, 1080)
            XCTAssertEqual(picture.cgImage?.height, 1620)
            seen.insert(try XCTUnwrap(picture.pngData()))
            let kept = XCTAttachment(image: picture)
            kept.name = "poster-\(style.id)"
            kept.lifetime = .keepAlways
            add(kept)
        }
        XCTAssertEqual(seen.count, styles.count, "every style looks different")
    }

    /// The price page shows a poster as small as a stamp, and a person has to see what they would pay for.
    func testThePosterOnThePricePageCanBeMadeOut() throws {
        let month = try content(Demo.drives(21))
        func brightness(_ style: PosterStyle) throws -> Double {
            let picture = try XCTUnwrap(PosterPainter.image(style, month, scale: 1).cgImage)
            var gray = [UInt8](repeating: 0, count: 74 * 111)
            let small = try XCTUnwrap(CGContext(data: &gray, width: 74, height: 111, bitsPerComponent: 8, bytesPerRow: 74, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
            small.draw(picture, in: CGRect(x: 0, y: 0, width: 74, height: 111))
            return gray.reduce(0) { $0 + Double($1) } / Double(gray.count) / 255
        }
        XCTAssertGreaterThan(try brightness(PayScreen.posterStyle), 0.25)
        XCTAssertLessThan(try brightness(.nightDrive), 0.25, "the dark one would fail")
    }

    func testOddMonthsStillDraw() throws {
        let day = Month(year: 2027, month: 5).first, spot = Spot(latitude: 41.88, longitude: -87.63)
        func drive(_ name: String, _ north: Double, meters: Double) -> Drive {
            Drive(name: name, start: day, end: day + 60, meters: meters, path: [spot, Spot(latitude: spot.latitude + north, longitude: spot.longitude)], color: 0)
        }
        let long = String(repeating: "Llanfairpwllgwyngyll ", count: 3)
        let months: [(String, [Drive], Bool)] = [
            ("too-short", [drive("Shop", 0.004, meters: 445)], true),
            ("one", [drive("Shop", 0.004, meters: 445)], false),
            ("long-name", [drive(long, 1, meters: 1_600_000_000)], true),
            ("many", (0..<90).map { drive("Drive \($0)", 0.02 + Double($0) / 500, meters: 9000) }, true),
        ]
        for (name, drives, hides) in months {
            let month = try content(drives, hidesEnds: hides, distance: .kilometers)
            if name == "too-short" { XCTAssertTrue(month.roads.isEmpty, "never draws the way home") }
            // The Arabic round draws these too, and there the words are others.
            if Bundle.main.preferredLocalizations.first == "en" {
                XCTAssertEqual(month.count, drives.count == 1 ? "1 drive" : "90 drives", "also what is too short to draw")
                XCTAssertEqual([month.name, month.year], ["May", "2027"])
                if name == "too-short" { XCTAssertEqual(month.total, "0.4 km") }
            }
            for style in styles {
                let kept = XCTAttachment(image: PosterPainter.image(style, month, scale: 1))
                kept.name = "poster-\(name)-\(style.id)"
                kept.lifetime = .keepAlways
                add(kept)
            }
        }
    }

    func testAPosterIsQuick() throws {
        let month = try content(Demo.drives(21)), start = Date.now
        for style in styles { _ = PosterPainter.image(style, month) }
        XCTAssertLessThan(Date.now.timeIntervalSince(start), 4)
    }

    /// The two pictures people send have words that no walk can read, so here each thing on them has to change the picture.
    func testEverythingOnTheSentPicturesIsReal() throws {
        func draw(_ view: some View) throws -> Data { try XCTUnwrap(ImageRenderer(content: view).uiImage?.pngData()) }
        let day = Date(timeIntervalSince1970: 1_797_500_000), spot = Spot(latitude: 37.8, longitude: -122.45)
        func drive(_ name: String = "Bay Bridge", meters: Double = 14_000, seconds: Double = 960) -> Drive {
            Drive(name: name, start: day, end: day + seconds, meters: meters, path: [spot], color: 0)
        }
        func card(_ drive: Drive, _ distance: Distance = .miles, _ color: Color = .signGreen, map: UIImage = UIImage()) throws -> Data {
            try draw(SharePicture(map: map, drive: drive, distance: distance, color: color))
        }
        let map = UIGraphicsImageRenderer(size: SharePicture.map).image { $0.fill(CGRect(origin: .zero, size: SharePicture.map)) }
        XCTAssertEqual(try card(drive()), try card(drive()), "the same twice")
        let cards = try [card(drive()), card(drive("Twin Peaks")), card(drive(meters: 15_000)), card(drive(seconds: 1960)), card(drive(), .kilometers), card(drive(), .miles, .signRed), card(drive(), map: map)]
        XCTAssertEqual(Set(cards).count, cards.count)

        func sign(_ names: [String], meters: Double = 30_000, _ distance: Distance = .miles) throws -> Data {
            try draw(SignPicture(rows: names.map { .init(id: UUID(), name: $0, meters: meters) }, distance: distance))
        }
        XCTAssertEqual(try sign(["Bolinas"]), try sign(["Bolinas"]))
        let signs = try [sign([]), sign([], .kilometers), sign(["Bolinas"]), sign(["Inverness"]), sign(["Bolinas", "Inverness"]), sign(["Bolinas"], meters: 50_000), sign(["Bolinas"], .kilometers)]
        XCTAssertEqual(Set(signs).count, signs.count)
    }
}
