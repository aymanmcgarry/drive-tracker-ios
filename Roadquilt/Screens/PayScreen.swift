import StoreKit
import SwiftUI

/// The only sales screen: one highway sign with what the plan opens, one price, one button.
struct PayScreen: View {
    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isBusy = false
    @State private var message: String?
    @State private var isReading = false
    @State private var poster: UIImage?

    private var price: String { model.purchases.price }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text("Keep all your roads open").font(.road(44)).minimumScaleFactor(0.7).lineLimit(3)
                    Spacer(minLength: 8)
                    CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() }
                }
                .padding(.bottom, 12)
                switch model.purchases.offer {
                case .asking: ProgressView().tint(.ink).frame(maxWidth: .infinity, minHeight: 260)
                case .unreachable:
                    VStack(spacing: 14) {
                        Text("Prices come from the App Store, and it can’t be reached right now.").font(.road(18, .bold)).multilineTextAlignment(.center)
                        Button("Try again") { Task { await model.purchases.load() } }.buttonStyle(.road(.ink, .white))
                    }
                    .frame(maxWidth: .infinity, minHeight: 260)
                case .forSale:
                    planSign
                    HStack(spacing: 150) { post; post }.frame(maxWidth: .infinity)
                    Button(action: buy) {
                        if isBusy { ProgressView().tint(.white) } else { Text("Subscribe for \(price) a month") }
                    }
                    .buttonStyle(.road(.ink, .white, height: 60)).disabled(isBusy)
                }
                Text(promise).font(.road(17, .semibold)).fixedSize(horizontal: false, vertical: true).padding(.top, 16)
                // In one row, or in two where the words are long.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 0) { notNow; Spacer(minLength: 0); restoreLink; Spacer(minLength: 0); terms; Spacer(minLength: 0); privacy }
                    VStack(spacing: 0) {
                        HStack(spacing: 0) { notNow; Spacer(minLength: 0); restoreLink }
                        HStack(spacing: 0) { terms; Spacer(minLength: 0); privacy }
                    }
                }
                .padding(.top, 12)
            }
            .padding(.horizontal, 18).padding(.top, 24).padding(.bottom, 10).belowWindowButtons()
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Color.ink)
        .background(Color.signYellow)
        .sheetLook(Color.signYellow)
        .presentationSizing(.page) // on an iPad the whole page shows, down to Restore and Terms
        .onChange(of: price, initial: true) { if !price.isEmpty { model.preferences.sawPrice = true } }
        .sheet(isPresented: $isReading) { PrivacyScreen() }
        .alert(message ?? "", isPresented: .init(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} }
    }

    private var notNow: some View { Button { dismiss() } label: { small("Not now") } }
    private var restoreLink: some View { Button(action: restore) { small("Restore") } }
    private var terms: some View { Link(destination: AppInfo.termsURL) { small("Terms") } }
    private var privacy: some View { Button { isReading = true } label: { small("Privacy") } }

    private var promise: String {
        switch model.list.gray.count {
        case 0: say("Free always opens your latest 10 drives. Older ones stay saved.")
        case 1: say("Free always opens your latest 10 drives. Your older one stays saved.")
        case let gray: say("Free always opens your latest 10 drives. Your \(gray) older ones stay saved.")
        }
    }

    /// A highway sign with the plan's name on the tab, like an exit number.
    private var planSign: some View {
        VStack(alignment: .trailing, spacing: -5) {
            Text("All Roads").font(.road(16)).foregroundStyle(.white)
                .padding(.horizontal, 14).frame(height: 28)
                .overlay { UnevenRoundedRectangle(topLeadingRadius: 7, topTrailingRadius: 7).strokeBorder(.white, lineWidth: 2.5) }
                .padding(.horizontal, 4).padding(.top, 4).padding(.bottom, 3)
                .background(Color.signGreen, in: UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10))
                .padding(.trailing, 18)
            Sign(color: .signGreen) {
                VStack(alignment: .leading, spacing: 0) {
                    part(olderTitle, olderNames)
                    HStack(spacing: 14) {
                        part(say("A new road poster style every month"), say("Made from your own drives."))
                        if let poster {
                            Image(uiImage: poster).resizable().frame(width: 74, height: 111).clipShape(.rect(cornerRadius: 4))
                                .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(.white, lineWidth: 2) }
                                .rotationEffect(.degrees(4)).padding(.trailing, 4).accessibilityHidden(true)
                        }
                    }
                    .padding(.top, 14)
                    Color.white.frame(height: 3).padding(.top, 14).padding(.bottom, 10)
                    Text("\(price) a month").font(.road(42)).lineLimit(1).minimumScaleFactor(0.6)
                    Text("Renews every month until you cancel.").font(.road(17, .bold)).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 13).padding(.vertical, 13)
            }
        }
        .accessibilityElement(children: .combine)
        .task { paintPoster() }
    }

    private func part(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.road(22, .bold))
            Text(detail).font(.road(16, .semibold))
        }
        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }

    private var olderTitle: String {
        switch model.list.gray.count {
        case 0: say("Every drive, however old")
        case 1: say("Your older drive")
        case let gray: say("Your \(gray) older drives")
        }
    }

    private var olderNames: String {
        let gray = model.list.gray
        if gray.isEmpty { return say("Free opens your latest 10. The plan opens them all.") }
        if gray.count <= 3 { return gray.map(\.name).formatted(.list(type: .and)) }
        return say("\(gray[0].name), \(gray[1].name) and \(gray.count - 2) more")
    }

    /// A bright one. The dark ones can't be made out this small, and a person has to see what they would pay for.
    static let posterStyle = PosterStyle.highwaySign

    private func paintPoster() {
        guard let month = RoadMonth.all(model.drives.isEmpty ? [ExampleDrive.drive] : model.drives).first else { return }
        let content = PosterContent(month, distance: model.preferences.distance, hidesEnds: model.preferences.hidesEnds)
        poster = PosterPainter.image(Self.posterStyle, content, scale: 1.5)
    }

    /// Small words, with enough room around them for a finger.
    private func small(_ name: LocalizedStringKey) -> some View {
        Text(name).font(.road(14, .bold)).padding(.horizontal, 6).frame(minWidth: 44, minHeight: 44).contentShape(.rect)
    }

    private var post: some View { Color.signGray.frame(width: 12, height: 22) }

    private func buy() {
        isBusy = true
        Task {
            defer { isBusy = false }
            switch await model.purchases.buy() {
            case .opened: finish()
            case .changedMind: break
            case .note(let words): message = words
            }
        }
    }

    private func restore() {
        Task {
            if await model.purchases.restore() { finish() } else { message = say("No running plan was found for this Apple Account.") }
        }
    }

    private func finish() {
        model.didPay()
        dismiss()
    }
}
