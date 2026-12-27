import SwiftUI

/// The person's own highway sign, with the farthest places they drove to. Looking and sharing are free.
struct SignScreen: View {
    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var towns: [UUID: String] = [:]
    @State private var places: [SignPlace] = []
    @State private var isReady = false

    private var isExample: Bool { model.drives.isEmpty }
    private var rows: [SignPlace.Row] { isExample ? ExampleDrive.sign : SignPlace.rows(places, towns: towns) }

    var body: some View {
        let distance = model.preferences.distance
        VStack(spacing: 0) {
            Text("Your road sign").font(.road(21)).frame(maxWidth: .infinity, minHeight: 44)
                .overlay(alignment: .leading) { CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() } }
            ScrollView {
                VStack(spacing: 22) {
                    DistanceSign(rows: rows, distance: distance).padding(.top, 26)
                    Text(isExample ? "This is an example. Your own drives will show here." : "The farthest places you drove to, and how far each one is from where you set off.")
                        .note(.quiet).multilineTextAlignment(.center)
                }
                .padding(.bottom, 16).topRowFirst()
            }
            .scrollBounceBehavior(.basedOnSize)
            if !isExample {
                if isReady, let picture = picture(distance) {
                    let image = Image(uiImage: picture)
                    ShareLink(item: image, preview: SharePreview(Text("Your road sign"), image: image)) { Text("Share") }.buttonStyle(.road)
                } else {
                    Button("Share") {}.buttonStyle(.road(.paper, .quiet)).disabled(true)
                }
            }
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 12).belowWindowButtons()
        .background(.white)
        .sheetLook(.white)
        .task {
            places = SignPlace.farthest(model.drives)
            await PlaceNames.towns(for: places) { towns[$0] = $1 }
            isReady = true
        }
    }

    private func picture(_ distance: Distance) -> UIImage? {
        let card = ImageRenderer(content: SignPicture(rows: rows, distance: distance))
        card.scale = 3
        card.isOpaque = true
        return card.uiImage
    }
}

/// Places on the left and distances on the right, on two posts.
struct DistanceSign: View {
    var rows: [SignPlace.Row]
    var distance: Distance

    var body: some View {
        VStack(spacing: 0) {
            Sign(color: .signGreen, radius: 20, line: 4) {
                VStack(spacing: 14) {
                    ForEach(rows) { row in
                        let number = distance.onSign(row.meters)
                        HStack(alignment: .firstTextBaseline, spacing: 18) {
                            Text(row.name).lineLimit(1).minimumScaleFactor(0.5)
                            Spacer(minLength: 0)
                            Text(number).monospacedDigit().layoutPriority(1)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(row.name), \(number) \(distance.word)")
                    }
                }
                .font(.road(34)).padding(.horizontal, 14).padding(.vertical, 18)
            }
            HStack(spacing: 130) {
                ForEach(0..<2, id: \.self) { _ in Color.signGray.frame(width: 12, height: 56) }
            }
            .frame(maxWidth: .infinity)
            .overlay(alignment: .topTrailing) { Text(distance.word).font(.road(18, .bold)).foregroundStyle(Color.ink).padding(.top, 8).padding(.trailing, 10) }
            .accessibilityHidden(true)
        }
    }
}

/// The picture people send: 1080 by 1350.
struct SignPicture: View {
    var rows: [SignPlace.Row]
    var distance: Distance

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            DistanceSign(rows: rows, distance: distance)
            HStack(spacing: 10) {
                Logo(size: 34)
                Spacer()
            }
            .padding(.vertical, 14)
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 20)
        .frame(width: 360, height: 450).background(Color.signYellow)
        .environment(\.dynamicTypeSize, .large)
        .environment(\.layoutDirection, Reading.direction)
    }
}
