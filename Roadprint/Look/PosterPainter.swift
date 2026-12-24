import SwiftUI
import UIKit

/// What a poster shows: one month, with the roads already cut near home when the person wants that.
struct PosterContent {
    var month: RoadMonth
    var distance: Distance
    /// Drives that can be drawn. A short one is left out when its ends are hidden, but it still counts.
    var roads: [(drive: Drive, path: [Spot])]

    init(_ month: RoadMonth, distance: Distance, hidesEnds: Bool) {
        self.month = month
        self.distance = distance
        roads = month.drives.compactMap { drive in
            let path = hidesEnds ? Path.hidingEnds(drive.path, by: Path.nearHome) : drive.path
            return path.map { (drive, $0) }
        }
    }

    var total: String { "\(distance.number(month.meters)) \(distance.word)" }
    var count: String { month.drives.count == 1 ? say("1 drive") : say("\(month.drives.count) drives") }
    var name: String { month.month.name }
    var year: String { String(month.month.year) }
}

/// Draws the road posters on a sheet of 360 by 540, by hand and without a map.
struct PosterPainter {
    static let size = CGSize(width: 360, height: 540)

    private enum Face: String {
        case heavy = "Overpass-ExtraBold", bold = "Overpass-Bold"
    }

    private enum Side {
        case left, middle, right
    }

    private let context: CGContext
    private let content: PosterContent
    private var width: CGFloat { Self.size.width }
    private var height: CGFloat { Self.size.height }

