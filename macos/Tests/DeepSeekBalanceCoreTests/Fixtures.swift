import Foundation

/// Locates the shared fixture files: <repo>/shared/fixtures (four levels above this file).
enum Fixtures {
    static let directory: URL = {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // DeepSeekBalanceCoreTests
            .deletingLastPathComponent()   // Tests
            .deletingLastPathComponent()   // macos
            .deletingLastPathComponent()   // repo root
            .appendingPathComponent("shared/fixtures", isDirectory: true)
    }()

    static func data(_ name: String) throws -> Data {
        try Data(contentsOf: directory.appendingPathComponent(name))
    }
}
