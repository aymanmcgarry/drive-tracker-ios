import StoreKit
import SwiftUI

/// Right after a drive, whether the person ended it or the app did.
struct SavedScreen: View {
    @Environment(Model.self) private var model
    @Environment(\.requestReview) private var askForRating
    var drive: Drive
    var by: SavedBy
    @State private var isSharing = false
    @State private var isRenaming = false

    var body: some View {
        let distance = model.preferences.distance
        MapAndSigns(map: .init(lines: [drive.mapLine])) {
            if by == .you {
                Button { isRenaming = true } label: { NameSign(name: drive.name) }
                    .buttonStyle(.plain).accessibilityHint("Renames this drive")
                NumberSign(rows: drive.rows(distance)).padding(.top, 8)
                HStack {
                    Text(drive.day).note(.quiet)
                    Spacer()
                    Button("Rename") { isRenaming = true }.font(.road(17, .bold)).foregroundStyle(Color.signBlue).frame(minHeight: 44).padding(.trailing, 6)
                }
                .padding(.vertical, 6)
                Button("Share this drive") { isSharing = true }.buttonStyle(.road)
                Button("Done", action: done).buttonStyle(.road(.white, .ink, height: 48)).padding(.top, 4)
            } else {
                NameSign(name: say("Saved for you"), note: drive.savedNote(by))
                NumberSign(rows: drive.rows(distance, withSpeed: false)).padding(.top, 8)
                Text(by == .parked ? "The time you sat still is not counted." : "The app was closed, or the phone or its location was turned off.").note().padding(.vertical, 22)
                HStack(spacing: 10) {
                    Button("Looks right") { model.approveSaved() }.buttonStyle(.road)
                    if model.canKeepGoing { Button("Keep going") { model.keepGoing() }.buttonStyle(.road(.paper, .ink)) }
                }
            }
        }
        .sheet(isPresented: $isSharing) { ShareScreen(drive: drive) }
        .sheet(isPresented: $isRenaming) { RenameSheet(drive: drive) }
    }

    /// Apple's own rating question, after a drive that went well and never early on. Apple decides whether it really shows.
    private func done() {
        guard model.isRatingMoment else { return model.approveSaved() }
        // Never together with the price screen.
        askForRating()
        model.closeSaved()
    }
}

struct RenameSheet: View {
    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    var drive: Drive
    @State private var name = ""
    @State private var picked: TextSelection?
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button("Cancel") { dismiss() }.foregroundStyle(Color.quiet)
                Spacer()
                Text("Name this drive").font(.road(20))
                Spacer()
                Button("Save", action: save).foregroundStyle(Color.signBlue).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .font(.road(18, .bold)).frame(minHeight: 44).padding(.horizontal, 6)
            Sign(color: .signBrown, radius: 16) {
                TextField("", text: $name, selection: $picked, prompt: Text("Name").foregroundStyle(.white.opacity(0.6)))
                    .font(.road(27)).tint(.white).focused($isTyping).submitLabel(.done).onSubmit(save)
                    .padding(.horizontal, 10).padding(.vertical, 12)
                    .accessibilityLabel("Drive name")
            }
            .padding(.top, 12)
            if !drive.needsName, drive.hasOwnName != true { Text("Suggested from the places you passed.").font(.road(16, .semibold)).foregroundStyle(Color.quiet).padding(.horizontal, 6).padding(.top, 10) }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 18).padding(.top, 16)
        .onAppear {
            name = drive.name
            isTyping = true
        }
        // A busy iPhone can miss that while the sheet is still sliding up, and then the keyboard stays away.
        .task {
            for _ in 1...5 {
                try? await Task.sleep(for: .milliseconds(400))
                if isTyping || Task.isCancelled { return }
                isTyping = true
            }
        }
        // The whole name is picked, so typing replaces the suggestion.
        .onChange(of: isTyping) { if isTyping { picked = TextSelection(range: name.startIndex..<name.endIndex) } }
        .presentationDetents([.height(210)])
        .sheetLook(.white)
        .presentationCornerRadius(26)
    }

    private func save() {
        model.rename(drive.id, to: name)
        dismiss()
    }
}
