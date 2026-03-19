// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WiFiSurveyor",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "WiFiSurveyor",
            path: "Sources",
            linkerSettings: [
                .linkedFramework("CoreWLAN"),
                .linkedFramework("CoreLocation"),
            ]
        ),
    ]
)
