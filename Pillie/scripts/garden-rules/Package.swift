// swift-tools-version:5.10
// The garden's rules on Linux: the pure rule files and their tests, linked in from the app.
import PackageDescription

let package = Package(
    name: "GardenRules",
    targets: [
        .target(name: "Pillie"),
        .testTarget(name: "PillieTests", dependencies: ["Pillie"]),
        // The rule files again, linked in whole, so a release build times them without testability.
        .executableTarget(name: "GardenBench"),
    ]
)
