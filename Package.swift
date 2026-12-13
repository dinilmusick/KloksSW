// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "KloksSW",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "KloksSW",
            targets: ["KloksSW"]
        )
    ],
    targets: [
        .target(
            name: "KloksSW"
        ),
        .testTarget(
            name: "KloksSWTests",
            dependencies: ["KloksSW"]
        )
    ]
)
