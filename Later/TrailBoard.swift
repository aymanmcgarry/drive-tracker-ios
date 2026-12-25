import SwiftUI
@testable import Roadquilt // Delete this line when the file moves into the app.

extension PosterStyle {
    static let trailBoard = PosterStyle(id: "trailBoard", name: say("Trail board")) { $0.trailBoard() }
}

extension PosterPainter {
    func trailBoard() {
        let cream = shade(0xF6EBD6)
        fill(.signBrown, 0, 0, width, height)
        frame(cream, 12, 12, 336, 516, radius: 10, line: 3)
        text("\(content.name) \(content.year)", 180, 60, 32, cream, .middle, within: 300)
        let boards = content.roads.sorted { $0.drive.meters > $1.drive.meters }.prefix(12), count = boards.count
        let columns = count <= 1 ? 1 : count <= 4 ? 2 : 3, rows = max(1, (count + columns - 1) / columns), gap: CGFloat = 10
        let wide = (304 - gap * CGFloat(columns - 1)) / CGFloat(columns), tall = (376 - gap * CGFloat(rows - 1)) / CGFloat(rows)
        for (index, board) in boards.enumerated() {
            let row = index / columns, inRow = row == rows - 1 ? count - columns * (rows - 1) : columns
            let edge = (304 - CGFloat(inRow) * wide - CGFloat(inRow - 1) * gap) / 2
            let x = 28 + edge + CGFloat(index % columns) * (wide + gap), y = 80 + CGFloat(row) * (tall + gap)
            fill(cream, x, y, wide, tall, radius: 8)
            roads(.signBrown, 3, CGRect(x: x + 13, y: y + 12, width: wide - 26, height: tall - 44), only: [board.path])
            text(content.distance.number(board.drive.meters), x + wide / 2, y + tall - 9, 15, .signBrown, .middle, within: wide - 10)
        }
        text(say("\(content.total), \(content.count)"), 180, 500, 23, cream, .middle, within: 300)
    }
}
