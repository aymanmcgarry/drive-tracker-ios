import StoreKit
import SwiftUI

struct SettingsScreen: View {
    private enum Sheet: Identifiable {
        case paywall, sign, posters, lockScreen, car, privacy
        var id: Self { self }
    }

    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var sheet: Sheet?
    @State private var isDeleting = false
    @State private var isManaging = false
    @State private var message: String?
    @State private var export: URL?

    var body: some View {
        @Bindable var preferences = model.preferences
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Settings").font(.road(42)).minimumScaleFactor(0.7).lineLimit(1)
                    Spacer()
                    CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() }
                }
                Button { if hasPlan { isManaging = true } else { sheet = .paywall } } label: {
                    Sign(color: .signGreen) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("All Roads").font(.road(27))
                                Text(planNote).font(.road(16.5, .bold))
                            }
                            Spacer()
                            Image(systemName: "chevron.forward").font(.system(size: 19, weight: .heavy))
                        }
                        .padding(.horizontal, 10).padding(.vertical, 9)
                    }
                }
                .buttonStyle(.plain).padding(.top, 14).padding(.bottom, 8)

                Group {
                    if hasPlan { tapRow("Manage plan") { isManaging = true } }
                    tapRow("Your road sign") { sheet = .sign }
                    tapRow("Road posters") { sheet = .posters }
                    row("Distance") {
                        Menu {
                            Picker("Distance", selection: $preferences.distance) {
                                Text("Miles").tag(Distance.miles)
                                Text("Kilometers").tag(Distance.kilometers)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(preferences.distance == .miles ? "Miles" : "Kilometers").font(.road(16, .semibold))
                                Image(systemName: "chevron.up.chevron.down").font(.system(size: 12, weight: .bold))
                            }
                            .foregroundStyle(Color.quiet)
                        }
                    }
                    row("Hide start and stop when sharing") { Toggle("Hide start and stop when sharing", isOn: $preferences.hidesEnds).labelsHidden().tint(.signGreen) }
                    tapRow("Add the Lock Screen button") { sheet = .lockScreen }
                    tapRow("Start with your car") { sheet = .car }
                    if let export {
                        ShareLink(item: export) { rowBody("Export all drives, free") { chevron } }.buttonStyle(.plain)
                    }
                    tapRow("Restore purchase") {
                        Task { message = await model.purchases.restore() ? say("Your plan is running. Your older drives are open.") : say("No running plan was found for this Apple Account.") }
                    }
                    tapRow("Send feedback") { openURL(AppInfo.feedbackURL) { if !$0 { openURL(AppInfo.helpURL) } } }
                    tapRow("Help and contact") { openURL(AppInfo.helpURL) }
                    tapRow("Privacy and terms") { sheet = .privacy }
                    Button { isDeleting = true } label: { Text("Delete everything").font(.road(18, .bold)).foregroundStyle(Color(red: 0.77, green: 0.13, blue: 0.06)).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading) }
                }
                .padding(.horizontal, 6)
                Text("Your drives are stored on this iPhone. We can’t see them.").note(.quiet).padding(.top, 18)
            }
            .padding(.horizontal, 18).padding(.top, 20).padding(.bottom, 16).belowWindowButtons()
        }
        .foregroundStyle(Color.ink)
        .background(.white)
        .sheetLook(.white)
        .presentationSizing(.page)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .paywall: PayScreen()
            case .sign: SignScreen()
            case .posters: PostersScreen()
            case .lockScreen: LockScreenTip()
            case .car: CarTip()
            case .privacy: PrivacyScreen()
            }
        }
        .manageSubscriptionsSheet(isPresented: $isManaging, subscriptionGroupID: model.purchases.group)
        .alert(message ?? "", isPresented: .init(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} }
        .alert("Delete every drive?", isPresented: $isDeleting) {
            Button("Delete everything", role: .destructive) {
                model.deleteEverything()
                dismiss()
            }
            Button("Keep them", role: .cancel) {}
        } message: { Text(hasPlan ? "Your drives and the map can’t be brought back. This doesn’t cancel your plan. Do that under Manage plan." : "Your drives and the map can’t be brought back.") }
        .task(id: model.drives) { writeExport() }
    }

    private var planNote: String {
        // Paid by the month, so in the calendar those months are from.
        func day(_ date: Date) -> String {
            var style = Date.FormatStyle.dateTime.month(.wide).day()
            style.calendar = Month.calendar()
            return date.formatted(style)
        }
        return switch model.purchases.plan {
        case .renews(let date): say("Renews \(day(date))")
        case .open(let date): say("Open until \(day(date))")
        case .paymentFailed: say("Your payment didn’t go through. Tap to fix it.")
        case .none, .ended: say("Free opens your latest 10 drives")
        }
    }

    private var hasPlan: Bool {
        switch model.purchases.plan {
        case .none, .ended: false
        default: true
        }
    }

    private func writeExport() {
        export = nil
        guard !model.drives.isEmpty else { return }
        let url = URL.temporaryDirectory.appending(path: "Roadquilt drives.gpx")
        guard (try? GPX.file(model.list.drives).write(to: url, atomically: true, encoding: .utf8)) != nil else { return }
        export = url
    }

    private var chevron: some View { Image(systemName: "chevron.forward").font(.system(size: 14, weight: .bold)) }

    private func rowBody(_ name: LocalizedStringKey, @ViewBuilder _ end: () -> some View) -> some View {
        HStack {
            Text(name).font(.road(18, .bold)).multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            end()
        }
        .padding(.vertical, 7).frame(minHeight: 55).contentShape(.rect)
        .overlay(alignment: .bottom) { Color.ink.opacity(0.15).frame(height: 1) }
    }

    private func row(_ name: LocalizedStringKey, @ViewBuilder _ end: () -> some View) -> some View { rowBody(name, end) }

    private func tapRow(_ name: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) { rowBody(name) { chevron } }.buttonStyle(.plain)
    }
}

