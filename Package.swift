// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TinyHeistCore",
    platforms: [.macOS(.v13), .iOS(.v17)],
    products: [.library(name: "GameCore", targets: ["GameCore"]), .executable(name: "TinyHeistRoomHost", targets: ["TinyHeistRoomHost"])],
    targets: [
        .target(name: "GameCore", path: "GameCore"),
        .executableTarget(name: "TinyHeistRoomHost", dependencies: ["GameCore"], path: "Server/Authority"),
        .testTarget(name: "GameCoreTests", dependencies: ["GameCore"], path: "TinyHeistTests")
    ]
)
