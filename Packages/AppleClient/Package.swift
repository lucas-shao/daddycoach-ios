// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AppleClient",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(name: "AppleClient", targets: ["AppleClient"])
    ],
    dependencies: [
        .package(path: "../Core")
    ],
    targets: [
        .target(
            name: "AppleClient",
            dependencies: [
                .product(name: "Domain", package: "Core"),
                .product(name: "Wire", package: "Core"),
                .product(name: "Algorithms", package: "Core")
            ],
            path: "Sources",
            resources: [
                .process("DesignSystem/Resources/Assets.xcassets"),
                .copy("DesignSystem/Resources/ActivityIcons")
            ]
        ),
        .testTarget(
            name: "AppleClientTests",
            dependencies: ["AppleClient"],
            path: "Tests/AppleClientTests"
        )
    ]
)
