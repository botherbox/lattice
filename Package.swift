// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "Lattice", platforms: [.macOS("26.0")],
  targets: [
    .target(name: "Engine"),
    .executableTarget(name: "Launch", dependencies: ["Engine"]),
    .testTarget(name: "EngineTests", dependencies: ["Engine"]),
  ])
