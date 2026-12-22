// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Screenshot",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "Screenshot"),
        .testTarget(name: "ScreenshotTests", dependencies: ["Screenshot"])
    ]
)