/// Apple doesn't let an app add its own Lock Screen button, so this says how.
struct LockScreenTip: View {
    var body: some View {
        StepsScreen(title: "Start from the Lock Screen", intro: "Add the button once. After that, one press starts a drive.", steps: [
            "Lock your iPhone, then touch and hold the Lock Screen.",
            "Tap Customize, then Lock Screen.",
            "Tap the minus on the flashlight or camera button.",
            "Tap the plus, search for Roadquilt and pick Start a drive.",
        ])
    }
}

/// Apple's Shortcuts app can press the button when the phone meets the car. This way the app never needs to know where the phone is all day.
struct CarTip: View {
    var body: some View {
        StepsScreen(title: "Start with your car", intro: "Your iPhone can start a drive when it connects to your car.", steps: [
            "Open the Shortcuts app and tap Automation.",
            "Tap the plus, then pick CarPlay, or Bluetooth and your car.",
            "Pick Run Immediately, then add Start a drive from Roadquilt.",
            "Make a second one for when your car disconnects, with End drive.",
        ], note: "If your iPhone is locked, it can ask you to unlock it first. Do that before you drive off.")
    }
}

/// Numbered steps for something the person sets up outside the app.
struct StepsScreen: View {
    @Environment(\.dismiss) private var dismiss
    var title: LocalizedStringKey
    var intro: LocalizedStringKey
    var steps: [LocalizedStringKey]
    var note: LocalizedStringKey?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text(title).font(.road(38)).minimumScaleFactor(0.7)
                    Spacer(minLength: 8)
                    CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() }
                }
                Text(intro).font(.road(18, .semibold)).padding(.top, 8).padding(.bottom, 26)
                ForEach(steps.indices, id: \.self) { index in
                    HStack(alignment: .top, spacing: 14) {
                        Sign(color: .signGreen, radius: 10, line: 2) { Text("\(index + 1)").font(.road(20)).frame(width: 24, height: 24) }
                        Text(steps[index]).font(.road(19, .bold)).padding(.top, 8).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.bottom, 18).accessibilityElement(children: .combine)
                }
                if let note { Text(note).font(.road(16.5, .semibold)).foregroundStyle(Color.quiet).padding(.bottom, 8) }
                Button("Got it") { dismiss() }.buttonStyle(.road).padding(.top, 10)
            }
            .padding(.horizontal, 18).padding(.vertical, 24).belowWindowButtons()
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Color.ink)
        .sheetLook(.white)
    }
}

struct PrivacyScreen: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Privacy").font(.road(38))
                    Spacer()
                    CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() }
                }
                Text("Your drives stay on this iPhone, and in your iPhone backup if you make one. We have no server and no account, and we never see where you go.")
                Text("Location is used only while you record a drive.")
                Text("To draw the map and suggest a name, the iPhone asks Apple for map pictures and for the towns at the start, the farthest point and the end of a drive. If you open Your road sign, it asks for the towns of the farthest places you drove to. Apple’s privacy policy covers that.")
                Text("Payments are handled by Apple. We don’t see your name or your card.")
                Text("There are no ads and no trackers.")
                Text("All Roads is a monthly plan. It renews until you cancel, which you can do any time under Manage plan in Settings. When it ends, older drives turn gray again. They are never deleted, and you can still export them.")
                VStack(alignment: .leading, spacing: 0) {
                    Link("Full privacy policy", destination: AppInfo.privacyURL).frame(minHeight: 44)
                    Link("Terms of use", destination: AppInfo.termsURL).frame(minHeight: 44)
                }
                .font(.road(18)).foregroundStyle(Color.signBlue)
                Text("The example drive on the first screen is made up. Its road data is © OpenStreetMap contributors. Letters: Overpass, SIL Open Font License.").font(.road(15, .semibold)).foregroundStyle(Color.quiet)
            }
            .font(.road(18, .semibold)).lineSpacing(3)
            .padding(.horizontal, 24).padding(.vertical, 24).belowWindowButtons()
        }
        .foregroundStyle(Color.ink)
        .sheetLook(.white)
        .presentationSizing(.page)
    }
}
