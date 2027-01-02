import Foundation
import Testing

struct TextScalingTests {
    /// `.system(size: 14)` keeps its size however large the reader's text is.
    @Test func noFontUsesAFixedSize() throws {
        let sources = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "Sources/AIElementsSwift")
        let files = try FileManager.default.contentsOfDirectory(at: sources, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        #expect(!files.isEmpty)
        for file in files {
            let source = try String(contentsOf: file, encoding: .utf8)
            #expect(
                source.firstMatch(of: #/\.system\(size: *[0-9]/#) == nil,
                "\(file.lastPathComponent): use a text style or a scaled size")
        }
    }
}
