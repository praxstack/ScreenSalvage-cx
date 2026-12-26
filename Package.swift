// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "ScreenSalvageCX", platforms: [.macOS(.v15)],
  targets: [
    .target(name: "Core"),
    .target(
      name: "Bridge",
      linkerSettings: [.linkedFramework("Carbon"), .linkedFramework("CoreGraphics")]),
    .executableTarget(name: "Rescue", dependencies: ["Core", "Bridge"]),
    .testTarget(name: "CoreTests", dependencies: ["Core"]),
  ])
