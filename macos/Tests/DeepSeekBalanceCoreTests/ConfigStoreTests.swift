import Foundation
import Testing
@testable import DeepSeekBalanceCore

@Suite struct ConfigStoreTests {
    private func makeTemporaryStore() -> (store: ConfigStore, root: URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("deepseek-balance-tests-\(UUID().uuidString)", isDirectory: true)
        let store = ConfigStore(fileURL: root.appendingPathComponent("DeepSeekBalance/config.json"))
        return (store, root)
    }

    @Test func missingFileLoadsNil() {
        let (store, root) = makeTemporaryStore()
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(store.load() == nil)
    }

    @Test func roundTripAndPermissions() throws {
        let (store, root) = makeTemporaryStore()
        defer { try? FileManager.default.removeItem(at: root) }

        let config = Config(apiKey: "sk-test-key", thresholdUSD: Decimal(string: "15.50")!, notificationsEnabled: false, refreshMinutes: 15)
        try store.save(config)

        #expect(store.load() == config)
        #expect(store.load()?.refreshMinutes == 15)
        #expect(try permissions(of: store.fileURL) == 0o600)
        #expect(try permissions(of: store.fileURL.deletingLastPathComponent()) == 0o700)
    }

    @Test func overwriteIsAtomicAndKeepsPermissions() throws {
        let (store, root) = makeTemporaryStore()
        defer { try? FileManager.default.removeItem(at: root) }

        let first = Config(apiKey: "sk-one", thresholdUSD: 10, notificationsEnabled: true)
        try store.save(first)
        var second = first
        second.apiKey = "sk-two"
        second.thresholdUSD = Decimal(string: "25.75")!
        second.notificationsEnabled = false
        second.refreshMinutes = 5
        try store.save(second)

        #expect(store.load() == second)
        #expect(try permissions(of: store.fileURL) == 0o600)

        // No temp files left behind next to the config.
        let siblings = try FileManager.default.contentsOfDirectory(atPath: store.fileURL.deletingLastPathComponent().path)
        #expect(siblings == ["config.json"])
    }

    @Test func corruptFileLoadsNilAndIsLeftUntouched() throws {
        let (store, root) = makeTemporaryStore()
        defer { try? FileManager.default.removeItem(at: root) }

        let directory = store.fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let corrupt = Data("{ this is not json".utf8)
        #expect(FileManager.default.createFile(atPath: store.fileURL.path, contents: corrupt))

        #expect(store.load() == nil)
        #expect(try Data(contentsOf: store.fileURL) == corrupt)
    }

    @Test func missingKeysFallBackToDefaults() throws {
        let (store, root) = makeTemporaryStore()
        defer { try? FileManager.default.removeItem(at: root) }

        try FileManager.default.createDirectory(at: store.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"apiKey": "sk-only-key"}"#.utf8).write(to: store.fileURL)

        let loaded = try #require(store.load())
        #expect(loaded.apiKey == "sk-only-key")
        #expect(loaded.thresholdUSD == 10)
        #expect(loaded.notificationsEnabled)
        #expect(loaded.refreshMinutes == 30)
    }

    @Test func refreshMinutesAreClampedToValidRange() throws {
        let (store, root) = makeTemporaryStore()
        defer { try? FileManager.default.removeItem(at: root) }

        try FileManager.default.createDirectory(at: store.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        try Data(#"{"apiKey": "sk-key", "refreshMinutes": 0}"#.utf8).write(to: store.fileURL)
        #expect(try #require(store.load()).refreshMinutes == 1)

        try Data(#"{"apiKey": "sk-key", "refreshMinutes": 5000}"#.utf8).write(to: store.fileURL)
        #expect(try #require(store.load()).refreshMinutes == 1440)

        #expect(Config(apiKey: "", thresholdUSD: 10, notificationsEnabled: true, refreshMinutes: -3).refreshMinutes == 1)
        #expect(Config(apiKey: "", thresholdUSD: 10, notificationsEnabled: true, refreshMinutes: 1441).refreshMinutes == 1440)
    }

    @Test func encodedJSONMatchesSchemaShape() throws {
        let (store, root) = makeTemporaryStore()
        defer { try? FileManager.default.removeItem(at: root) }

        try store.save(Config(apiKey: "sk-key", thresholdUSD: 10, notificationsEnabled: true))
        let object = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: store.fileURL)) as? [String: Any])
        #expect(Set(object.keys) == Set(["apiKey", "thresholdUSD", "notificationsEnabled", "refreshMinutes"]))
        #expect(object["thresholdUSD"] as? Int == 10)
        #expect(object["refreshMinutes"] as? Int == 30)
    }

    private func permissions(of url: URL) throws -> Int {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return (attributes[.posixPermissions] as? NSNumber)?.intValue ?? -1
    }
}
