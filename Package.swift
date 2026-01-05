// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BlackOut",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "BlackOut", targets: ["BlackOut"])
    ],
    targets: [
        .executableTarget(
            name: "BlackOut"
        )
    ]
)
