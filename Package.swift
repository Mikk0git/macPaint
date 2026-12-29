// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MacPaint",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MacPaint", targets: ["MacPaint"])
    ],
    targets: [
        .executableTarget(
            name: "MacPaint",
            path: "Sources/MacPaint"
        ),
        .testTarget(
            name: "MacPaintTests",
            dependencies: ["MacPaint"],
            path: "Tests/MacPaintTests"
        )
    ]
)
