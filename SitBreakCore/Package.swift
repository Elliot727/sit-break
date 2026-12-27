// swift-tools-version: 5.9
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
