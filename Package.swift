// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ClickFlow",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "ClickFlowCore"),
        .target(name: "CDockSwipe", linkerSettings: [.linkedFramework("ApplicationServices")]),
        .executableTarget(name: "ClickFlow", dependencies: ["ClickFlowCore", "CDockSwipe"]),
        .testTarget(name: "ClickFlowCoreTests", dependencies: ["ClickFlowCore"]),
    ]
)
