// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "InkyduEngine",
    products: [
        .library(name: "InkyduEngine", targets: ["InkyduEngine"]),
        .executable(name: "ExportTemplateManifest", targets: ["ExportTemplateManifest"])
    ],
    targets: [
        .target(name: "InkyduEngine"),
        .testTarget(name: "InkyduEngineTests", dependencies: ["InkyduEngine"]),
        // Content-production tool: dumps every approved template line's exact text so it
        // can be pre-rendered as narration audio outside the app. Not shipped in the app
        // target — engine-side only, buildable/runnable via `swift run` with no Xcode.
        .executableTarget(name: "ExportTemplateManifest", dependencies: ["InkyduEngine"])
    ]
)
