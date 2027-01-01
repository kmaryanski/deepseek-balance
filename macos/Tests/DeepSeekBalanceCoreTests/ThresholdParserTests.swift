import Foundation
import Testing
@testable import DeepSeekBalanceCore

@Suite struct ThresholdParserTests {
    private func decimal(_ string: String) -> Decimal {
        Decimal(string: string, locale: Locale(identifier: "en_US_POSIX"))!
    }

    @Test func acceptsDotAndCommaAsDecimalSeparator() {
        #expect(ThresholdParser.parse("10.50") == decimal("10.50"))
        #expect(ThresholdParser.parse("10,50") == decimal("10.50"))
        #expect(ThresholdParser.parse("10,5") == decimal("10.5"))
        #expect(ThresholdParser.parse("10.5") == decimal("10.5"))
        #expect(ThresholdParser.parse(" 7 ") == decimal("7"))
    }

    @Test func acceptsLeadingDollarAndWhitespace() {
        #expect(ThresholdParser.parse("$12,25") == decimal("12.25"))
        #expect(ThresholdParser.parse(" $ 12.25 ") == decimal("12.25"))
    }

    @Test func acceptsGroupingWhenBothSeparatorsArePresent() {
        #expect(ThresholdParser.parse("1,234.56") == decimal("1234.56"))
        #expect(ThresholdParser.parse("1.234,56") == decimal("1234.56"))
    }

    @Test func zeroIsValid() {
        #expect(ThresholdParser.parse("0") == decimal("0"))
        #expect(ThresholdParser.parse("0,00") == decimal("0"))
    }

    @Test func rejectsInvalidInput() {
        #expect(ThresholdParser.parse("") == nil)
        #expect(ThresholdParser.parse("   ") == nil)
        #expect(ThresholdParser.parse("$") == nil)
        #expect(ThresholdParser.parse("abc") == nil)
        #expect(ThresholdParser.parse("10,5,3") == nil)
        #expect(ThresholdParser.parse("10.5.3") == nil)
        #expect(ThresholdParser.parse("-5") == nil)
        #expect(ThresholdParser.parse(".") == nil)
        #expect(ThresholdParser.parse("1e3") == nil)
    }
}
