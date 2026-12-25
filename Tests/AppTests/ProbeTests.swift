import MapKit
import XCTest

@MainActor
final class ProbeTests: XCTestCase {
    func testSnapshots() async {
        for scale in [2.0, 3.0, 2.0, 3.0] {
            let options = MKMapSnapshotter.Options()
            options.region = .init(center: .init(latitude: 37.9, longitude: -122.5), latitudinalMeters: 20000, longitudinalMeters: 20000)
            options.size = CGSize(width: 360, height: 356)
            options.traitCollection = UITraitCollection { $0.displayScale = scale; $0.userInterfaceStyle = .light }
            let snapshotter = MKMapSnapshotter(options: options), began = Date()
            let patience = Task { try await Task.sleep(for: .seconds(25)); snapshotter.cancel() }
            do {
                let shot = try await snapshotter.start()
                print("PROBE-RESULT scale", scale, "made", shot.image.size, shot.image.scale, Date().timeIntervalSince(began))
            } catch { print("PROBE-RESULT scale", scale, "error", error, Date().timeIntervalSince(began)) }
            patience.cancel()
        }
    }
}
