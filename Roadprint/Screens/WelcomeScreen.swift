import SwiftUI

struct WelcomeScreen: View {
    @Environment(Model.self) private var model

    var body: some View {
        MapAndSigns(map: .init(lines: [ExampleDrive.line], canMove: false), lap: 64) {
            Sign(color: .signGreen) {
                Text("Everywhere\nyou have\ndriven").font(.road(46)).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.top, 16).padding(.bottom, 34)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "arrow.up.right").font(.system(size: 38, weight: .bold)).padding(12).accessibilityHidden(true)
                    }
            }
            Text("Your last 10 drives are free. No account.").note().padding(.top, 18).padding(.bottom, 16)
            Button("Start a drive") { model.recorder.start() }.buttonStyle(.road)
        }
    }
}

/// Shown when the phone won't tell the app where it is.
struct LocationScreen: View {
    @Environment(Model.self) private var model
    @Environment(\.openURL) private var openURL
    var problem: Recorder.Problem

    var body: some View {
        MapAndSigns(map: .init(lines: [ExampleDrive.line], canMove: false), lap: 64) {
            Sign(color: .signBrown) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(problem == .off ? "Location\nis off" : "Location is\nnot exact").font(.road(42)).minimumScaleFactor(0.7)
                    Text("We need it to draw your drive.").font(.road(17, .semibold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14).padding(.vertical, 16)
            }
            Text(problem == .off ? "Turn it on in Settings, under Location." : "In Settings, under Location, turn on Precise Location.")
                .note().padding(.top, 18).padding(.bottom, 22)
            Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }.buttonStyle(.road)
            Button("Look around first") {
                model.preferences.lookedAround = true
                model.recorder.problem = nil
            }
            .buttonStyle(.road(.white, .ink)).padding(.top, 6)
        }
    }
}
