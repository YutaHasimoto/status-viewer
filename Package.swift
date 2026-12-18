// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StatusViewer",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "StatusViewer", targets: ["StatusViewer"])
    ],
    targets: [
        .executableTarget(
            name: "StatusViewer",
            path: "Sources/StatusViewer",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        )
    ]
)
