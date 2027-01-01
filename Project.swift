import ProjectDescription

// The project, app target and schemes are called Beringia, but the app's Swift module and the
// supporting targets keep the name Mastonaut: XIBs and tests refer to the module by name.

/// scripts/bump-version.sh and scripts/lib.sh find these two lines by name; keep their format.
/// Sparkle compares the build number, so it must go up with every release.
let versioning: SettingsDictionary = [
    "MARKETING_VERSION": "1.0.0",
    "CURRENT_PROJECT_VERSION": "1",
]

let deploymentTargets: DeploymentTargets = .macOS("27.0")

/// Compiled separately into the app and the extension, and excluded from CoreTootin.
let loggerExtension = "CoreTootin/Extensions/Logger+CurrentType.swift"

func bundleId(_ suffix: String) -> String {
    "$(MASTONAUT_BUNDLE_ID_BASE).\(suffix)"
}

/// Tuist sets these on every target, where they'd override userspecific.xcconfig (the signing
/// identity), name a color set we don't have, or change how the app has always been linked.
let defaultSettings: DefaultSettings = .recommended(excluding: [
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME",
    "CODE_SIGN_IDENTITY",
    "DEAD_CODE_STRIPPING",
])

let project = Project(
    name: "Beringia",
    options: .options(
        automaticSchemesOptions: .disabled,
        // Resources are looked up with Bundle(for:), so none of Tuist's generated code is needed.
        disableBundleAccessors: true,
        disableSynthesizedResourceAccessors: true
    ),
    settings: .settings(
        base: [
            "COMBINE_HIDPI_IMAGES": "YES",
            "SWIFT_VERSION": "5.0",
        ],
        // Holds the team ID and bundle ID base. Copy it from userspecific.template.xcconfig.
        configurations: [
            .debug(name: "Debug", xcconfig: "userspecific.xcconfig"),
            .release(name: "Release", xcconfig: "userspecific.xcconfig"),
        ],
        defaultSettings: defaultSettings
    ),
    targets: [
        .target(
            name: "Beringia",
            destinations: .macOS,
            product: .app,
            bundleId: bundleId("mac"),
            deploymentTargets: deploymentTargets,
            infoPlist: .file(path: "Mastonaut/Supporting Files/Info.plist"),
            sources: [
                "Mastonaut/**",
                .glob(.relativeToManifest(loggerExtension)),
                // Written by CoreTootin's build script, so it may not exist yet.
                .generated("CoreTootin/Supporting Files/BuildConfig.generated.swift"),
            ],
            resources: [
                .glob(
                    pattern: "Mastonaut/**",
                    excluding: [
                        "Mastonaut/Mocks/**",
                        "Mastonaut/Supporting Files/Info.plist",
                        "Mastonaut/Supporting Files/*.sh",
                        "Mastonaut/Supporting Files/*.entitlements",
                        "Mastonaut/**/*.h",
                        "Mastonaut/**/*.m",
                        "Mastonaut/**/*.swift",
                    ]
                ),
                "CoreTootin/Supporting Files/CoreAssets.xcassets",
            ],
            // A target dependency would put the help book in PlugIns, where Help Viewer can't find it.
            copyFiles: [
                .resources(name: "Copy Help Book", files: [.buildProduct(name: "MastonautHelp", codeSignOnCopy: true)]),
            ],
            headers: .headers(project: "Mastonaut/**"),
            entitlements: .file(path: "Mastonaut/Supporting Files/Mastonaut.entitlements"),
            scripts: [
                .pre(
                    script: """
                    echo "#define BUNDLE_VERSION \\"$MARKETING_VERSION\\"" > "$DERIVED_FILE_DIR/BundleVersions.h"
                    """,
                    name: "Generate Versions Header (Run Script)",
                    inputPaths: ["$(SRCROOT)/Mastonaut/Supporting Files/Info.plist"],
                    outputPaths: ["$(DERIVED_FILE_DIR)/BundleVersions.h"]
                ),
            ],
            dependencies: [
                .target(name: "CoreTootin"),
                .target(name: "MastodonKit"),
                .target(name: "PullRefreshableScrollView"),
                .target(name: "QuickToot"),
                .external(name: "FontPicker"),
                .external(name: "Logging"),
                .external(name: "LoggingOSLog"),
                .external(name: "Sdifft"),
                .external(name: "Sparkle"),
                .external(name: "Starscream"),
                .external(name: "SVGKit"),
                .sdk(name: "AVKit", type: .framework),
            ],
            settings: .settings(
                base: versioning.merging([
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "Beringia",
                    "ENABLE_HARDENED_RUNTIME": "YES",
                    "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.social-networking",
                    // SVGKit is a static library with Objective-C categories. Without this the linker
                    // drops them, and calling one raises "unrecognized selector".
                    "OTHER_LDFLAGS": ["$(inherited)", "-ObjC"],
                    "PRODUCT_MODULE_NAME": "Mastonaut",
                    "SPARKLE_FEED_URL": "https://www.coprosperitysphere.com/dist/Beringia/appcast.xml",
                    "SPARKLE_PUBLIC_KEY": "qP0HFrtN7OyOP8HvXGOcHr/YfFCqtX7kbU0CJgg3H5o=",
                    "SWIFT_OBJC_BRIDGING_HEADER": "Mastonaut/Supporting Files/Mastonaut-Bridging-Header.h",
                ]),
                debug: ["AUTH_URL_SCHEME": "beringia-auth-debug"],
                release: ["AUTH_URL_SCHEME": "beringia-auth"],
                defaultSettings: defaultSettings
            )
        ),
        .target(
            name: "QuickToot",
            destinations: .macOS,
            product: .appExtension,
            bundleId: bundleId("mac.QuickToot"),
            deploymentTargets: deploymentTargets,
            infoPlist: .file(path: "QuickToot/Info.plist"),
            sources: ["QuickToot/**", .glob(.relativeToManifest(loggerExtension))],
            resources: [
                "QuickToot/Base.lproj/**",
                "Mastonaut/Application/Beringia.icon",
            ],
            entitlements: .file(path: "QuickToot/QuickToot.entitlements"),
            dependencies: [
                .target(name: "CoreTootin"),
                .target(name: "MastodonKit"),
                .external(name: "Logging"),
                .external(name: "LoggingOSLog"),
            ],
            settings: .settings(
                base: versioning.merging([
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "Beringia",
                    "ENABLE_HARDENED_RUNTIME": "YES",
                ]),
                defaultSettings: defaultSettings
            )
        ),
        .target(
            name: "MastonautTests",
            destinations: .macOS,
            product: .unitTests,
            bundleId: bundleId("tests"),
            deploymentTargets: deploymentTargets,
            infoPlist: .file(path: "MastonautTests/Info.plist"),
            sources: ["MastonautTests/**"],
            resources: ["MastonautTests/Resources/**"],
            dependencies: [
                .target(name: "CoreTootin"),
                .target(name: "Beringia"),
            ]
        ),
        // Runs without the app, whose sandbox doesn't allow the local server that these tests need.
        .target(
            name: "StreamingTests",
            destinations: .macOS,
            product: .unitTests,
            bundleId: bundleId("streamingtests"),
            deploymentTargets: deploymentTargets,
            infoPlist: .default,
            sources: [
                "StreamingTests/**",
                "Mastonaut/Extensions/AnyObject+Helpers.swift",
                "Mastonaut/Networking/RemoteEventsCoordinator.swift",
                "Mastonaut/Networking/RemoteEventsListener.swift",
                "Mastonaut/Networking/StreamingSocket.swift",
            ],
            dependencies: [
                .target(name: "CoreTootin"),
                .target(name: "MastodonKit"),
            ]
        ),
        .target(
            name: "CoreTootin",
            destinations: .macOS,
            product: .framework,
            bundleId: bundleId("coretootin"),
            deploymentTargets: deploymentTargets,
            infoPlist: .file(path: "CoreTootin/Supporting Files/Info.plist"),
            sources: [
                .glob(
                    "CoreTootin/**",
                    excluding: [
                        .relativeToManifest(loggerExtension),
                        "CoreTootin/Supporting Files/BuildConfig.generated.swift",
                    ]
                ),
                .generated("CoreTootin/Supporting Files/BuildConfig.generated.swift"),
            ],
            resources: [
                .glob(
                    pattern: "CoreTootin/**",
                    excluding: [
                        "CoreTootin/Supporting Files/Info.plist",
                        "CoreTootin/Supporting Files/Mastonaut.xcdatamodeld/**",
                        "CoreTootin/**/*.h",
                        "CoreTootin/**/*.m",
                        "CoreTootin/**/*.swift",
                    ]
                ),
            ],
            headers: .headers(public: "CoreTootin/**"),
            scripts: [
                .pre(
                    script: """
                    "$PROJECT_DIR/Mastonaut/Supporting Files/BuildConfig.sh" \\
                    > "${PROJECT_DIR}/CoreTootin/Supporting Files/BuildConfig.generated.swift"
                    """,
                    name: "Apply Build Config (Run Script)",
                    outputPaths: ["${PROJECT_DIR}/CoreTootin/Supporting Files/BuildConfig.generated.swift"]
                ),
            ],
            dependencies: [
                .target(name: "MastodonKit"),
                .external(name: "DSFSparkline"),
                .external(name: "Logging"),
                .external(name: "LoggingOSLog"),
            ],
            coreDataModels: [
                .coreDataModel("CoreTootin/Supporting Files/Mastonaut.xcdatamodeld"),
            ]
        ),
        .target(
            name: "MastodonKit",
            destinations: .macOS,
            product: .framework,
            bundleId: bundleId("MastodonKit"),
            deploymentTargets: deploymentTargets,
            infoPlist: .default,
            sources: ["Dependencies/MastodonKit/Sources/MastodonKit/**"],
            resources: ["Dependencies/MastodonKit/Sources/MastodonKit/Supporting Files/**"]
        ),
        .target(
            name: "MastonautHelp",
            destinations: .macOS,
            product: .bundle,
            bundleId: bundleId("MastonautHelp"),
            deploymentTargets: deploymentTargets,
            infoPlist: .dictionary([
                "CFBundleDevelopmentRegion": "$(DEVELOPMENT_LANGUAGE)",
                "CFBundleIdentifier": "$(PRODUCT_BUNDLE_IDENTIFIER)",
                "CFBundleInfoDictionaryVersion": "6.0",
                "CFBundleName": "$(PRODUCT_NAME)",
                "CFBundlePackageType": "BNDL",
                "CFBundleShortVersionString": "1.0",
                "CFBundleSignature": "hbwr",
                "CFBundleVersion": "1",
                "HPDBookAccessPath": "index.html",
                "HPDBookCSIndexPath": "search.cshelpindex",
                "HPDBookIconPath": "book-icon.png",
                "HPDBookIndexPath": "search.helpindex",
                "HPDBookTitle": "Beringia Help",
                "HPDBookType": "3",
            ]),
            resources: [
                "MastonautHelp/book-icon.png",
                "MastonautHelp/nav.js",
                "MastonautHelp/_English.lproj/InfoPlist.strings",
            ],
            scripts: [
                .post(
                    script: """
                    cd MastonautHelp

                    # purge help cache
                    hiutil -P

                    source /opt/homebrew/opt/chruby/share/chruby/chruby.sh
                    source /opt/homebrew/opt/chruby/share/chruby/auto.sh
                    chruby ruby-3.1.3

                    /usr/bin/make --always-make
                    """,
                    name: "Build Help (Run Script)",
                    outputPaths: ["$(SRCROOT)/MastonautHelp/_site/nav.js"],
                    // It has no list of inputs, so Xcode would skip it once the output exists.
                    basedOnDependencyAnalysis: false
                ),
            ],
            settings: .settings(base: ["WRAPPER_EXTENSION": "help"], defaultSettings: defaultSettings)
        ),
        .target(
            name: "PullRefreshableScrollView",
            destinations: .macOS,
            product: .framework,
            bundleId: bundleId("PullRefreshableScrollView"),
            deploymentTargets: deploymentTargets,
            infoPlist: .file(path: "Dependencies/PullRefreshableScrollView/PullRefreshableScrollView/Info.plist"),
            sources: ["Dependencies/PullRefreshableScrollView/PullRefreshableScrollView/**"],
            headers: .headers(public: "Dependencies/PullRefreshableScrollView/PullRefreshableScrollView/**")
        ),
    ],
    schemes: [
        .scheme(
            name: "Beringia",
            buildAction: .buildAction(targets: ["Beringia"]),
            testAction: .targets(["MastonautTests", "StreamingTests"], configuration: "Debug"),
            runAction: .runAction(configuration: "Debug", executable: "Beringia"),
            archiveAction: .archiveAction(configuration: "Release"),
            profileAction: .profileAction(configuration: "Debug", executable: "Beringia"),
            analyzeAction: .analyzeAction(configuration: "Release")
        ),
        .scheme(
            name: "Beringia Release",
            buildAction: .buildAction(targets: ["Beringia"]),
            runAction: .runAction(configuration: "Release", executable: "Beringia"),
            archiveAction: .archiveAction(configuration: "Release"),
            profileAction: .profileAction(configuration: "Release", executable: "Beringia"),
            analyzeAction: .analyzeAction(configuration: "Release")
        ),
    ]
)
