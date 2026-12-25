import SwiftUI

extension Color {
    static let signGreen = Color(red: 0x0B / 255, green: 0x7A / 255, blue: 0x46 / 255)
    static let signBlue = Color(red: 0x12 / 255, green: 0x57 / 255, blue: 0xD6 / 255)
    static let signBrown = Color(red: 0x7A / 255, green: 0x4A / 255, blue: 0x1E / 255)
    static let signRed = Color(red: 0xD9 / 255, green: 0x29 / 255, blue: 0x1C / 255)
    static let signYellow = Color(red: 1, green: 0xC8 / 255, blue: 0)
    static let signGray = Color(red: 0x66 / 255, green: 0x6E / 255, blue: 0x6B / 255)
    static let ink = Color(red: 0x14 / 255, green: 0x12 / 255, blue: 0x0A / 255)
    static let quiet = Color(red: 0x5A / 255, green: 0x57 / 255, blue: 0x4C / 255)
    static let paper = Color(red: 0xEF / 255, green: 0xED / 255, blue: 0xE4 / 255)
}

extension Font {
    /// Overpass, drawn after the letters on American highway signs. Free to use (SIL Open Font License).
    static func road(_ size: CGFloat, _ weight: Weight = .heavy) -> Font {
        let name = switch weight {
        case .heavy, .black: "Overpass-ExtraBold"
        case .bold: "Overpass-Bold"
        default: "Overpass-SemiBold"
        }
        return .custom(name, size: size, relativeTo: .body)
    }
}

/// Which side the app's language starts on. Pictures made in code don't know it by themselves.
enum Reading {
    static let isFromTheRight = Locale.Language(identifier: Bundle.main.preferredLocalizations.first ?? "en").characterDirection == .rightToLeft
    static var direction: LayoutDirection { isFromTheRight ? .rightToLeft : .leftToRight }
}

/// A road sign: a colored plate with a white line inside its edge.
struct Sign<Content: View>: View {
    var color: Color
    var radius: CGFloat = 18
    var line: CGFloat = 3
    @ViewBuilder var content: Content

    var body: some View {
        content
            .foregroundStyle(.white)
            .padding(5 + line)
            .background {
                RoundedRectangle(cornerRadius: radius).fill(color)
                RoundedRectangle(cornerRadius: radius - 5).strokeBorder(.white, lineWidth: line).padding(5)
            }
    }
}

/// The winding road on the app icon and the Lock Screen button.
struct WindingRoad: Shape {
    /// The logo looks the same in every language.
    var layoutDirectionBehavior: LayoutDirectionBehavior { .fixed }

    func path(in rect: CGRect) -> SwiftUI.Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.midX + x * rect.width, y: rect.minY + y * rect.height) }
        return SwiftUI.Path { path in
            path.move(to: at(0, 1))
            path.addCurve(to: at(-0.16, 0.61), control1: at(0, 0.82), control2: at(-0.16, 0.75))
            path.addCurve(to: at(0.16, 0.29), control1: at(-0.16, 0.47), control2: at(0.16, 0.43))
            path.addCurve(to: at(0, 0), control1: at(0.16, 0.16), control2: at(0, 0.14))
        }
    }
}

/// The logo, small.
struct Logo: View {
    var size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.225).fill(Color.signGreen).frame(width: size, height: size)
            .overlay {
                RoundedRectangle(cornerRadius: size * 0.07).fill(Color.signYellow)
                    .overlay { RoundedRectangle(cornerRadius: size * 0.045).strokeBorder(Color.ink, lineWidth: max(0.8, size * 0.016)).padding(size * 0.026) }
                    .frame(width: size * 0.61, height: size * 0.61).rotationEffect(.degrees(45))
            }
            .overlay { WindingRoad().stroke(Color.ink, lineWidth: size * 0.086).frame(width: size * 0.56, height: size * 0.56) }
            .accessibilityHidden(true)
    }
}
