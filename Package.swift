// swift-tools-version: 6.0
// In the root, not in swift/, because SwiftPM reads only a root manifest from a git URL. `swift build` in swift/ finds it.
import PackageDescription

let package = Package(
    name: "OpenstyleDesignSystem",
    platforms: [.macOS(.v15)],
    products: [.library(name: "OpenstyleDesignSystem", targets: ["OpenstyleDesignSystem"])],
    targets: [
        .target(name: "OpenstyleDesignSystem", path: "swift/Sources/OpenstyleDesignSystem", resources: [.copy("Resources/Fonts")]),
        .testTarget(name: "OpenstyleDesignSystemTests", dependencies: ["OpenstyleDesignSystem"], path: "swift/Tests/OpenstyleDesignSystemTests"),
    ]
)
