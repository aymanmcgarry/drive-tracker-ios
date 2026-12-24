import SwiftUI

extension PosterStyle {
    static let nightDrive = PosterStyle(id: "nightDrive", name: say("Night drive")) { $0.nightDrive() }
}

extension PosterPainter {
    func nightDrive() {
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
}
