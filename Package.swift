// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MathEditorCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MathEditorCore", targets: ["MathEditorCore"]),
        .library(name: "PaperCalcUI", targets: ["PaperCalcUI"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/yejianqin61-cell/SwiftMath.git",
            revision: "8772da827f8a96a0224ec6e839a50602c70a4f6f"
        )
    ],
    targets: [
        .target(name: "MathEditorCore"),
        .target(
            name: "PaperCalcUI",
            dependencies: [
                "MathEditorCore",
                .product(name: "SwiftMath", package: "SwiftMath", condition: .when(platforms: [.iOS, .macOS]))
            ],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(name: "MathEditorCoreTests", dependencies: ["MathEditorCore"]),
        .testTarget(
            name: "PaperCalcUITests",
            dependencies: [
                "PaperCalcUI",
                "MathEditorCore",
                .product(name: "SwiftMath", package: "SwiftMath", condition: .when(platforms: [.iOS, .macOS]))
            ]
        )
    ]
)
