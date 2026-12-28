// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "native_pdf_viewer",

    platforms: [
        .iOS("13.0")
    ],

    products: [
        .library(
            name: "native-pdf-viewer",
            targets: ["native_pdf_viewer"]
        )
    ],

    dependencies: [
        .package(
            name: "FlutterFramework",
            path: "../FlutterFramework"
        )
    ],

    targets: [
        .target(
            name: "native_pdf_viewer",

            dependencies: [
                .product(
                    name: "FlutterFramework",
                    package: "FlutterFramework"
                )
            ],

            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)