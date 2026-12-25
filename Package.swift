// swift-tools-version:5.5
import PackageDescription

let package = Package(
    name: "ZLWatermarkCamera",
    defaultLocalization: "en",
    platforms: [.iOS(.v14)],
    products: [
        .library(name: "ZLWatermarkCamera", targets: ["ZLWatermarkCamera"]),
    ],
    targets: [
        .target(
            name: "ZLWatermarkCamera",
            path: "Sources/ZLWatermarkCamera",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ZLWatermarkCameraTests",
            dependencies: ["ZLWatermarkCamera"],
            path: "Tests/ZLWatermarkCameraTests"
        ),
    ]
)
