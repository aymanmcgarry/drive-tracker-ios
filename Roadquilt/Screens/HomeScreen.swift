import StoreKit
import SwiftUI

/// The map of every drive, with the list underneath.
struct HomeScreen: View {
    enum Sheet: Identifiable {
        case drive(UUID), example, paywall, sign, posters, settings, lockScreen

        var id: String {
            switch self {
            case .drive(let id): id.uuidString
            case .example: "example"
            case .paywall: "paywall"
            case .sign: "sign"
            case .posters: "posters"
            case .settings: "settings"
            case .lockScreen: "lockScreen"
            }
        }
    }

    @Environment(Model.self) private var model
    @State private var sheet: Sheet?
    @State private var isManaging = false
    /// The drive to delete, while the app asks if that is right.
    @State private var deleting: UUID?
    /// The drive that was opened last, until its screen is closed.
    @State private var opened: UUID?
    /// Lines are worked out only when the drives change.
    @State private var lines: [RoadMap.Line] = []

    /// Where everything else is, with a word under each picture.
    private var menu: some View {
        VStack(spacing: 0) {
            menuButton(symbol: "slider.horizontal.3", "Settings", name: "Settings") { sheet = .settings }
            Color.paper.frame(height: 1)
            menuButton(symbol: "signpost.right.fill", "Road sign", name: "Your road sign") { sheet = .sign }
            Color.paper.frame(height: 1)
            menuButton(symbol: "photo.artframe", "Posters", name: "Road posters") { sheet = .posters }
        }
        .fixedSize() // as wide as the longest word
        .background(.white, in: .rect(cornerRadius: 12))
        .shadow(color: .black.opacity(0.14), radius: 6, y: 3)
        .dynamicTypeSize(...DynamicTypeSize.xLarge) // any larger, and it would push the sign beside it away
    }

