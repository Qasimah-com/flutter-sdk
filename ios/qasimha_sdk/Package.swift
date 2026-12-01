// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "qasimha_sdk",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "qasimha-checkout", targets: ["qasimha_sdk"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "qasimha_sdk",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
