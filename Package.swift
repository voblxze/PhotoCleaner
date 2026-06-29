// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PhotoCleaner",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .executable(name: "PhotoCleaner", targets: ["PhotoCleaner"])
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "PhotoCleaner",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