    /// Three times the sheet is 1080 by 1620, sharp enough to send or print small.
    static func image(_ style: PosterStyle, _ content: PosterContent, scale: CGFloat = 3) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let painter = PosterPainter(context: renderer.cgContext, content: content)
            switch style {
            case .guideSign: painter.guideSign()
            case .nightDrive: painter.nightDrive()
            case .trailBoard: painter.trailBoard()
            case .calendar: painter.calendar()
            case .roadWork: painter.roadWork()
            case .sunset: painter.sunset()
            case .mileposts: painter.mileposts()
            }
        }
    }

    // MARK: The styles

    private func guideSign() {
        fill(.signGreen, 0, 0, width, height)
        frame(.white, 12, 12, 336, 516, radius: 22, line: 4)
        text(content.name, 32, 72, 46, .white, within: 215)
        text(content.year, 328, 71, 24, .white, .right, face: .bold)
        roads(.white, 4, CGRect(x: 42, y: 100, width: 276, height: 262))
        fill(.white, 32, 392, 296, 3)
        let rows = [(content.distance == .miles ? say("Miles") : say("Kilometers"), content.distance.number(content.month.meters)),
                    (say("Drives"), String(content.month.drives.count)), (say("Hours"), Clock.hours(content.month.seconds))]
        for (index, row) in rows.enumerated() {
            let y = 434 + CGFloat(index) * 34
            text(row.0, 32, y, 30, .white, face: .bold)
            text(row.1, 328, y, 30, .white, .right, within: 130, face: .bold)
        }
    }

    private func nightDrive() {
        fill(shade(0x0B0D12), 0, 0, width, height)
        let place = CGRect(x: 46, y: 112, width: 268, height: 300)
        roads(shade(0x3A3F49), 13, place)
        roads(shade(0x23262E), 10, place)
        roads(.signYellow, 1.8, place, dash: [7, 6])
        text(content.total, 24, 62, 42, .signYellow, within: 312)
        text(say("after \(content.count)"), 24, 88, 19, .white, face: .bold)
        text(content.name, 24, 496, 34, .white, within: 250)
        text(content.year, 24, 518, 16, shade(0xB9BDC6), face: .bold)
        logo(296, 478, 40)
    }

    private func trailBoard() {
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
        text("\(content.total), \(content.count)", 180, 500, 23, cream, .middle, within: 300)
    }

    private func calendar() {
        let month = content.month.month, faint = shade(0x77746A)
        fill(.white, 0, 0, width, height)
        fill(.signRed, 0, 0, width, 96)
        text(content.name, 24, 66, 46, .white, within: 235)
        text(content.year, 336, 65, 24, .white, .right, face: .bold)
        let lead = month.lead(), wide: CGFloat = 312 / 7, weeks = (lead + month.days + 6) / 7, tall = min(58, 318 / CGFloat(weeks))
        let names = Calendar.current.veryShortStandaloneWeekdaySymbols, first = Calendar.current.firstWeekday - 1
        for day in 0..<7 { text(names[(first + day) % 7], 24 + wide * (CGFloat(day) + 0.5), 122, 14, .quiet, .middle, face: .bold) }
        let onDay = Dictionary(grouping: content.month.drives) { Month.calendar().component(.day, from: $0.start) }
        for day in 1...month.days {
            let place = lead + day - 1, x = 24 + CGFloat(place % 7) * wide, y = 132 + CGFloat(place / 7) * tall
            let paths = content.roads.filter { road in onDay[day]?.contains { $0.id == road.drive.id } ?? false }.map(\.path)
            if onDay[day] != nil { fill(.signRed, x + 2, y + 2, wide - 4, tall - 4, radius: 7) }
            if paths.isEmpty {
                text(String(day), x + wide / 2, y + tall / 2 + 5, 14, onDay[day] == nil ? faint : .white, .middle, face: .bold)
            } else {
                roads(.white, 2.2, CGRect(x: x + 9, y: y + 9, width: wide - 18, height: tall - 18), only: paths)
            }
        }
        fill(.ink, 24, 464, 312, 3)
        text(content.total, 24, 502, 30, .ink, within: 260)
        text(content.count, 24, 522, 15, .quiet, face: .bold)
        logo(296, 480, 40)
    }

    private func roadWork() {
        let orange = shade(0xF07C00)
        fill(orange, 0, 0, width, height)
        for top in [0, height - 34] {
            context.saveGState()
            context.clip(to: CGRect(x: 0, y: top, width: width, height: 34))
            for x in stride(from: CGFloat(-60), to: width, by: 44) {
                shape(.ink, [(x, top + 34), (x + 34, top), (x + 56, top), (x + 22, top + 34)])
            }
            context.restoreGState()
        }
        context.saveGState()
        context.translateBy(x: 180, y: 236)
        context.rotate(by: .pi / 4)
        fill(.ink, -122, -122, 244, 244, radius: 22)
        fill(orange, -116, -116, 232, 232, radius: 17)
        frame(.ink, -107, -107, 214, 214, radius: 11, line: 4)
        context.restoreGState()
        roads(.ink, 4, CGRect(x: 101, y: 157, width: 158, height: 158))
        text(content.name.uppercased(), 24, 456, 40, .ink, within: 240)
        text(content.year, 336, 455, 24, .ink, .right, face: .bold)
        text(say("Road work done: \(content.total)"), 24, 484, 19, .ink, within: 312, face: .bold)
    }

    private func sunset() {
        let night = shade(0x3B1D3F), sun = shade(0xFFF3D6), dusk = shade(0x8C2A54)
        for (index, color) in [0xFFD166, 0xFFB347, 0xFB8B3C, 0xEF5D3C, 0xC93A4B].enumerated() { fill(shade(color), 0, CGFloat(index) * 62, width, 63) }
        fill(dusk, 0, 310, width, 63)
        fill(night, 0, 372, width, 168)
        context.setFillColor(UIColor(sun).cgColor)
        context.addArc(center: CGPoint(x: 180, y: 262), radius: 110, startAngle: .pi, endAngle: 0, clockwise: false)
        context.addLine(to: CGPoint(x: 290, y: 372))
        context.addLine(to: CGPoint(x: 70, y: 372))
        context.fillPath()
        for (index, y) in [CGFloat(300), 322, 342, 359].enumerated() { fill(index == 0 ? shade(0xC93A4B) : dusk, 60, y, 240, 5 + CGFloat(index) * 1.5) }
        roads(night, 5, CGRect(x: 55, y: 72, width: 250, height: 250))
        text(content.name, 24, 436, 48, shade(0xFFD166), within: 312)
        text(say("\(content.total) on the road"), 24, 466, 20, sun, within: 312, face: .bold)
        text(content.year, 24, 510, 18, shade(0xFFB347), face: .bold)
        logo(296, 480, 40)
    }

    private func mileposts() {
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

    // MARK: Paint

    private func shade(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    private func fill(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, radius: CGFloat = 0) {
        UIColor(color).setFill()
        UIBezierPath(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius).fill()
    }

    private func frame(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, radius: CGFloat, line: CGFloat) {
        UIColor(color).setStroke()
        let edge = UIBezierPath(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius)
        edge.lineWidth = line
        edge.stroke()
    }

    private func shape(_ color: Color, _ corners: [(CGFloat, CGFloat)]) {
        context.setFillColor(UIColor(color).cgColor)
        context.addLines(between: corners.map { CGPoint(x: $0.0, y: $0.1) })
        context.fillPath()
    }

    private func roads(_ color: Color, _ line: CGFloat, _ place: CGRect, dash: [CGFloat] = [], only: [[Spot]]? = nil) {
        context.saveGState()
        context.setStrokeColor(UIColor(color).cgColor)
        context.setLineWidth(line)
        context.setLineJoin(.round)
        context.setLineCap(dash.isEmpty ? .round : .butt)
        if !dash.isEmpty { context.setLineDash(phase: 0, lengths: dash) }
        for road in RoadDrawing.fit(only ?? content.roads.map(\.path), width: place.width, height: place.height) {
            context.addLines(between: road.map { CGPoint(x: place.minX + $0.x, y: place.minY + $0.y) })
        }
        context.strokePath()
        context.restoreGState()
    }

    /// Writes with the letters standing on y. Long words get smaller until they fit.
    private func text(_ words: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: Color, _ side: Side = .left, within limit: CGFloat = .infinity, face: Face = .heavy) {
        func written(_ size: CGFloat) -> NSAttributedString {
            let font = UIFont(name: face.rawValue, size: size) ?? .systemFont(ofSize: size, weight: .bold)
            return NSAttributedString(string: words, attributes: [.font: font, .foregroundColor: UIColor(color)])
        }
        var size = size, line = written(size)
        while line.size().width > limit, size > 9 {
            size -= 0.5
            line = written(size)
        }
        let long = line.size().width > limit, wide = min(line.size().width, limit)
        let left = switch side {
        case .left: x
        case .middle: x - wide / 2
        case .right: x - wide
        }
        let font = line.attribute(.font, at: 0, effectiveRange: nil) as! UIFont
        let place = CGRect(x: left, y: y - font.ascender, width: wide + 1, height: font.lineHeight + 1)
        line.draw(with: place, options: long ? [.usesLineFragmentOrigin, .truncatesLastVisibleLine] : .usesLineFragmentOrigin, context: nil)
    }

    private func logo(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat) {
        fill(.signGreen, x, y, size, size, radius: size * 0.225)
        context.saveGState()
        context.translateBy(x: x + size / 2, y: y + size / 2)
        context.rotate(by: .pi / 4)
        fill(.signYellow, -size * 0.305, -size * 0.305, size * 0.61, size * 0.61, radius: size * 0.07)
        context.restoreGState()
        let road = WindingRoad().path(in: CGRect(x: x + size * 0.22, y: y + size * 0.22, width: size * 0.56, height: size * 0.56))
        context.setStrokeColor(UIColor(Color.ink).cgColor)
        context.setLineWidth(size * 0.086)
        context.addPath(road.cgPath)
        context.strokePath()
    }
}
