import SwiftUI
@testable import Roadquilt // Delete this line when the file moves into the app.

extension PosterStyle {
    static let mileposts = PosterStyle(id: "mileposts", name: say("Mileposts")) { $0.mileposts() }
}

extension PosterPainter {
    func mileposts() {
        fill(shade(0xCFE3EE), 0, 0, width, height)
        fill(shade(0x8DB36B), 0, 118, width, height - 118)
        shape(shade(0x3B3F42), [(14, height), (84, 118), (100, 118), (170, height)])
        for index in 0..<9 {
            let from = 118 + 422 * pow(CGFloat(index) / 9, 1.6), to = 118 + 422 * pow((CGFloat(index) + 0.5) / 9, 1.6)
            let near = (from - 118) / 844 * 7 + 0.5, far = (to - 118) / 844 * 7 + 0.5
            shape(.white, [(92 - near, from), (92 + near, from), (92 + far, to), (92 - far, to)])
        }
        text(content.name, 24, 56, 40, .ink, within: 235)
        text(content.year, 336, 55, 22, .ink, .right, face: .bold)
        text(say("\(content.total), one after another"), 24, 84, 17, .ink, within: 312, face: .bold)
        // The longest drives get a sign each, with the distance of the whole month so far.
        let longest = Set(content.month.drives.sorted { $0.meters > $1.meters }.prefix(7).map(\.id))
        var sum = 0.0, signs: [(name: String, meters: Double)] = []
        for drive in content.month.drives {
            sum += drive.meters
            if longest.contains(drive.id) { signs.append((drive.name, sum)) }
        }
        for (index, sign) in signs.enumerated() {
            let y = height - 58 - CGFloat(index) * 330 / CGFloat(max(signs.count - 1, 3))
            fill(.signGray, 196, y + 30, 5, 18)
            fill(.signGray, 321, y + 30, 5, 18)
            fill(.signGreen, 180, y, 162, 36, radius: 7)
            frame(.white, 183, y + 3, 156, 30, radius: 5, line: 1.5)
            text(sign.name, 190, y + 23.5, 14, .white, within: 102, face: .bold)
            text(content.distance.number(sign.meters), 332, y + 24, 15, .white, .right)
        }
    }
}
