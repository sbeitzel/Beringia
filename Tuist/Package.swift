// swift-tools-version: 6.0
// Swift package dependencies, resolved by `tuist install`.
// When adding one, also update SwiftPMAcknowledgements.
import PackageDescription

#if TUIST
    import struct ProjectDescription.PackageSettings

    let packageSettings = PackageSettings(
        // Packages are linked statically unless listed here. The app, the share extension and
        // CoreTootin all log, and must share one copy of the logging system: bootstrapping it
        // only affects the copy it's called on.
        productTypes: [
            "Logging": .framework,
            "LoggingOSLog": .framework,
        ]
    )
#endif

let package = Package(
    name: "Mastonaut",
    dependencies: [
        .package(url: "https://github.com/chrisaljoudi/swift-log-oslog.git", revision: "1b2cb12c3ec2cdc171e1673a488dec1d40a69158"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.0.0"),
        .package(url: "https://github.com/sbeitzel/FontPicker.git", revision: "c3d15a549a9436b406466cfa552540db95888ffe"),
        .package(url: "https://github.com/wzxhahaha/Sdifft", from: "2.0.0"),
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.2"),
        .package(url: "https://github.com/daltoniam/Starscream.git", from: "3.1.0"),
        .package(url: "https://github.com/SVGKit/SVGKit", from: "3.0.0"),
        .package(url: "https://github.com/dagronf/DSFSparkline", from: "4.0.0"),
    ]
)