    private func menuButton(symbol: String, _ word: LocalizedStringKey, name: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: symbol).font(.system(size: 17, weight: .bold)).frame(height: 20)
                Text(word).font(.road(12, .bold)).lineLimit(1)
            }
            .padding(.horizontal, 7).frame(minWidth: 56, maxWidth: .infinity, minHeight: 48).contentShape(.rect)
        }
        .buttonStyle(.plain).foregroundStyle(Color.ink)
        .accessibilityLabel(name)
    }

    var body: some View {
        let list = model.list, distance = model.preferences.distance
        VStack(spacing: 0) {
            RoadMap(lines: lines.isEmpty && list.drives.isEmpty ? [ExampleDrive.line] : lines, isThick: list.drives.count < 2) { if list.drives.isEmpty { sheet = .example } else { open($0) } }
                .frame(minHeight: 180, maxHeight: .infinity)
                .ignoresSafeArea(edges: [.top, .horizontal]) // the clock of an iPhone Duo is at the side
                .overlay(alignment: .top) {
                    HStack(alignment: .top) {
                        Sign(color: .signGreen, radius: 15) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("\(distance.number(list.meters)) \(distance.word)").font(.road(28))
                                Text(list.drives.count == 1 ? "1 drive" : "\(list.drives.count) drives").font(.road(17, .bold))
                            }
                            .lineLimit(1).minimumScaleFactor(0.7).padding(.leading, 6).padding(.trailing, 26).padding(.vertical, 3)
                        }
                        .accessibilityElement(children: .combine).accessibilityIdentifier("total")
                        Spacer(minLength: 8)
                        menu.padding(.top, 4)
                    }
                    .padding(.horizontal, 18).padding(.top, 8).belowWindowButtons()
                }
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(spacing: 7) {
                        cards(list)
                        ForEach(list.drives) { drive in
                            DriveRow(drive: drive, isGray: list.isGray(drive), distance: distance) { open(drive.id) }
                                // Also for gray drives. Nobody should have to pay to get rid of an old one.
                                .contentShape(.contextMenuPreview, .rect(cornerRadius: 13))
                                .contextMenu { Button(role: .destructive) { deleting = drive.id } label: { Label("Delete", systemImage: "trash") } }
                        }
                        if list.drives.isEmpty {
                            DriveRow(drive: ExampleDrive.drive, isGray: false, distance: distance) { sheet = .example }
                            Text("This is an example. Your own drives will show here.").note(.quiet).multilineTextAlignment(.center).padding(.vertical, 12)
                        }
                    }
                    .padding(.top, 8).padding(.bottom, 4)
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: list.drives.isEmpty ? 150 : 222)
                Button("Start a drive") { model.recorder.start() }.buttonStyle(.road).padding(.top, 8).padding(.bottom, 12)
            }
            .padding(.horizontal, 18)
            .background(.white)
            .layoutPriority(1)
        }
        .foregroundStyle(Color.ink)
        .background(.white)
        .sheet(item: $sheet, onDismiss: closed) { sheet in
            switch sheet {
            case .drive(let id): DriveScreen(id: id)
            case .example: ExampleScreen()
            case .paywall: PayScreen()
            case .sign: SignScreen()
            case .posters: PostersScreen()
            case .settings: SettingsScreen()
            case .lockScreen: LockScreenTip()
            }
        }
        .alert("Delete this drive?", isPresented: .init(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { id in
            Button("Delete", role: .destructive) { model.delete(id) }
            Button("Keep it", role: .cancel) {}
        } message: { _ in Text("It can’t be brought back.") }
        .manageSubscriptionsSheet(isPresented: $isManaging, subscriptionGroupID: model.purchases.group)
        .onAppear {
            draw()
            guard model.priceIsDue else { return }
            model.priceIsDue = false
            sheet = .paywall
        }
        .onChange(of: list) { draw() }
    }

    /// At most one card, the most useful one.
    @ViewBuilder
    private func cards(_ list: DriveList) -> some View {
        if model.justPaid {
            card(list.drives.isEmpty ? say("Your plan is running.") : say("All \(list.drives.count) drives are open"), symbol: "checkmark") { model.closePaidNote() }
        } else if model.purchases.plan == .paymentFailed(stillOpen: false) {
            card(say("Your payment didn’t go through, so older drives are gray. Tap to fix it."), symbol: "creditcard") { isManaging = true }
        } else if model.planJustEnded {
            card(list.gray.isEmpty ? say("Your plan ended. All your drives are still saved.") : say("Your plan ended. Older drives are gray again, and still saved."), symbol: "road.lanes") {
                model.preferences.hadPlan = false
                if !list.gray.isEmpty { sheet = .paywall }
            }
        } else if let newest = list.gray.first, newest.id.uuidString != model.preferences.knownGray {
            card(list.gray.count == 1 ? say("\(newest.name) turned gray. It’s saved, but free opens your latest\u{a0}10.") : say("\(list.gray.count) older drives are gray. They’re saved, but free opens your latest 10."), symbol: "road.lanes") {
                model.preferences.knownGray = newest.id.uuidString
                sheet = .paywall
            }
        } else if !list.drives.isEmpty, !model.preferences.closedLockScreenTip {
            card(say("Start with one press. Add the Lock Screen button."), symbol: "lock.fill") {
                model.preferences.closedLockScreenTip = true
                sheet = .lockScreen
            }
        }
    }

    private func card(_ text: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 20, weight: .bold)).frame(width: 30)
                Text(text).font(.road(16.5, .bold)).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: symbol == "checkmark" ? "xmark" : "chevron.forward").font(.system(size: 14, weight: .bold))
            }
            .padding(.horizontal, 14).padding(.vertical, 12).frame(minHeight: 60)
            .background(Color.signYellow, in: .rect(cornerRadius: 13))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("card")
    }

    private func open(_ id: UUID) {
        guard let drive = model.drive(id) else { return }
        guard model.list.isGray(drive) else { return show(id) }
        // Someone whose payment failed has a plan already. Buying a second time wouldn't help.
        if model.purchases.plan == .paymentFailed(stillOpen: false) { isManaging = true } else { sheet = .paywall }
    }

    private func show(_ id: UUID) {
        opened = id
        sheet = .drive(id)
    }

    private func closed() {
        guard let id = opened else { return }
        opened = nil
        if model.isPriceMoment(after: id) { sheet = .paywall }
    }

    private func draw() {
        let list = model.list
        // The whole map is seen from far away, so small bends can go.
        lines = list.drives.map { .init(id: $0.id, path: Path.simplify($0.path, tolerance: 12), isGray: list.isGray($0)) }
    }
}

struct DriveRow: View {
    var drive: Drive
    var isGray: Bool
    var distance: Distance
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Sign(color: isGray ? .signGray : drive.signColor, radius: 13, line: 2.5) {
                HStack(spacing: 10) {
                    Text(drive.name).frame(maxWidth: .infinity, alignment: .leading)
                    if isGray { Image(systemName: "lock.fill").font(.system(size: 14, weight: .bold)) }
                    Text("\(distance.number(drive.meters)) \(distance.short)").monospacedDigit().layoutPriority(1)
                }
                .font(.road(20)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 9).frame(minHeight: 46)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(isGray ? "Saved. Opens with your older drives" : "Opens this drive")
    }
}
