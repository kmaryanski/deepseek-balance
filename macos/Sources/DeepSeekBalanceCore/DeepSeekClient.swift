import Foundation

/// One USD balance reading from `GET /user/balance`. All amounts are exact decimals.
public struct Balance: Equatable, Sendable {
    public let total: Decimal
    public let granted: Decimal
    public let toppedUp: Decimal
    public let isAvailable: Bool

    public init(total: Decimal, granted: Decimal, toppedUp: Decimal, isAvailable: Bool) {
        self.total = total
        self.granted = granted
        self.toppedUp = toppedUp
        self.isAvailable = isAvailable
    }
}

/// Successful HTTP responses: either a USD balance, or a valid account with no USD entry.
public enum FetchOutcome: Equatable, Sendable {
    case ok(Balance)
    case unavailable
}

public enum DeepSeekError: Error, Equatable, LocalizedError {
    case notConfigured
    case auth
    case http(Int)
    case network(String)
    case parsing

    public var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Add your DeepSeek API key to start monitoring."
        case .auth:
            return "DeepSeek rejected the API key. Check it and save again."
        case .http(let status):
            return "DeepSeek returned HTTP \(status)."
        case .network(let message):
            return "Can't reach DeepSeek: \(message)"
        case .parsing:
            return "Unexpected response from DeepSeek."
        }
    }
}

/// Pure parsing of the balance endpoint body (SPEC §2). No I/O, shared by tests and the client.
public enum BalanceParser {
    public static func parse(data: Data) throws -> FetchOutcome {
        let response: BalanceResponse
        do {
            response = try JSONDecoder().decode(BalanceResponse.self, from: data)
        } catch {
            throw DeepSeekError.parsing
        }
        // Only the USD entry is used, wherever it sits in the array.
        guard let usd = response.balanceInfos.first(where: { $0.currency == "USD" }) else {
            return .unavailable
        }
        guard let total = decimal(usd.totalBalance) else {
            throw DeepSeekError.parsing
        }
        let granted = usd.grantedBalance.flatMap(decimal) ?? 0
        let toppedUp = usd.toppedUpBalance.flatMap(decimal) ?? 0
        return .ok(Balance(total: total, granted: granted, toppedUp: toppedUp, isAvailable: response.isAvailable ?? false))
    }

    /// Parses a decimal string (the API never sends JSON numbers for amounts) with a POSIX locale.
    public static func decimal(_ string: String) -> Decimal? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX"))
    }
}

public struct DeepSeekClient {
    public static let balanceURL = URL(string: "https://api.deepseek.com/user/balance")!
    public static let timeout: TimeInterval = 15

    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    /// Fetches the balance. `GET /user/balance` with the key as a Bearer token.
    public func fetchBalance(apiKey: String) async throws -> FetchOutcome {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw DeepSeekError.notConfigured }

        var request = URLRequest(url: Self.balanceURL)
        request.httpMethod = "GET"
        request.timeoutInterval = Self.timeout
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw DeepSeekError.network(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw DeepSeekError.network("Invalid response")
        }
        switch http.statusCode {
        case 200..<300:
            return try BalanceParser.parse(data: data)
        case 401, 403:
            throw DeepSeekError.auth
        default:
            throw DeepSeekError.http(http.statusCode)
        }
    }
}

private struct BalanceResponse: Decodable {
    let isAvailable: Bool?
    let balanceInfos: [BalanceInfo]

    enum CodingKeys: String, CodingKey {
        case isAvailable = "is_available"
        case balanceInfos = "balance_infos"
    }
}

private struct BalanceInfo: Decodable {
    let currency: String
    let totalBalance: String
    let grantedBalance: String?
    let toppedUpBalance: String?

    enum CodingKeys: String, CodingKey {
        case currency
        case totalBalance = "total_balance"
        case grantedBalance = "granted_balance"
        case toppedUpBalance = "topped_up_balance"
    }
}
