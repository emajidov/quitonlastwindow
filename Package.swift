// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "QuitOnLastWindow",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "QuitOnLastWindowCore", path: "Sources/QuitOnLastWindowCore"),
        .executableTarget(
            name: "QuitOnLastWindow",
            dependencies: ["QuitOnLastWindowCore"],
            path: "Sources/QuitOnLastWindow"
        ),
        .testTarget(
            name: "QuitOnLastWindowCoreTests",
            dependencies: ["QuitOnLastWindowCore"],
            path: "Tests/QuitOnLastWindowCoreTests"
        ),
    ]
)
