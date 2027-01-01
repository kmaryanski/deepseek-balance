import Foundation

/// Persistent app configuration. The JSON shape is fixed by `config.schema.json` at the repo root.
public struct Config: Codable, Equatable {
    public var apiKey: String
    public var thresholdUSD: Decimal
    public var notificationsEnabled: Bool
    /// Minutes between automatic balance refreshes. Clamped to `refreshMinutesRange`.
    public var refreshMinutes: Int

    public static let defaultThresholdUSD: Decimal = 10
    public static let defaultRefreshMinutes = 30
    public static let refreshMinutesRange = 1...1440
    public static let `default` = Config(
        apiKey: "",
        thresholdUSD: defaultThresholdUSD,
        notificationsEnabled: true,
        refreshMinutes: defaultRefreshMinutes
    )

    public init(
        apiKey: String,
        thresholdUSD: Decimal,
        notificationsEnabled: Bool,
        refreshMinutes: Int = Config.defaultRefreshMinutes
    ) {
        self.apiKey = apiKey
        self.thresholdUSD = thresholdUSD
        self.notificationsEnabled = notificationsEnabled
        self.refreshMinutes = Self.clampedRefreshMinutes(refreshMinutes)
    }

    public static func clampedRefreshMinutes(_ value: Int) -> Int {
        min(max(value, refreshMinutesRange.lowerBound), refreshMinutesRange.upperBound)
    }

    enum CodingKeys: String, CodingKey {
        case apiKey
        case thresholdUSD
        case notificationsEnabled
        case refreshMinutes
    }

    /// Tolerant decoding: missing keys fall back to their defaults, so older or hand-edited files load.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.apiKey = try container.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        let threshold = try container.decodeIfPresent(Decimal.self, forKey: .thresholdUSD) ?? Self.defaultThresholdUSD
        self.thresholdUSD = max(0, threshold)
        self.notificationsEnabled = try container.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? true
        let refresh = try container.decodeIfPresent(Int.self, forKey: .refreshMinutes) ?? Self.defaultRefreshMinutes
        self.refreshMinutes = Self.clampedRefreshMinutes(refresh)
    }
}

/// Reads and writes `config.json`: owner-only permissions (dir `0700`, file `0600`), atomic replace.
public struct ConfigStore {
    public let fileURL: URL

    public init(fileURL: URL = ConfigStore.defaultFileURL) {
        self.fileURL = fileURL
    }

    public static var defaultFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return base
            .appendingPathComponent("DeepSeekBalance", isDirectory: true)
            .appendingPathComponent("config.json")
    }

    /// Returns `nil` when the file is missing or not valid JSON; a corrupt file is left untouched.
    public func load() -> Config? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(Config.self, from: data)
    }

    public func save(_ config: Config) throws {
        let fileManager = FileManager.default
        let directory = fileURL.deletingLastPathComponent()

        if !fileManager.fileExists(atPath: directory.path) {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
        try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        var data = try encoder.encode(config)
        data.append(0x0A)

        let temporaryURL = directory.appendingPathComponent(".config.json.tmp-\(UUID().uuidString)")
        guard fileManager.createFile(atPath: temporaryURL.path, contents: data, attributes: [.posixPermissions: 0o600]) else {
            throw ConfigError.writeFailed
        }
        guard Darwin.rename(temporaryURL.path, fileURL.path) == 0 else {
            try? fileManager.removeItem(at: temporaryURL)
            throw ConfigError.writeFailed
        }
        try? fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }

    public enum ConfigError: Error, LocalizedError, Equatable {
        case writeFailed

        public var errorDescription: String? {
            switch self {
            case .writeFailed: return "Couldn't write the configuration file."
            }
        }
    }
}
