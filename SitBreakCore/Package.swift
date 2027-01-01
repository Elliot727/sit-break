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
            name: "SitBreakCore"
        ),
        .testTarget(
            name: "SitBreakCoreTests",
            dependencies: ["SitBreakCore"]
        ),
    ]
)
