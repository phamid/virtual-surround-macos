// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "VirtualSurround",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "VirtualSurround",
            path: "Sources/VirtualSurround"
        )
    ]
)