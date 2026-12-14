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
    dependencies: [
        .package(url: "https://github.com/dinilmusick/GutSW.git", branch: "main"),
        .package(url: "https://github.com/dinilmusick/KrnlSW.git", branch: "main"),
        .package(url: "https://github.com/dinilmusick/FrnlSW.git", branch: "main")
    ],
    targets: [
        .target(
            name: "KloksSW",
            dependencies: [
                .product(name: "GutSW", package: "GutSW"),
                .product(name: "KrnlSW", package: "KrnlSW"),
                .product(name: "FrnlSW", package: "FrnlSW")
            ]
        ),
        .testTarget(
            name: "KloksSWTests",
            dependencies: [
                "KloksSW",
                .product(name: "GutSW", package: "GutSW"),
                .product(name: "KrnlSW", package: "KrnlSW"),
                .product(name: "FrnlSW", package: "FrnlSW")
            ]
        )
    ]
)
