// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EdgeSlide",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "CMultitouch"),
        .target(name: "EdgeSlideCore"),
        .executableTarget(name: "EdgeSlide", dependencies: ["CMultitouch", "EdgeSlideCore"]),
        .testTarget(name: "EdgeSlideCoreTests", dependencies: ["EdgeSlideCore"]),
    ],
    swiftLanguageModes: [.v5]
)
