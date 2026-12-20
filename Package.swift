// swift-tools-version:5.5
import PackageDescription

let package = Package(name: "MisgaCore", platforms: [.macOS(.v10_15), .iOS(.v12)],
    products: [.library(name: "MisgaCore", targets: ["MisgaCore"])],
    targets: [.target(name: "MisgaCore", path: "SharedCore"),
              .testTarget(name: "MisgaTests", dependencies: ["MisgaCore"], path: "Tests/Core")])
