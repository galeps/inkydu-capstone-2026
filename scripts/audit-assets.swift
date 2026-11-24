#!/usr/bin/env swift
import Foundation
import ImageIO

// Read-only budget check; never recompress an already optimized JPEG.
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent("Inkydu/Assets.xcassets")
let maxBytes = 768 * 1024
let maxEdge = 2048
var errors: [String] = []
var pages: [[String: Any]] = []
for folder in try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
    .sorted(by: { $0.path < $1.path })
    where folder.lastPathComponent.range(of: #"^(page\d+|story\d+_page\d+)\.imageset$"#, options: .regularExpression) != nil {
    let metadata = try JSONSerialization.jsonObject(with: Data(contentsOf: folder.appendingPathComponent("Contents.json"))) as! [String: Any]
    for entry in metadata["images"] as? [[String: Any]] ?? [] {
        guard let name = entry["filename"] as? String else { continue }
        let url = folder.appendingPathComponent(name)
        let data = try Data(contentsOf: url)
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int else {
            errors.append("Unreadable illustration: \(name)"); continue
        }
        if data.count > maxBytes || max(width, height) > maxEdge {
            errors.append("Over illustration budget: \(name)")
        }
        pages.append(["file": name, "bytes": data.count, "width": width, "height": height,
                      "decodedRGBABytes": width * height * 4])
    }
}
if pages.isEmpty { errors.append("No story illustrations found") }
let total = pages.reduce(0) { $0 + ($1["bytes"] as! Int) }
if !pages.isEmpty && total / pages.count > 450 * 1024 {
    errors.append("Average illustration exceeds 450 KiB")
}
let icon = root.appendingPathComponent("AppIcon.appiconset/InkyduMascot.jpg")
if let source = CGImageSourceCreateWithURL(icon as CFURL, nil),
   let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
    if props[kCGImagePropertyPixelWidth] as? Int != 1024 || props[kCGImagePropertyPixelHeight] as? Int != 1024
        || props[kCGImagePropertyHasAlpha] as? Bool == true {
        errors.append("App icon must be 1024×1024 without alpha")
    }
} else { errors.append("Missing app icon") }
let report: [String: Any] = ["illustrations": pages, "totalBytes": total,
    "maxFileBytes": maxBytes, "maxEdge": maxEdge, "errors": errors]
if CommandLine.arguments.contains("--json") {
    let output = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
    FileHandle.standardOutput.write(output)
} else {
    print("\(pages.count) illustrations, \(total / 1024) KiB total; 768 KiB / 2048px per-image budget")
    for error in errors { print(error) }
}
exit(errors.isEmpty ? 0 : 1)
