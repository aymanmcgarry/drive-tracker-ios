import SwiftUI

/// A small drawing of a route.
struct RouteShape: Shape {
    var points: [Double]

    /// Fits a path into a square, with north up. At most 30 points, to stay small on the Lock Screen.
    static func points(_ path: [Spot]) -> [Double] {
        guard path.count > 1, let first = path.first else { return [] }
        let step = max(1, Double(path.count - 1) / 29)
        let few = stride(from: 0, through: Double(path.count - 1) + 0.01, by: step).map { path[min(path.count - 1, Int($0.rounded()))] }
        let squeeze = cos(first.latitude * .pi / 180)
        let x = few.map { $0.longitude * squeeze }, y = few.map { -$0.latitude }
        let size = max(x.max()! - x.min()!, y.max()! - y.min()!, 0.0001)
        let left = (x.min()! + x.max()! - size) / 2, top = (y.min()! + y.max()! - size) / 2
        return zip(x, y).flatMap { [(($0 - left) / size * 1000).rounded() / 1000, (($1 - top) / size * 1000).rounded() / 1000] }
    }

    func path(in rect: CGRect) -> SwiftUI.Path {
        SwiftUI.Path { path in
            for index in stride(from: 0, to: points.count - 1, by: 2) {
                let point = CGPoint(x: rect.minX + points[index] * rect.width, y: rect.minY + points[index + 1] * rect.height)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
        }
    }
}
