// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "MoviesAPICore",
    platforms: [
        .iOS("26.1"),
        .watchOS(.v26),
        .macOS(.v26),
    ],
    products: [
        .library(
            name: "MoviesAPICore",
            targets: ["MoviesAPICore"]
        )
    ],
    dependencies: [
        .package(
            url: "https://github.com/siteline/swiftui-introspect",
            from: "27.0.0"
        ),
        .package(
            url: "https://github.com/sindresorhus/Defaults.git",
            from: "9.0.9"
        ),
        .package(
            url: "https://github.com/hummingbird-project/hummingbird.git",
            from: "2.0.0"
        ),
        .package(
            path: "../MoviesAPIData"
        )
    ],
    targets: [
        .testTarget(
            name: "MoviesAPICoreTests",
            dependencies: ["MoviesAPICore"]
        ),
        .binaryTarget(
            name: "SharedLogic",
            path: "Frameworks/SharedLogic.xcframework"
        ),
        .target(
            name: "ProccesInfo"
        ),
        .target(
            name: "MoviesAPICore",
            dependencies: [
                "SharedLogic",
                "ProccesInfo",
                .product(
                    name: "SwiftUIIntrospect",
                    package: "swiftui-introspect",
                    condition: .when(platforms: [.iOS, .macOS])
                ),
                .product(name: "Defaults", package: "Defaults"),
                .product(name: "MoviesAPIData", package: "MoviesAPIData"),
                .product(
                    name: "Hummingbird",
                    package: "hummingbird",
                    condition: .when(platforms: [.iOS, .macOS])
                ),
            ],
            resources: [
                .process("Features/WebKit/NetworkFiltering/NetworkBlockingRules.json"),
                .copy("Features/WebKit/NetworkFiltering/NetworkBlockingRules.json.license"),
                .process("Features/WebKit/PopupFiltering/PopupFilters.json"),
                .process("Features/WebKit/AdFiltering/AdFiltering.js"),
                .process("Views/Watch/monitorIFrame.js"),
                .process("Views/Watch/IFrameLogger.js"),
                .process("Views/Watch/VideoLogger.js"),
                .process("Views/Watch/FrameActions.js"),
                .process("Views/Watch/CaptureVideoFrame.js"),
                .process("Media.xcassets"),
            ],
            swiftSettings: [
                .defaultIsolation(nil)
            ],
            linkerSettings: [
                .linkedLibrary("sqlite3", .when(platforms: [.macOS]))
            ],
        ),
    ],
    swiftLanguageModes: [.v5],
)
