import Foundation
import InkyduEngine

// Dumps every approved template line's exact text as a JSON array of strings, so it can
// be pre-rendered as narration audio outside the app. Text only, deliberately no IDs:
// the app looks up pre-rendered audio by a hash of the exact spoken text at the single
// choke point where narration is played, so nothing here needs to match InkyduEngine's
// internal TemplateLineID scheme.
let texts = TemplateLibrary.standard.allLines.map(\.text).sorted()

let data = try JSONEncoder().encode(texts)
FileHandle.standardOutput.write(data)
