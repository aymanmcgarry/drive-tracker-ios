import MapKit
import SwiftUI

/// Makes one picture of a drive. Home is hidden unless the person turns that off.
struct ShareScreen: View {
    static let colors: [(name: LocalizedStringKey, color: Color)] = [("Green", .signGreen), ("Blue", .signBlue), ("Brown", .signBrown), ("Red", .signRed), ("Orange", Color(red: 0.88, green: 0.45, blue: 0))]

    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    var drive: Drive
    @State private var color = 0
    @State private var shot: MKMapSnapshotter.Snapshot?
    @State private var didFail = false
    @State private var picture: UIImage?
    @State private var attempt = 0

    private var path: [Spot]? { model.preferences.hidesEnds ? Path.hidingEnds(drive.path, by: Path.nearHome) : drive.path }

    var body: some View {
        @Bindable var preferences = model.preferences
        VStack(spacing: 0) {
            Text("Share picture").font(.road(21)).frame(maxWidth: .infinity, minHeight: 44)
                .overlay(alignment: .leading) { CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() } }
            preview.frame(maxWidth: 320, maxHeight: .infinity).padding(.vertical, 18)
            Toggle(isOn: $preferences.hidesEnds) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hide where I start and stop").font(.road(18))
                    Text(preferences.distance.homeCut).font(.road(15, .semibold)).foregroundStyle(Color.quiet)
                }
            }
            .tint(.signGreen).padding(.horizontal, 6)
            HStack(spacing: 14) {
                ForEach(Self.colors.indices, id: \.self) { index in
                    Button { color = index } label: {
                        RoundedRectangle(cornerRadius: 12).fill(Self.colors[index].color).frame(width: 46, height: 46)
                            .padding(5).overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.ink, lineWidth: color == index ? 3 : 0) }
                    }
                    .accessibilityLabel(Self.colors[index].name).accessibilityAddTraits(color == index ? .isSelected : [])
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 18)
            if let picture {
                let image = Image(uiImage: picture)
                ShareLink(item: image, preview: SharePreview(drive.name, image: image)) { Text("Share") }.buttonStyle(.road)
            } else {
                Button("Share") {}.buttonStyle(.road(.paper, .quiet)).disabled(true)
            }
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 12).belowWindowButtons()
        .background(.white)
        .signLetters()
        .task(id: "\(preferences.hidesEnds) \(attempt)") { await photograph() }
        .onChange(of: color) { paint() }
    }

    @ViewBuilder
    private var preview: some View {
        if let picture {
            Image(uiImage: picture).resizable().scaledToFit().clipShape(.rect(cornerRadius: 20)).shadow(color: .black.opacity(0.22), radius: 12, y: 6)
                .accessibilityLabel("Picture of \(drive.name)")
        } else {
            RoundedRectangle(cornerRadius: 20).fill(Color.paper).aspectRatio(0.8, contentMode: .fit)
                .overlay {
                    if path == nil {
                        Text("This drive is too short to hide your home. Turn off the switch below to share it anyway.").font(.road(18, .bold)).multilineTextAlignment(.center).padding(24)
                    } else if didFail {
                        VStack(spacing: 14) {
                            Text("The map picture needs internet.").font(.road(18, .bold)).multilineTextAlignment(.center)
                            Button("Try again") { attempt += 1 }.font(.road(18)).foregroundStyle(Color.signBlue)
                        }
                        .padding(24)
                    } else { ProgressView() }
                }
        }
    }

    private func photograph() async {
        (shot, picture, didFail) = (nil, nil, false)
        guard let path, !path.isEmpty else { return }
        var box = path.reduce(MKMapRect.null) { $0.union(.init(origin: .init(.init($1)), size: .init(width: 1, height: 1))) }
        let side = max(box.width / SharePicture.map.width * SharePicture.map.height, box.height, 6000)
        let size = MKMapSize(width: side * SharePicture.map.width / SharePicture.map.height * 1.25, height: side * 1.25)
        box = .init(x: box.midX - size.width / 2, y: box.midY - size.height / 2, width: size.width, height: size.height)
        let options = MKMapSnapshotter.Options()
        options.mapRect = box
        options.size = SharePicture.map
        // The phone's own sharpness. Apple refuses any other ("Invalid content scale"), and an iPhone SE or iPad has 2, not 3.
        let sharpness = displayScale
        options.traitCollection = UITraitCollection { $0.displayScale = sharpness; $0.userInterfaceStyle = .light }
        let style = MKStandardMapConfiguration()
        style.pointOfInterestFilter = .excludingAll
        options.preferredConfiguration = style
        let snapshotter = MKMapSnapshotter(options: options)
        // Apple can keep trying for a long time on a bad connection. Better to say so and offer another try.
        let patience = Task {
            try await Task.sleep(for: .seconds(20))
            snapshotter.cancel()
        }
        defer { patience.cancel() }
        do {
            let shot = try await snapshotter.start()
            guard !Task.isCancelled else { return }
            self.shot = shot
            paint()
        } catch { if !Task.isCancelled { didFail = true } }
    }

    private func paint() {
        guard let shot, let path else { return }
        let ink = UIColor(Self.colors[color].color)
        let map = UIGraphicsImageRenderer(size: shot.image.size, format: .init(for: .init(displayScale: 3))).image { _ in
            shot.image.draw(at: .zero)
            let line = UIBezierPath()
            for (index, spot) in path.enumerated() {
                let point = shot.point(for: .init(spot))
                if index == 0 { line.move(to: point) } else { line.addLine(to: point) }
            }
            (line.lineCapStyle, line.lineJoinStyle) = (.round, .round)
            for (width, color) in [(11, UIColor.white), (7, ink)] {
                line.lineWidth = CGFloat(width)
                color.setStroke()
                line.stroke()
            }
        }
        let card = ImageRenderer(content: SharePicture(map: map, drive: drive, distance: model.preferences.distance, color: Self.colors[color].color))
        card.scale = 3
        card.isOpaque = true
        picture = card.uiImage
    }
}

/// The picture people send: 1080 by 1350, map on top so Apple's map credit stays readable.
struct SharePicture: View {
    static let map = CGSize(width: 360, height: 356)
    var map: UIImage
    var drive: Drive
    var distance: Distance
    var color: Color

    var body: some View {
        VStack(spacing: 0) {
            Image(uiImage: map).resizable().frame(width: Self.map.width, height: Self.map.height)
            Sign(color: color, radius: 14, line: 2.5) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(drive.name).font(.custom("Overpass-ExtraBold", fixedSize: 23)).lineLimit(1).minimumScaleFactor(0.6)
                        Text("\(distance.number(drive.meters)) \(distance.word), \(Clock.words(drive.seconds))").font(.custom("Overpass-Bold", fixedSize: 15.5))
                    }
                    Spacer(minLength: 10)
                    Logo(size: 40)
                }
                .padding(.horizontal, 8).frame(maxHeight: .infinity)
            }
            .padding(9).frame(height: 94)
        }
        .frame(width: 360, height: 450).background(.white)
        .environment(\.layoutDirection, Reading.direction)
    }
}
