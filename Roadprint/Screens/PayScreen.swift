import StoreKit
import SwiftUI

/// The only sales screen: one mileage sign with the roads that are waiting, one price, one button.
struct PayScreen: View {
    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isBusy = false
    @State private var message: String?
    @State private var isReading = false

    private var price: String { model.purchases.map?.displayPrice ?? "" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text("Open the whole map").font(.road(44)).minimumScaleFactor(0.7).lineLimit(2)
                    Spacer(minLength: 8)
                    CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() }
                }
                .padding(.bottom, 20)
                switch model.purchases.shelf {
                case .loading: ProgressView().tint(.ink).frame(maxWidth: .infinity, minHeight: 260)
                case .failed:
                    VStack(spacing: 14) {
                        Text("Prices come from the App Store, and it can’t be reached right now.").font(.road(18, .bold)).multilineTextAlignment(.center)
                        Button("Try again") { Task { await model.purchases.load() } }.buttonStyle(.road(.ink, .white))
                    }
                    .frame(maxWidth: .infinity, minHeight: 260)
                case .ready:
                    mileageSign
                    HStack(spacing: 150) { post; post }.frame(maxWidth: .infinity)
                    Button(action: buy) {
                        if isBusy { ProgressView().tint(.white) } else { Text("Open my whole map, \(price)") }
                    }
                    .buttonStyle(.road(.ink, .white, height: 60)).disabled(isBusy)
                }
                Text(promise).font(.road(17, .semibold)).fixedSize(horizontal: false, vertical: true).padding(.top, 16)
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
        switch model.list.gray.count {
        case 0: "Free always opens your latest 10 drives. Older ones stay saved."
        case 1: "Free always opens your latest 10 drives. Your older one stays saved."
        case let gray: "Free always opens your latest 10 drives. Your \(gray) older ones stay saved."
        }
    }

    /// Like the signs that tell how far the next towns are, with the person's own gray drives.
    private var mileageSign: some View {
        let gray = model.list.gray, shown = gray.prefix(gray.count == 4 ? 4 : 3)
        return VStack(alignment: .trailing, spacing: -5) {
            Text(gray.isEmpty ? "Paid once" : gray.count == 1 ? "1 older drive" : "\(gray.count) older drives").font(.road(16)).foregroundStyle(.white)
                .padding(.horizontal, 14).frame(height: 28)
                .overlay { UnevenRoundedRectangle(topLeadingRadius: 7, topTrailingRadius: 7).strokeBorder(.white, lineWidth: 2.5) }
                .padding(.horizontal, 4).padding(.top, 4).padding(.bottom, 3)
                .background(Color.signGreen, in: UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10))
                .padding(.trailing, 18)
            Sign(color: .signGreen) {
                VStack(alignment: .leading, spacing: 0) {
                    if gray.isEmpty {
                        Text("Every road you drive, however old").font(.road(23, .bold))
                    } else {
                        VStack(spacing: 7) {
                            ForEach(shown) { drive in
                                HStack(spacing: 12) {
                                    Text(drive.name).frame(maxWidth: .infinity, alignment: .leading)
                                    Text(model.preferences.distance.number(drive.meters)).monospacedDigit().layoutPriority(1)
                                }
                                .lineLimit(1).minimumScaleFactor(0.7)
                            }
                            if gray.count > shown.count {
                                Text("and \(gray.count - shown.count) more").font(.road(17, .bold)).frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .font(.road(23, .bold))
                    }
                    Color.white.frame(height: 3).padding(.top, 14).padding(.bottom, 10)
                    Text("\(price) once").font(.road(46)).lineLimit(1).minimumScaleFactor(0.6)
                    Text("Yours for good. Nothing renews.").font(.road(17, .bold))
                }
                .padding(.horizontal, 13).padding(.vertical, 13)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var post: some View { Color.signGray.frame(width: 12, height: 40) }

    private func buy() {
        guard let map = model.purchases.map else { return }
        isBusy = true
        Task {
            let outcome = await model.purchases.buy(map)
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
