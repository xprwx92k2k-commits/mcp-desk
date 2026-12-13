// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MCPDesk",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "MCPDeskCore", targets: ["MCPDeskCore"]),
        .executable(name: "MCPDesk", targets: ["MCPDeskApp"])
    ],
    targets: [
        .target(
            name: "MCPDeskCore",
            path: "Sources/MCPDeskCore"
        ),
        .executableTarget(
            name: "MCPDeskApp",
            dependencies: ["MCPDeskCore"],
            path: "Sources/MCPDeskApp"
        ),
        .testTarget(
            name: "MCPDeskCoreTests",
            dependencies: ["MCPDeskCore"],
            path: "Tests/MCPDeskCoreTests",
            resources: [.copy("Fixtures")]
        )
    ]
)