#!/usr/bin/env swift
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Dry run by default. Only opaque story illustrations are eligible; mascot alpha
// and icon assets are preserved. Output is capped at 2048px, JPEG quality 0.88.
let apply = CommandLine.arguments.contains("--apply")
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent("Inkydu/Assets.xcassets")
var before = 0, after = 0, count = 0
for folder in try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
    .sorted(by: { $0.path < $1.path }) where folder.lastPathComponent.range(of: #"^(page\d+|story\d+_page\d+)\.imageset$"#, options: .regularExpression) != nil {
    let metadataURL = folder.appendingPathComponent("Contents.json")
    var metadata = try JSONSerialization.jsonObject(with: Data(contentsOf: metadataURL)) as! [String: Any]
    var images = metadata["images"] as! [[String: Any]]
    for index in images.indices {
        guard let name = images[index]["filename"] as? String, name.hasSuffix(".png") else { continue }
        let sourceURL = folder.appendingPathComponent(name)
        let input = try Data(contentsOf: sourceURL)
        guard let source = CGImageSourceCreateWithData(input as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 2048,
                kCGImageSourceCreateThumbnailWithTransform: true
              ] as CFDictionary) else { continue }
        // Only proceed for fully opaque pixels. PNGs often carry a redundant alpha
        // channel, so inspect actual alpha instead of discarding them all.
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let opaque = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return stride(from: 3, to: bytes.count, by: 4).allSatisfy { bytes[$0] == 255 }
        }
        guard opaque else { print("preserve alpha: \(name)"); continue }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { continue }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(destination), output.length < input.count else { continue }
        before += input.count; after += output.length; count += 1
        print("\(name): \(input.count / 1024) KB → \(output.length / 1024) KB")
        if apply {
            let newName = sourceURL.deletingPathExtension().lastPathComponent + ".jpg"
            try (output as Data).write(to: folder.appendingPathComponent(newName), options: .atomic)
            images[index]["filename"] = newName
            metadata["images"] = images
            try JSONSerialization.data(withJSONObject: metadata, options: [.prettyPrinted, .sortedKeys])
                .write(to: metadataURL, options: .atomic)
            try FileManager.default.removeItem(at: sourceURL)
        }
    }
}
print("\(apply ? "Optimized" : "Would optimize") \(count) images: \(before / 1024) KB → \(after / 1024) KB")
