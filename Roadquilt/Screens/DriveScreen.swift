import SwiftUI

/// One old drive.
struct DriveScreen: View {
    private enum Sheet: Identifiable {
        case share, rename
        var id: Self { self }
    }

    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    var id: UUID
    @State private var sheet: Sheet?
    @State private var isDeleting = false

    var body: some View {
        if let drive = model.drive(id) {
            MapAndSigns(map: .init(lines: [drive.mapLine])) {
                NameSign(name: drive.name)
                NumberSign(rows: drive.rows(model.preferences.distance)).padding(.top, 8)
                Text(drive.day).note(.quiet).padding(.vertical, 20)
                HStack(spacing: 10) {
                    Button("Share") { sheet = .share }.buttonStyle(.road)
                    square("pencil", "Rename") { sheet = .rename }
                    square("trash", "Delete") { isDeleting = true }
                }
            }
            .overlay(alignment: .topLeading) { CornerButton(symbol: "chevron.backward", name: "Back") { dismiss() }.padding(18).belowWindowButtons() }
            .sheet(item: $sheet) { if $0 == .share { ShareScreen(drive: drive) } else { RenameSheet(drive: drive) } }
            .alert("Delete this drive?", isPresented: $isDeleting) {
                Button("Delete", role: .destructive) {
                    dismiss()
                    model.delete(id)
                }
                Button("Keep it", role: .cancel) {}
            } message: { Text("It can’t be brought back.") }
        }
    }

    private func square(_ symbol: String, _ name: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20, weight: .semibold)).foregroundStyle(Color.ink)
                .frame(width: 58, height: 58).background(Color.paper, in: .rect(cornerRadius: 14))
        }
        .accessibilityLabel(name)
    }
}

/// What a finished drive looks like, before the first real one.
struct ExampleScreen: View {
    @Environment(Model.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isSharing = false

    var body: some View {
        let drive = ExampleDrive.drive
        MapAndSigns(map: .init(lines: [drive.mapLine])) {
            NameSign(name: drive.name)
            NumberSign(rows: drive.rows(model.preferences.distance)).padding(.top, 8)
            Text("This is an example. Your own drives will show here.").note(.quiet).padding(.vertical, 20)
            Button("Share") { isSharing = true }.buttonStyle(.road)
        }
        .overlay(alignment: .topLeading) { CornerButton(symbol: "chevron.backward", name: "Back") { dismiss() }.padding(18).belowWindowButtons() }
        .sheet(isPresented: $isSharing) { ShareScreen(drive: drive) }
    }
}
