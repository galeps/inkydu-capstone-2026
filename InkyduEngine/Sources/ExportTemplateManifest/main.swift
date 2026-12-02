import Foundation
import InkyduEngine

// Dumps every approved template line's exact text as a JSON array of strings, so it can
// be pre-rendered as narration audio outside the app. Text only, deliberately no IDs:
// the app looks up pre-rendered audio by a hash of the exact spoken text at the single
// choke point where narration is played, so nothing here needs to match InkyduEngine's
// internal TemplateLineID scheme.
let texts = TemplateLibrary.standard.allLines.map(\.text).sorted()

struct VariantAudit: Encodable {
    let key: TemplateKey
    let count: Int
}
let encoder = JSONEncoder()
encoder.outputFormatting = [.sortedKeys]
let data: Data
if CommandLine.arguments.contains("--audit") {
    let groups = Dictionary(grouping: TemplateLibrary.standard.allLines, by: { $0.id.key })
    let audit = groups.map { VariantAudit(key: $0.key, count: $0.value.count) }
        .sorted { String(describing: $0.key) < String(describing: $1.key) }
    data = try encoder.encode(audit)
} else {
    data = try encoder.encode(texts)
}
FileHandle.standardOutput.write(data)
