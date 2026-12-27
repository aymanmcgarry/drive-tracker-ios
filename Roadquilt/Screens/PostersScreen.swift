import SwiftUI

/// One month of the person's own roads as a poster, in a choice of styles.
/// Everyone can look. Sharing is part of the plan.
struct PostersScreen: View {
    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var style: PosterStyle?
    @State private var month: Month?
    @State private var picture: UIImage?
    @State private var small: [String: UIImage] = [:]
    @State private var isPaying = false
    @State private var room: CGFloat = 0

    /// Before the first drive, the example stands in.
    private var months: [RoadMonth] { RoadMonth.all(model.drives.isEmpty ? [ExampleDrive.drive] : model.list.open) }
    private var shown: PosterStyle { style ?? .newest }

    var body: some View {
        @Bindable var preferences = model.preferences
        let months = months, roadMonth = months.first { $0.month == month } ?? months.first
        VStack(spacing: 0) {
            Text("Road posters").font(.road(21)).frame(maxWidth: .infinity, minHeight: 44)
                .overlay(alignment: .leading) { CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() } }
                .padding(.horizontal, 18).padding(.top, 14).belowWindowButtons()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    preview(roadMonth).padding(.vertical, 16)
                    if model.drives.isEmpty { Text("This is an example. Your own drives will show here.").note(.quiet).padding(.horizontal, 18).padding(.bottom, 16) }
                    if months.count > 1 { monthPicker(months, picked: roadMonth?.month).padding(.bottom, 16) }
                    Text("Style").font(.road(18)).padding(.horizontal, 24).padding(.bottom, 8)
                    styles
                    Toggle(isOn: $preferences.hidesEnds) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Hide where I start and stop").font(.road(18))
                            Text(isEmpty(roadMonth) ? say("These drives are too short to hide your home. Turn this off to draw them.") : preferences.distance.homeCutEveryDrive)
                                .font(.road(15, .semibold)).foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .tint(.signGreen).padding(.horizontal, 24).padding(.vertical, 18)
                }
                .topRowFirst()
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { room = $0 }
            Group {
                if !model.purchases.isPaid {
                    Button { isPaying = true } label: { Label("Share poster", systemImage: "lock.fill") }.buttonStyle(.road)
                } else if let picture {
                    let image = Image(uiImage: picture)
                    ShareLink(item: image, preview: SharePreview("Road poster", image: image)) { Text("Share poster") }.buttonStyle(.road)
                } else {
                    Button("Share poster") {}.buttonStyle(.road(.paper, .quiet)).disabled(true)
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
        }
        .foregroundStyle(Color.ink)
        .background(.white)
        .sheetLook(.white)
        .sheet(isPresented: $isPaying) { PayScreen() }
        .task(id: "\(roadMonth?.id ?? 0) \(preferences.hidesEnds) \(model.drives.count)") { paint(roadMonth, all: true) }
        .onChange(of: style?.id) { paint(roadMonth, all: false) }
    }

    private func isEmpty(_ month: RoadMonth?) -> Bool {
        guard let month, model.preferences.hidesEnds else { return false }
        return PosterContent(month, distance: model.preferences.distance, hidesEnds: true).roads.isEmpty
    }

    /// Smaller where the switch below would be cut in half by the button.
    private var posterHeight: CGFloat { min(330, max(230, room - 400)) }

    private func preview(_ month: RoadMonth?) -> some View {
        Group {
            if let picture, let month {
                Image(uiImage: picture).resizable().scaledToFit()
                    .accessibilityLabel("Poster of \(month.month.name), \(shown.name)")
            } else { Color.paper.aspectRatio(2 / 3, contentMode: .fit) }
        }
        .clipShape(.rect(cornerRadius: 6)).frame(height: posterHeight).shadow(color: .black.opacity(0.24), radius: 12, y: 6)
        .frame(maxWidth: .infinity)
    }

    private func monthPicker(_ months: [RoadMonth], picked: Month?) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(months) { item in
                    let isPicked = item.month == picked
                    Button { month = item.month } label: {
                        Text(item.month.year == Month(.now).year ? item.month.name : "\(item.month.name) \(item.month.year.plain())").font(.road(16, .bold))
                            .foregroundStyle(isPicked ? .white : Color.ink)
                            .padding(.horizontal, 16).frame(minHeight: 44)
                            .background(isPicked ? Color.signGreen : .paper, in: .rect(cornerRadius: 11))
                    }
                    .accessibilityAddTraits(isPicked ? .isSelected : [])
                }
            }
            .padding(.horizontal, 18).topRowFirst(isSideways: true)
        }
        .scrollIndicators(.hidden)
    }

    private var styles: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 4) {
                ForEach(PosterStyle.all) { item in
                    Button { style = item } label: { tile(item) }
                        .accessibilityLabel(item.name).accessibilityAddTraits(item == shown ? .isSelected : [])
                }
            }
            .buttonStyle(.plain).padding(.horizontal, 10).topRowFirst(isSideways: true)
        }
        .scrollIndicators(.hidden)
    }

    private func tile(_ item: PosterStyle) -> some View {
        VStack(spacing: 5) {
            Group {
                if let image = small[item.id] { Image(uiImage: image).resizable() } else { Color.paper }
            }
            .frame(width: 70, height: 105).clipShape(.rect(cornerRadius: 6))
            .padding(4).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color.ink, lineWidth: item == shown ? 3 : 0) }
            Text(item.name).font(.road(14, .bold)).foregroundStyle(Color.ink).lineLimit(2).multilineTextAlignment(.center)
            Text(item == .newest ? "New" : " ").font(.road(14, .semibold)).foregroundStyle(Color.quiet).lineLimit(1)
        }
        .minimumScaleFactor(0.8).frame(width: 108) // a word like "Autobahnschild" stays in one piece
    }

    private func paint(_ month: RoadMonth?, all: Bool) {
        guard let month else { return picture = nil }
        let content = PosterContent(month, distance: model.preferences.distance, hidesEnds: model.preferences.hidesEnds)
        picture = PosterPainter.image(shown, content)
        guard all else { return }
        for item in PosterStyle.all { small[item.id] = PosterPainter.image(item, content, scale: 0.7) }
    }
}
