// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "CosmicClipboard",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "CosmicClipboard",
            targets: ["CosmicClipboard"]
        )
    ],
    targets: [
        .executableTarget(
            name: "CosmicClipboard",
            path: "Sources"
        )
    ]
)
