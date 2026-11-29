// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MathEditorCore",
    products: [.library(name: "MathEditorCore", targets: ["MathEditorCore"])],
    targets: [
        .target(name: "MathEditorCore"),
        .testTarget(name: "MathEditorCoreTests", dependencies: ["MathEditorCore"])
    ]
)
