// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SitBreakCore",
    platforms: [
        .macOS(.v14),
        .watchOS(.v10),
        .iOS(.v17),
    ],
    products: [
        .library(name: "SitBreakCore", targets: ["SitBreakCore"]),
    ],
    targets: [
        .target(
            name: "SitBreakCore",
            swiftSettings: [
                // swift-tools-version 6.0 defaults to Swift 6 language mode.
                // Keep the library on Swift 5 so this PR does not refactor production concurrency.
                .swiftLanguageMode(.v5),
                .enableExperimentalFeature("StrictConcurrency"),
            ]
        ),
        .testTarget(
            name: "SitBreakCoreTests",
            dependencies: ["SitBreakCore"],
            swiftSettings: [
                .enableExperimentalFeature("StrictConcurrency"),
            ]
        ),
    ]
)
