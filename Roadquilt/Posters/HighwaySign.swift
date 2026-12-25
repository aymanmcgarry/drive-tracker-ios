import SwiftUI

extension PosterStyle {
    static let highwaySign = PosterStyle(id: "highwaySign", name: say("Highway sign")) { $0.highwaySign() }
}

extension PosterPainter {
    func highwaySign() {
        fill(.signGreen, 0, 0, width, height)
        frame(.white, 12, 12, 336, 516, radius: 22, line: 4)
        text(content.name, 32, 72, 46, .white, within: 215)
        text(content.year, 328, 71, 24, .white, .right, face: .bold)
        roads(.white, 4, CGRect(x: 42, y: 100, width: 276, height: 262))
        fill(.white, 32, 392, 296, 3)
        let rows = [(content.distance == .miles ? say("Miles") : say("Kilometers"), content.distance.number(content.month.meters)),
                    (say("Drives"), content.month.drives.count.plain()), (say("Hours"), Clock.hours(content.month.seconds))]
        for (index, row) in rows.enumerated() {
            let y = 434 + CGFloat(index) * 34
            text(row.0, 32, y, 30, .white, face: .bold)
            text(row.1, 328, y, 30, .white, .right, within: 130, face: .bold)
        }
    }
}
