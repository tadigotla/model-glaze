// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "curiosity-journal",
    platforms: [
        .macOS("26.0")
    ],
    products: [
        .executable(name: "journal", targets: ["CLI"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.5.0"),
        .package(url: "https://github.com/groue/GRDB.swift.git", "6.0.0" ..< "7.0.0"),
        .package(url: "https://github.com/apple/swift-crypto.git", "3.0.0" ..< "4.0.0"),
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing.git", from: "1.17.0"),
    ],
    targets: [
        // MARK: - Sources
        .executableTarget(
            name: "CLI",
            dependencies: [
                "Core",
                "Storage",
                "Redaction",
                "ModelClient",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            path: "Sources/CLI"
        ),
        .target(
            name: "Core",
            dependencies: [
                "Storage",
                "Redaction",
                "ModelClient",
            ],
            path: "Sources/Core"
        ),
        .target(
            name: "Redaction",
            dependencies: ["ModelClient"],
            path: "Sources/Redaction"
        ),
        .target(
            name: "ModelClient",
            dependencies: [
                .product(name: "Crypto", package: "swift-crypto"),
            ],
            path: "Sources/ModelClient"
        ),
        .target(
            name: "Storage",
            dependencies: [
                .product(name: "GRDB", package: "GRDB.swift"),
                "ModelClient",
            ],
            path: "Sources/Storage"
        ),

        // MARK: - Tests
        .testTarget(
            name: "UnitTests",
            dependencies: [
                "Core",
                "Redaction",
                "Storage",
                "ModelClient",
            ],
            path: "Tests/UnitTests"
        ),
        .testTarget(
            name: "IntegrationTests",
            dependencies: [
                "Core",
                "Storage",
                "Redaction",
                "ModelClient",
            ],
            path: "Tests/IntegrationTests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
