import SwiftUI

struct SettingsScreen: View {
    private enum Sheet: Identifiable {
        case paywall, lockScreen, privacy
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
                Button { if !model.purchases.isPaid { sheet = .paywall } else if model.purchases.plan == .yearly { isManaging = true } } label: {
                    Sign(color: .signGreen) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Whole map").font(.road(27))
                                Text(planNote).font(.road(16.5, .bold))
                            }
                            Spacer()
                            if model.purchases.plan != .once { Image(systemName: "chevron.right").font(.system(size: 19, weight: .heavy)) }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 9)
                    }
                }
                .buttonStyle(.plain).padding(.top, 14).padding(.bottom, 8)

                Group {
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
                    if let export {
                        ShareLink(item: export) { rowBody("Export all drives, free") { chevron } }.buttonStyle(.plain)
                    }
                    tapRow("Restore purchase") {
                        Task { message = await model.purchases.restore() ? "Your whole map is open." : "No purchase was found for this Apple Account." }
                    }
                    if let email = AppInfo.supportEmail { tapRow("Help and contact") { openURL(URL(string: "mailto:\(email)")!) } }
                    tapRow("Privacy and terms") { sheet = .privacy }
                    Button { isDeleting = true } label: { Text("Delete everything").font(.road(18, .bold)).foregroundStyle(Color(red: 0.77, green: 0.13, blue: 0.06)).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading) }
                }
                .padding(.horizontal, 6)
                Text("Your drives are stored on this iPhone. We can’t see them.").note(.quiet).padding(.top, 18)
            }
            .padding(.horizontal, 18).padding(.top, 20).padding(.bottom, 16)
        }
        .foregroundStyle(Color.ink)
        .background(.white)
        .presentationBackground(.white)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .paywall: PayScreen()
            case .lockScreen: LockScreenTip()
            case .privacy: PrivacyScreen()
            }
        }
        .manageSubscriptionsSheet(isPresented: $isManaging)
        .alert(message ?? "", isPresented: .init(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("OK") {} }
        .alert("Delete every drive?", isPresented: $isDeleting) {
            Button("Delete everything", role: .destructive) {
                model.deleteEverything()
                dismiss()
            }
            Button("Keep them", role: .cancel) {}
        } message: { Text("Your drives and the map can’t be brought back. A purchase stays yours.") }
        .task(id: model.drives) { writeExport() }
    }

    private var planNote: String {
        switch model.purchases.plan {
        case .once: "Open for good. Thank you."
        case .yearly: "Open. Tap to manage your yearly plan."
        case nil: "Free opens your latest 10 drives"
        }
    }

    private func writeExport() {
        export = nil
        guard !model.drives.isEmpty else { return }
        let url = URL.temporaryDirectory.appending(path: "Roadprint drives.gpx")
        guard (try? GPX.file(model.list.drives).write(to: url, atomically: true, encoding: .utf8)) != nil else { return }
        export = url
    }

    private var chevron: some View { Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)) }

    private func rowBody(_ name: LocalizedStringKey, @ViewBuilder _ end: () -> some View) -> some View {
        HStack {
            Text(name).font(.road(18, .bold)).multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            end()
        }
        .frame(minHeight: 55).contentShape(.rect)
        .overlay(alignment: .bottom) { Color.ink.opacity(0.15).frame(height: 1) }
    }

    private func row(_ name: LocalizedStringKey, @ViewBuilder _ end: () -> some View) -> some View { rowBody(name, end) }

    private func tapRow(_ name: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) { rowBody(name) { chevron } }.buttonStyle(.plain)
    }
}

/// Apple doesn't let an app add its own Lock Screen button, so this says how.
struct LockScreenTip: View {
    @Environment(\.dismiss) private var dismiss
    private let steps: [LocalizedStringKey] = [
        "Lock your iPhone, then touch and hold the Lock Screen.",
        "Tap Customize, then Lock Screen.",
        "Tap the minus on the flashlight or camera button.",
        "Tap the plus, search for Roadprint and pick Start a drive.",
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text("Start from the Lock Screen").font(.road(38)).minimumScaleFactor(0.7)
                    Spacer(minLength: 8)
                    CornerButton(symbol: "xmark", name: "Close", color: .ink, ink: .signYellow) { dismiss() }
                }
                Text("Add the button once. After that, one press starts a drive.").font(.road(18, .semibold)).padding(.top, 8).padding(.bottom, 26)
                ForEach(steps.indices, id: \.self) { index in
                    HStack(alignment: .top, spacing: 14) {
                        Sign(color: .signGreen, radius: 10, line: 2) { Text("\(index + 1)").font(.road(20)).frame(width: 24, height: 24) }
                        Text(steps[index]).font(.road(19, .bold)).padding(.top, 8).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.bottom, 18).accessibilityElement(children: .combine)
                }
                Button("Got it") { dismiss() }.buttonStyle(.road).padding(.top, 10)
            }
            .padding(.horizontal, 18).padding(.vertical, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .foregroundStyle(Color.ink)
        .presentationBackground(.white)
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
                Text("To draw the map and suggest a name, the iPhone asks Apple for map pictures and for the towns at the start, the farthest point and the end of a drive. Apple’s privacy policy covers that.")
                Text("Purchases are handled by Apple. We don’t see your name or your card.")
                Text("There are no ads and no trackers.")
                Text("A yearly plan renews until you cancel it in your Apple Account, at least a day before it ends.")
                Link("Terms of use", destination: AppInfo.termsURL).font(.road(18)).foregroundStyle(Color.signBlue)
                Text("The example drive on the first screen is made up. Its road data is © OpenStreetMap contributors. Letters: Overpass, SIL Open Font License.").font(.road(15, .semibold)).foregroundStyle(Color.quiet)
            }
            .font(.road(18, .semibold)).lineSpacing(3)
            .padding(.horizontal, 24).padding(.vertical, 24)
        }
        .foregroundStyle(Color.ink)
        .presentationBackground(.white)
    }
}
