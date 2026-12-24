import StoreKit
import SwiftUI

/// The only sales screen: two signs, two prices, one button.
struct PayScreen: View {
    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var pick = Purchases.Plan.yearly
    @State private var isBusy = false
    @State private var message: String?
    @State private var isReading = false

    private var picked: Product? { pick == .yearly ? model.purchases.yearly : model.purchases.once }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text("Two ways to open the whole map").font(.road(44)).minimumScaleFactor(0.7).lineLimit(3)
                    Spacer(minLength: 8)
                    CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() }
                }
                Text(promise).font(.road(18, .semibold)).fixedSize(horizontal: false, vertical: true).padding(.top, 14).padding(.bottom, 30)
                switch model.purchases.shelf {
                case .loading: ProgressView().tint(.ink).frame(maxWidth: .infinity, minHeight: 260)
                case .failed:
                    VStack(spacing: 14) {
                        Text("Prices come from the App Store, and it can’t be reached right now.").font(.road(18, .bold)).multilineTextAlignment(.center)
                        Button("Try again") { Task { await model.purchases.load() } }.buttonStyle(.road(.ink, .white))
                    }
                    .frame(maxWidth: .infinity, minHeight: 260)
                case .ready:
                    exit("Exit 1", .yearly, price: "\(model.purchases.yearly?.displayPrice ?? "") a year", note: "Renews until you cancel", color: .signGreen)
                    exit("Exit 2", .once, price: "\(model.purchases.once?.displayPrice ?? "") once", note: "Yours for good", color: .signBlue).padding(.top, 12)
                    Button(action: buy) {
                        if isBusy { ProgressView().tint(.white) } else { Text("Open my whole map, \(picked?.displayPrice ?? "")") }
                    }
                    .buttonStyle(.road(.ink, .white, height: 60)).disabled(isBusy).padding(.top, 28)
                    Text("Tap a sign to switch.").font(.road(15, .semibold)).frame(maxWidth: .infinity).padding(.top, 10)
                }
                HStack {
                    Button("Not now") { dismiss() }
                    Spacer()
                    Button("Restore", action: restore)
                    Spacer()
                    Link("Terms", destination: AppInfo.termsURL)
                    Spacer()
                    Button("Privacy") { isReading = true }
                }
                .font(.road(14, .bold)).frame(minHeight: 44).padding(.horizontal, 6).padding(.top, 12)
            }
            .padding(.horizontal, 18).padding(.top, 24).padding(.bottom, 10)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Color.ink)
        .background(Color.signYellow)
        .presentationBackground(Color.signYellow)
        .sheet(isPresented: $isReading) { PrivacyScreen() }
        .alert(message ?? "", isPresented: .init(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} }
    }

    private var promise: String {
        let gray = model.list.gray.count
        switch gray {
        case 0: return "Free opens your latest 10 drives. Older ones stay saved, and either sign opens them all."
        case 1: return "Free opens your latest 10 drives. Your older one is saved, and either sign opens it."
        default: return "Free opens your latest 10 drives. Your \(gray) older ones are saved, and either sign opens them."
        }
    }

    private func exit(_ tab: String, _ plan: Purchases.Plan, price: String, note: String, color: Color) -> some View {
        Button { pick = plan } label: {
            VStack(alignment: .trailing, spacing: -5) {
                Text(tab).font(.road(15)).foregroundStyle(.white)
                    .frame(width: 112, height: 27)
                    .overlay { UnevenRoundedRectangle(topLeadingRadius: 7, topTrailingRadius: 7).strokeBorder(.white, lineWidth: 2.5) }
                    .padding(.horizontal, 4).padding(.top, 4).padding(.bottom, 3)
                    .background(color, in: UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10))
                    .padding(.trailing, 18)
                Sign(color: color) {
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(price).font(.road(40)).lineLimit(1).minimumScaleFactor(0.6)
                            Text(note).font(.road(17, .bold))
                        }
                        Spacer(minLength: 6)
                        Image(systemName: pick == plan ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 30, weight: .bold)).symbolRenderingMode(.palette).foregroundStyle(pick == plan ? color : .white, .white)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 12)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(price). \(note)")
        .accessibilityAddTraits(pick == plan ? [.isButton, .isSelected] : .isButton)
    }

    private func buy() {
        guard let picked else { return }
        isBusy = true
        Task {
            let outcome = await model.purchases.buy(picked)
            isBusy = false
            switch outcome {
            case .bought: finish()
            case .cancelled: break
            case .waiting: message = "This purchase is waiting for approval. Your map opens as soon as it comes through."
            case .failed(let why): message = why
            }
        }
    }

    private func restore() {
        Task {
            if await model.purchases.restore() { finish() } else { message = "No purchase was found for this Apple Account." }
        }
    }

    private func finish() {
        model.didPay()
        dismiss()
    }
}
