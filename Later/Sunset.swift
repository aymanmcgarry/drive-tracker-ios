import SwiftUI
@testable import Roadquilt // Delete this line when the file moves into the app.

extension PosterStyle {
    static let sunset = PosterStyle(id: "sunset", name: say("Sunset")) { $0.sunset() }
}

extension PosterPainter {
    func sunset() {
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
}
