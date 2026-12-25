import SwiftUI
@testable import Roadquilt // Delete this line when the file moves into the app.

extension PosterStyle {
    static let roadWork = PosterStyle(id: "roadWork", name: say("Road work")) { $0.roadWork() }
}

extension PosterPainter {
    func roadWork() {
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
        plain.fill(.ink, -122, -122, 244, 244, radius: 22)
        plain.fill(orange, -116, -116, 232, 232, radius: 17)
        plain.frame(.ink, -107, -107, 214, 214, radius: 11, line: 4)
        context.restoreGState()
        roads(.ink, 4, CGRect(x: 101, y: 157, width: 158, height: 158))
        text(content.name.uppercased(), 24, 456, 40, .ink, within: 240)
        text(content.year, 336, 455, 24, .ink, .right, face: .bold)
        text(say("Road work done: \(content.total)"), 24, 484, 19, .ink, within: 312, face: .bold)
    }
}
