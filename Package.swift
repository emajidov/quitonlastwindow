// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LastWindowQuit",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "LastWindowQuitCore", path: "Sources/LastWindowQuitCore"),
        .executableTarget(
            name: "LastWindowQuit",
            dependencies: ["LastWindowQuitCore"],
            path: "Sources/LastWindowQuit"
        ),
        .testTarget(
            name: "LastWindowQuitCoreTests",
            dependencies: ["LastWindowQuitCore"],
            path: "Tests/LastWindowQuitCoreTests"
        ),
    ]
)
