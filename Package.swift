// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MoonggeSnowman",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "MoonggeSnowman",
            path: "Sources/MoonggeSnowman"
        )
    ]
)
