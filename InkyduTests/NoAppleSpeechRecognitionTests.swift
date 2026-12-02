import XCTest
import MachO
@testable import Inkydu

/// System TTS may load Speech.framework transitively. Check the app's own Mach-O
/// dependencies instead of assuming a class present in the process is app-owned.
final class NoAppleSpeechRecognitionTests: XCTestCase {
    func testProductionDoesNotLinkSpeechRecognition() {
        var inspected = 0
        for index in 0..<_dyld_image_count() {
            guard let name = _dyld_get_image_name(index),
                  String(cString: name).hasPrefix(Bundle.main.bundlePath + "/"),
                  let header = _dyld_get_image_header(index), header.pointee.magic == MH_MAGIC_64 else { continue }
            inspected += 1
            var command = UnsafeRawPointer(header).advanced(by: MemoryLayout<mach_header_64>.size)
            for _ in 0..<header.pointee.ncmds {
                let load = command.load(as: load_command.self)
                if load.cmd == LC_LOAD_DYLIB || load.cmd == LC_LOAD_WEAK_DYLIB || load.cmd == LC_REEXPORT_DYLIB {
                    let dylib = command.load(as: dylib_command.self)
                    let path = String(cString: command.advanced(by: Int(dylib.dylib.name.offset)).assumingMemoryBound(to: CChar.self))
                    XCTAssertFalse(path.contains("/Speech.framework/"), "App directly links Apple speech recognition: \(path)")
                }
                command = command.advanced(by: Int(load.cmdsize))
            }
        }
        XCTAssertGreaterThan(inspected, 0, "Must inspect the app executable or debug library")
    }
}
