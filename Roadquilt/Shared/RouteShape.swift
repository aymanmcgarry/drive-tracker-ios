import SwiftUI

/// A small drawing of a route.
struct RouteShape: Shape {
    var points: [Double]
    /// A route keeps east on the right in every language.
    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

    /// Fits a path into a square, with north up. At most 30 points, to stay small on the Lock Screen.
    static func points(_ path: [Spot]) -> [Double] {
        guard path.count > 1, let first = path.first else { return [] }
        let last = path.count - 1
        let few: [Spot] = last < 30 ? path : (0..<30).map { path[Int((Double($0 * last) / 29).rounded())] }
        let squeeze = cos(first.latitude * .pi / 180)
        let x: [Double] = few.map { $0.longitude * squeeze }
        let y: [Double] = few.map { -$0.latitude }
        let width = x.max()! - x.min()!, height = y.max()! - y.min()!
        let size = max(width, height, 0.0001)
        let left = x.min()! - (size - width) / 2, top = y.min()! - (size - height) / 2
        func thousandths(_ value: Double) -> Double { (value * 1000).rounded() / 1000 }
        var points: [Double] = []
        for index in few.indices {
            points.append(thousandths((x[index] - left) / size))
            points.append(thousandths((y[index] - top) / size))
        }
        return points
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
