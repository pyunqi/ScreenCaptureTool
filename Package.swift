// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "ScreenCaptureTool",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "ScreenCaptureTool",
            path: "Sources/ScreenCaptureTool",
            linkerSettings: [
                .unsafeFlags(["-framework", "Carbon"])
            ]
        )
    ]
)
