import SwiftUI

/// The big buttons.
struct RoadButton: ButtonStyle {
    var color: Color = .signYellow
    var text: Color = .ink
    var height: CGFloat = 58

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.road(height > 60 ? 21 : 19))
            .lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(text)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(color, in: .rect(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(.rect)
    }
}

extension ButtonStyle where Self == RoadButton {
    static var road: RoadButton { .init() }
    static func road(_ color: Color, _ text: Color, height: CGFloat = 58) -> RoadButton { .init(color: color, text: text, height: height) }
}

extension View {
    /// Letters grow with the phone's setting until this size. Above it, words on signs would be cut off.
    /// A sheet doesn't take this over from the screen under it, so every sheet asks for it.
    func signLetters() -> some View { dynamicTypeSize(...DynamicTypeSize.xxxLarge) }

    func sheetLook(_ color: Color) -> some View { signLetters().presentationBackground(color) }
}

/// On an iPad with iOS 26 or later an iPhone app opens in a window, and Apple's three window buttons cover its top left corner.
enum WindowButtons {
    /// An iPhone app on an iPad is told it runs on a phone, so the model has to say it.
    @MainActor static let room: CGFloat = {
        if #available(iOS 26, *), UIDevice.current.model.hasPrefix("iPad") { return 34 }
        return 0
    }()
}

extension View {
    /// For everything that starts in the top left corner.
    func belowWindowButtons() -> some View { padding(.top, WindowButtons.room) }
}

/// On an iPhone Duo's cover screen the clock is at the side, so the strip where a tap scrolls a page back up lies right over the
/// top row of buttons. A scrolled page would then take the first tap on Close for itself. There the strip is switched off.
/// Everywhere else a tap on the clock scrolls up, as people are used to.
private struct TopRowFirst: UIViewRepresentable {
    var scrollsUp: Bool

    final class Finder: UIView {
        var scrollsUp = true { didSet { look() } }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            look()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            look()
        }

        private func look() {
            var above = superview
            while let view = above, !(view is UIScrollView) { above = view.superview }
            (above as? UIScrollView)?.scrollsToTop = scrollsUp
        }
    }

    func makeUIView(context: Context) -> Finder {
        let finder = Finder()
        finder.isUserInteractionEnabled = false
        return finder
    }

    func updateUIView(_ finder: Finder, context: Context) {
        finder.scrollsUp = scrollsUp
        finder.setNeedsLayout()
    }
}

extension EnvironmentValues {
    /// False on an iPhone Duo's cover screen. RootView finds out, because a window doesn't know it yet when its first page is made.
    @Entry var hasClockOnTop = true
}

private struct TopRow: ViewModifier {
    @Environment(\.hasClockOnTop) private var hasClockOnTop
    var isSideways: Bool

    func body(content: Content) -> some View {
        // iOS only scrolls up when a single scroll view on the page wants to, so rows that go sideways never do.
        content.background(TopRowFirst(scrollsUp: hasClockOnTop && !isSideways).accessibilityHidden(true))
    }
}

extension View {
    /// For what is inside every scroll view.
    func topRowFirst(isSideways: Bool = false) -> some View { modifier(TopRow(isSideways: isSideways)) }
}

/// The small square buttons in the corners.
struct CornerButton: View {
    var symbol: String
    var name: LocalizedStringKey
    var color: Color = .white
    var ink: Color = .ink
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 18, weight: .bold)).foregroundStyle(ink)
                .frame(width: 44, height: 44)
                .background(color, in: .rect(cornerRadius: 12))
                .shadow(color: .black.opacity(color == .white ? 0.14 : 0), radius: 6, y: 3)
        }
        .accessibilityLabel(name)
    }
}

/// Miles, hours and speed, like the distances on a highway sign.
struct NumberSign: View {
    var rows: [(String, String)]

    var body: some View {
        Sign(color: .signGreen) {
            VStack(spacing: 8) {
                ForEach(rows, id: \.0) { name, number in
                    HStack {
                        Text(name)
                        Spacer()
                        Text(number).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .font(.road(25, .bold)).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 14).padding(.vertical, 13)
        }
    }
}

/// A brown sign with a drive's name, like the ones that point to parks.
struct NameSign: View {
    var name: String
    var note: String?

    var body: some View {
        Sign(color: .signBrown) {
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.road(31)).lineLimit(note == nil ? 2 : 1).minimumScaleFactor(0.55)
                if let note { Text(note).font(.road(16.5, .semibold)).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 11).padding(.vertical, 12)
        }
    }
}

/// A map on top and signs below, with the first sign lapping over the map.
struct MapAndSigns<Below: View>: View {
    var map: RoadMap
    var lap: CGFloat = 40
    @ViewBuilder var below: Below

    var body: some View {
        VStack(spacing: 0) {
            lapped.frame(minHeight: 150, maxHeight: .infinity).ignoresSafeArea(edges: [.top, .horizontal])
            VStack(alignment: .leading, spacing: 0) { below }
                .padding(.horizontal, 18).padding(.bottom, 12)
                .padding(.top, -lap)
                .layoutPriority(1)
        }
        .foregroundStyle(Color.ink)
        .background(.white)
        .signLetters()
    }

    private var lapped: some View {
        var map = map
        map.coveredBottom = lap + 4
        return map
    }
}

extension View {
    /// The one-line notes under signs.
    func note(_ color: Color = .ink) -> some View {
        font(.road(17, .semibold)).foregroundStyle(color).padding(.horizontal, 6).fixedSize(horizontal: false, vertical: true)
    }
}

extension Drive {
    var signColor: Color { [.signGreen, .signBrown, .signBlue][abs(color) % 3] }
    var mapLine: RoadMap.Line { .init(id: id, path: path) }
}
