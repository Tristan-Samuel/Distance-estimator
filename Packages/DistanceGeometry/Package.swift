// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DistanceGeometry",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "DistanceGeometry", targets: ["DistanceGeometry"]),
    ],
    targets: [
        .target(name: "DistanceGeometry"),
        .testTarget(name: "DistanceGeometryTests", dependencies: ["DistanceGeometry"]),
    ]
)
