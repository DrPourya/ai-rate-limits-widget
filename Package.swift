// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RateLimitWidget",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "RateLimitWidget", targets: ["RateLimitWidget"])
    ],
    targets: [
        .executableTarget(
            name: "RateLimitWidget",
            path: "Sources/RateLimitWidget"
        )
    ]
)
