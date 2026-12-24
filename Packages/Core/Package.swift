// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Core",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(name: "Domain", targets: ["Domain"]),
        .library(name: "Wire", targets: ["Wire"]),
        .library(name: "Algorithms", targets: ["Algorithms"]),
        .library(name: "Core", targets: ["Domain", "Wire", "Algorithms"])
    ],
    targets: [
        .target(
            name: "Domain",
            path: "Sources/Domain"
        ),
        .target(
            name: "Wire",
            dependencies: ["Domain"],
            path: "Sources/Wire"
        ),
        .target(
            name: "Algorithms",
            dependencies: ["Domain", "Wire"],
            path: "Sources/Algorithms"
        ),
        .testTarget(
            name: "CoreTests",
            dependencies: ["Domain", "Wire", "Algorithms"],
            path: "Tests/CoreTests"
        )
    ]
)
