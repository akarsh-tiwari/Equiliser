// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "EquiliserMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "EquiliserMac",
            targets: ["EquiliserMac"]
        )
    ],
    targets: [
        .executableTarget(
            name: "EquiliserMac",
            path: "Sources/EquiliserMac",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("Accelerate"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UniformTypeIdentifiers")
            ]
        )
    ]
)
