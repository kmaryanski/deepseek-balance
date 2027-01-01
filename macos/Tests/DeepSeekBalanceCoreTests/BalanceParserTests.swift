import Foundation
import Testing
@testable import DeepSeekBalanceCore

@Suite struct BalanceParserTests {
    private func decimal(_ string: String) -> Decimal {
        Decimal(string: string)!
    }

    @Test func singleUSDFixture() throws {
        let outcome = try BalanceParser.parse(data: Fixtures.data("balance-usd.json"))
        #expect(outcome == .ok(Balance(
            total: decimal("12.43"),
            granted: decimal("2.43"),
            toppedUp: decimal("10.00"),
            isAvailable: true
        )))
    }

    @Test func picksUSDEntryWhenCNYComesFirst() throws {
        let outcome = try BalanceParser.parse(data: Fixtures.data("balance-usd-and-cny.json"))
        guard case .ok(let balance) = outcome else {
            Issue.record("expected ok, got \(outcome)")
            return
        }
        #expect(balance.total == decimal("12.43"))
        #expect(balance.granted == decimal("2.43"))
        #expect(balance.toppedUp == decimal("10.00"))
    }

    @Test func cnyOnlyIsUnavailable() throws {
        let outcome = try BalanceParser.parse(data: Fixtures.data("balance-cny-only.json"))
        #expect(outcome == .unavailable)
    }

    @Test func zeroBalance() throws {
        let outcome = try BalanceParser.parse(data: Fixtures.data("balance-zero.json"))
        guard case .ok(let balance) = outcome else {
            Issue.record("expected ok, got \(outcome)")
            return
        }
        #expect(balance.total == 0)
        #expect(balance.granted == 0)
        #expect(balance.toppedUp == 0)
        #expect(balance.isAvailable == false)
    }

    @Test func malformedBodyThrowsParsing() {
        #expect(throws: DeepSeekError.parsing) {
            try BalanceParser.parse(data: Data("not json".utf8))
        }
    }

    @Test func missingBalanceInfosThrowsParsing() {
        #expect(throws: DeepSeekError.parsing) {
            try BalanceParser.parse(data: Data(#"{"is_available": true}"#.utf8))
        }
    }

    @Test func nonNumericTotalThrowsParsing() {
        let body = Data(#"{"is_available": true, "balance_infos": [{"currency": "USD", "total_balance": "n/a", "granted_balance": "0", "topped_up_balance": "0"}]}"#.utf8)
        #expect(throws: DeepSeekError.parsing) {
            try BalanceParser.parse(data: body)
        }
    }

    @Test func decimalStringParsing() {
        #expect(BalanceParser.decimal("12.43") == decimal("12.43"))
        #expect(BalanceParser.decimal(" 10.00 ") == decimal("10.00"))
        #expect(BalanceParser.decimal("") == nil)
        #expect(BalanceParser.decimal("   ") == nil)
        #expect(BalanceParser.decimal("abc") == nil)
    }

    @Test func thresholdComparisonIsExact() {
        let threshold = decimal("10")
        #expect(decimal("9.99") < threshold)
        #expect(!(decimal("10.00") < threshold))
        #expect(!(decimal("10.01") < threshold))
    }
}
