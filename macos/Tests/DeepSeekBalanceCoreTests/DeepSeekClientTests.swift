import Foundation
import Testing
@testable import DeepSeekBalanceCore

// Serialized: the URLProtocol stub is process-global, so these tests must not overlap.
@Suite(.serialized) struct DeepSeekClientTests {
    private func makeClient() -> DeepSeekClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return DeepSeekClient(session: URLSession(configuration: configuration))
    }

    @Test func requestShapeAndSuccessParsing() async throws {
        let body = try Fixtures.data("balance-usd.json")
        StubURLProtocol.install { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        defer { StubURLProtocol.install(nil) }

        // The key is trimmed before use, so accidental whitespace does not break auth.
        let outcome = try await makeClient().fetchBalance(apiKey: "  sk-test-key\n")

        let request = try #require(StubURLProtocol.lastRequest)
        #expect(request.url?.absoluteString == "https://api.deepseek.com/user/balance")
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer sk-test-key")
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")

        guard case .ok(let balance) = outcome else {
            Issue.record("expected ok, got \(outcome)")
            return
        }
        #expect(balance.total == Decimal(string: "12.43"))
    }

    @Test func http401MapsToAuthError() async throws {
        let body = try Fixtures.data("error-401.json")
        StubURLProtocol.install { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        defer { StubURLProtocol.install(nil) }

        await #expect(throws: DeepSeekError.auth) {
            _ = try await makeClient().fetchBalance(apiKey: "sk-bad")
        }
    }

    @Test func serverErrorMapsToHTTPError() async {
        StubURLProtocol.install { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 503, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }
        defer { StubURLProtocol.install(nil) }

        await #expect(throws: DeepSeekError.http(503)) {
            _ = try await makeClient().fetchBalance(apiKey: "sk-key")
        }
    }

    @Test func emptyKeyIsNotConfiguredWithoutNetwork() async {
        StubURLProtocol.install { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }
        defer { StubURLProtocol.install(nil) }

        await #expect(throws: DeepSeekError.notConfigured) {
            _ = try await makeClient().fetchBalance(apiKey: "   ")
        }
        #expect(StubURLProtocol.lastRequest == nil)
    }
}

final class StubURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var _handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    private static var _lastRequest: URLRequest?

    static func install(_ handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.lock()
        defer { lock.unlock() }
        _handler = handler
        _lastRequest = nil
    }

    static var lastRequest: URLRequest? {
        lock.lock()
        defer { lock.unlock() }
        return _lastRequest
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.lock()
        Self._lastRequest = request
        let handler = Self._handler
        Self.lock.unlock()

        guard let handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotLoadFromNetwork))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
