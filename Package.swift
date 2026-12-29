// swift-tools-version: 6.0
import PackageDescription

// AstroGrep for macOS：原生 SwiftUI 重寫版（僅 arm64、macOS 14+）
let package = Package(
    name: "AstroGrep",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "AstroGrepCore", targets: ["AstroGrepCore"]),
        .executable(name: "AstroGrep", targets: ["AstroGrep"]),
    ],
    targets: [
        .target(name: "AstroGrepCore"),
        .executableTarget(name: "AstroGrep", dependencies: ["AstroGrepCore"]),
        .testTarget(name: "AstroGrepCoreTests", dependencies: ["AstroGrepCore"]),
    ],
    swiftLanguageModes: [.v5]
)
