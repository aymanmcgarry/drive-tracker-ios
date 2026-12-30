import MapKit
import SwiftUI

/// Apple's map with drives drawn on it like painted road lines.
struct RoadMap: UIViewRepresentable {
    struct Line: Equatable {
        var id: UUID
        var path: [Spot]
        var isGray = false

        /// Enough to notice a change without comparing every point.
        static func == (a: Line, b: Line) -> Bool { a.id == b.id && a.isGray == b.isGray && a.path.count == b.path.count }

        /// Every drive. The whole map is seen from far away, so small bends can go.
        static func all(_ list: DriveList) -> [Line] {
            list.drives.map { Line(id: $0.id, path: Path.simplify($0.path, tolerance: 12), isGray: list.isGray($0)) }
        }
    }

    /// Remembers the lines, so they are worked out only when the drives or the plan change.
    @MainActor
    final class Lines {
        private var list: DriveList?
        private var lines: [Line] = []
        /// Goes up with every change, and the map starts afresh with it. Apple's map doesn't always redraw when lines are swapped
        /// while it isn't moving: older roads stayed gray after someone had paid.
        private(set) var version = 0

        func of(_ new: DriveList) -> [Line] {
            if new != list { (list, lines, version) = (new, Line.all(new), version + 1) }
            return lines
        }
    }

