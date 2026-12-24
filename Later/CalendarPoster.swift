import SwiftUI
@testable import Roadquilt // Delete this line when the file moves into the app.

extension PosterStyle {
    static let calendar = PosterStyle(id: "calendar", name: say("Calendar")) { $0.calendar() }
}

extension PosterPainter {
    func calendar() {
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
}
