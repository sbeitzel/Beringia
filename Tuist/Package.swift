// swift-tools-version: 6.0
// Swift package dependencies, resolved by `tuist install`.
// When adding one, also update SwiftPMAcknowledgements.
import PackageDescription

let package = Package(
    name: "Beringia",
    dependencies: [
        .package(url: "https://github.com/sbeitzel/FontPicker.git", revision: "c3d15a549a9436b406466cfa552540db95888ffe"),
        .package(url: "https://github.com/wzxhahaha/Sdifft", from: "2.0.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.2"),
        .package(url: "https://github.com/SVGKit/SVGKit", from: "3.0.0"),
        .package(url: "https://github.com/dagronf/DSFSparkline", from: "4.0.0"),
    ]
)
