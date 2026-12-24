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

    enum Face: String {
        case heavy = "Overpass-ExtraBold", bold = "Overpass-Bold"
    }

    enum Side {
        case left, middle, right
    }

    let context: CGContext
    let content: PosterContent
    var width: CGFloat { Self.size.width }
    var height: CGFloat { Self.size.height }

    /// Three times the sheet is 1080 by 1620, sharp enough to send or print small.
    static func image(_ style: PosterStyle, _ content: PosterContent, scale: CGFloat = 3) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let painter = PosterPainter(context: renderer.cgContext, content: content)
            style.paint(painter)
        }
    }

    // MARK: Paint

    func shade(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    func fill(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, radius: CGFloat = 0) {
        UIColor(color).setFill()
        UIBezierPath(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius).fill()
    }

    func frame(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, radius: CGFloat, line: CGFloat) {
        UIColor(color).setStroke()
        let edge = UIBezierPath(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: radius)
        edge.lineWidth = line
        edge.stroke()
    }

    func shape(_ color: Color, _ corners: [(CGFloat, CGFloat)]) {
        context.setFillColor(UIColor(color).cgColor)
        context.addLines(between: corners.map { CGPoint(x: $0.0, y: $0.1) })
        context.fillPath()
    }

    func roads(_ color: Color, _ line: CGFloat, _ place: CGRect, dash: [CGFloat] = [], only: [[Spot]]? = nil) {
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
    func text(_ words: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: Color, _ side: Side = .left, within limit: CGFloat = .infinity, face: Face = .heavy) {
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

    func logo(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat) {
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
