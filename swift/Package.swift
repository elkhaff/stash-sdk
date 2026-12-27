// swift-tools-version:5.9
import PackageDescription

// stashcc — Swift client for stash.cc.cd / client Swift untuk stash.cc.cd.
// No dependencies: Foundation URLSession + CryptoKit only.
// Tanpa dependency: hanya Foundation URLSession + CryptoKit.
let package = Package(
    name: "stashcc",
    platforms: [
        .macOS(.v12),
        .iOS(.v15),
    ],
    products: [
        .library(name: "Stashcc", targets: ["Stashcc"])
    ],
    targets: [
        .target(name: "Stashcc"),
        .executableTarget(name: "Smoke", dependencies: ["Stashcc"], path: "Smoke")
    ]
)
