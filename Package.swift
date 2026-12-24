// swift-tools-version: 5.9
// Only for testing the rules in Core/ without a Mac: `swift test`. The app itself is made from project.yml.
import PackageDescription

let package = Package(
    name: "DriveCore",
    targets: [
        .target(name: "DriveCore", path: "Core"),
        .testTarget(name: "CoreTests", dependencies: ["DriveCore"], path: "Tests/CoreTests"),
    ]
)