    var lines: [Line]
    /// Thick for one drive, thin for the whole map.
    var isThick = true
    /// The car while recording. The map follows it.
    var car: Spot?
    var canMove = true
    /// Room at the bottom that a sign covers.
    var coveredBottom: CGFloat = 0
    /// Room for signs at the top where there is no clock, which makes that room everywhere else.
    var coveredTop: CGFloat = 0
    var onTap: ((UUID) -> Void)?

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        let style = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .default)
        style.pointOfInterestFilter = .excludingAll
        map.preferredConfiguration = style
        map.overrideUserInterfaceStyle = .light
        map.isPitchEnabled = false
        map.isRotateEnabled = false
        map.showsCompass = false
        map.delegate = context.coordinator
        map.isAccessibilityElement = true
        map.accessibilityLabel = say("Map of your drives")
        map.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped)))
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) { context.coordinator.show(self, on: map) }
    func makeCoordinator() -> Coordinator { Coordinator() }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate {
        private var shown: RoadMap?
        private var fittedSize = CGSize.zero
        private var carMark: MKPointAnnotation?

        func show(_ new: RoadMap, on map: MKMapView) {
            let old = shown
            shown = new
            map.isScrollEnabled = new.canMove
            map.isZoomEnabled = new.canMove
            map.layoutMargins = .init(top: 0, left: 4, bottom: new.coveredBottom, right: 4)

            if old?.lines != new.lines {
                map.removeOverlays(map.overlays)
                // Gray first, so open drives lie on top. White edges go under every line of the same kind.
                for isGray in [true, false] {
                    let lines = new.lines.filter { $0.isGray == isGray && $0.path.count > 1 }
                    guard !lines.isEmpty else { continue }
                    for part in [Paint.edge, isGray ? .gray : .green] {
                        let overlay = PaintedLines(lines.map { line in
                            let points = line.path.map(CLLocationCoordinate2D.init)
                            return MKPolyline(coordinates: points, count: points.count)
                        })
                        overlay.paint = part
                        map.addOverlay(overlay, level: .aboveRoads)
                    }
                }
            }

            if let car = new.car {
                let mark = carMark ?? MKPointAnnotation()
                mark.coordinate = .init(car)
                if carMark == nil {
                    carMark = mark
                    map.addAnnotation(mark)
                }
                if old?.car != car {
                    map.setRegion(.init(center: mark.coordinate, latitudinalMeters: 1800, longitudinalMeters: 1800), animated: old?.car != nil)
                }
            } else if old?.lines != new.lines || fittedSize != map.bounds.size {
                fit(map, animated: old != nil && fittedSize == map.bounds.size)
            }
            if map.bounds.size == .zero { DispatchQueue.main.async { [weak map] in if let map { self.fit(map, animated: false) } } }
        }

        private func fit(_ map: MKMapView, animated: Bool) {
            guard let shown, shown.car == nil, map.bounds.width > 100, map.bounds.height > 100 else { return }
            fittedSize = map.bounds.size
            var box = MKMapRect.null
            for spot in shown.lines.lazy.flatMap(\.path) { box = box.union(.init(origin: .init(.init(spot)), size: .init(width: 1, height: 1))) }
            guard !box.isNull else { return }
            let small = 1200 * MKMapPointsPerMeterAtLatitude(MKMapPoint(x: box.midX, y: box.midY).coordinate.latitude)
            if box.width < small, box.height < small { box = box.insetBy(dx: (box.width - small) / 2, dy: (box.height - small) / 2) }
            // Room for the clock. An iPhone Duo has it at the side instead of on top.
            let clock = map.window?.safeAreaInsets ?? .init(top: 1, left: 0, bottom: 0, right: 0)
            let top: CGFloat = map.bounds.height > 380 ? 100 : clock.top == 0 ? shown.coveredTop + 28 : 64
            map.setVisibleMapRect(box, edgePadding: .init(top: top, left: 32, bottom: shown.coveredBottom + 26, right: 32 + clock.right), animated: animated)
        }

        func mapView(_ map: MKMapView, regionDidChangeAnimated animated: Bool) {
            if fittedSize == .zero { fit(map, animated: false) }
        }

        func mapView(_ map: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let lines = overlay as? PaintedLines else { return MKOverlayRenderer(overlay: overlay) }
            let brush = MKMultiPolylineRenderer(multiPolyline: lines), thick = shown?.isThick ?? true
            brush.lineCap = .round
            brush.lineJoin = .round
            switch lines.paint {
            case .edge: (brush.strokeColor, brush.lineWidth) = (.white, thick ? 12 : 6.5)
            case .green: (brush.strokeColor, brush.lineWidth) = (UIColor(.signGreen), thick ? 8 : 4)
            case .gray: (brush.strokeColor, brush.lineWidth) = (UIColor(.signGray).withAlphaComponent(0.8), thick ? 8 : 4)
            }
            return brush
        }

        func mapView(_ map: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard annotation is MKPointAnnotation else { return nil }
            let view = MKAnnotationView(annotation: annotation, reuseIdentifier: "car")
            view.frame.size = CGSize(width: 34, height: 34)
            let dot = UIView(frame: view.bounds.insetBy(dx: 5, dy: 5))
            view.backgroundColor = .white
            view.layer.cornerRadius = 17
            view.layer.shadowOpacity = 0.3
            view.layer.shadowRadius = 4
            view.layer.shadowOffset = .init(width: 0, height: 2)
            dot.backgroundColor = UIColor(.signGreen)
            dot.layer.cornerRadius = 12
            view.addSubview(dot)
            view.isAccessibilityElement = false
            return view
        }

        /// Finds the drive under the finger, within about half a fingertip.
        @objc func tapped(_ tap: UITapGestureRecognizer) {
            guard let map = tap.view as? MKMapView, let shown, let onTap = shown.onTap else { return }
            let finger = tap.location(in: map)
            var best: (id: UUID, away: CGFloat)?
            for line in shown.lines {
                let points = line.path.map { map.convert(CLLocationCoordinate2D($0), toPointTo: map) }
                for (a, b) in zip(points, points.dropFirst()) {
                    let away = Self.distance(finger, a, b)
                    if away < 22, away < best?.away ?? .infinity { best = (line.id, away) }
                }
            }
            if let best { onTap(best.id) }
        }

        private static func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
            let dx = b.x - a.x, dy = b.y - a.y, span = dx * dx + dy * dy
            let share = span == 0 ? 0 : max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / span))
            return hypot(p.x - a.x - share * dx, p.y - a.y - share * dy)
        }
    }

    enum Paint { case edge, green, gray }
}

private final class PaintedLines: MKMultiPolyline {
    var paint = RoadMap.Paint.green
}

extension CLLocationCoordinate2D {
    init(_ spot: Spot) { self.init(latitude: spot.latitude, longitude: spot.longitude) }
}
