import Testing
@testable import Redaction

@Suite("RegexRedactor")
struct RegexRedactionTests {
    // MARK: - Email

    @Test("redacts email address")
    func emailPositive() {
        let (out, subs) = RegexRedactor.redact(text: "email me at tarun@example.com tomorrow")
        #expect(out.contains("[EMAIL]"))
        #expect(!out.contains("tarun@example.com"))
        #expect(subs.contains { $0.original == "tarun@example.com" })
    }

    @Test("plain domain is not redacted")
    func emailNegative() {
        let (out, _) = RegexRedactor.redact(text: "visit apple.com for more info")
        #expect(out.contains("apple.com"))
        #expect(!out.contains("[EMAIL]"))
    }

    // MARK: - Phone

    @Test("redacts US phone number")
    func phoneUS() {
        let (out, _) = RegexRedactor.redact(text: "call me at 415-555-1234")
        #expect(out.contains("[PHONE]"))
        #expect(!out.contains("415-555-1234"))
    }

    @Test("redacts international phone")
    func phoneInternational() {
        let (out, _) = RegexRedactor.redact(text: "reach me at +44 20 7946 0958")
        #expect(out.contains("[PHONE]"))
    }

    @Test("short digit sequence is not redacted as phone")
    func phoneNegative() {
        let (out, _) = RegexRedactor.redact(text: "I have 3 items")
        #expect(out == "I have 3 items")
    }

    // MARK: - SSN

    @Test("redacts SSN")
    func ssnPositive() {
        let (out, _) = RegexRedactor.redact(text: "my SSN is 123-45-6789")
        #expect(out.contains("[SSN]"))
    }

    @Test("year is not redacted as SSN")
    func ssnNegative() {
        let (out, _) = RegexRedactor.redact(text: "the year 2026 was interesting")
        #expect(out == "the year 2026 was interesting")
    }

    // MARK: - Credit Card

    @Test("redacts valid credit card number")
    func creditCardPositive() {
        // Luhn-valid test number
        let (out, _) = RegexRedactor.redact(text: "card: 4532015112830366")
        #expect(out.contains("[CREDIT_CARD]"))
    }

    @Test("Luhn-invalid number is not redacted")
    func creditCardNegative() {
        let (out, _) = RegexRedactor.redact(text: "not a card: 1234567890123456")
        #expect(!out.contains("[CREDIT_CARD]"))
    }

    // MARK: - IP Address

    @Test("redacts IPv4 address")
    func ipv4Positive() {
        let (out, _) = RegexRedactor.redact(text: "server at 192.168.1.42")
        #expect(out.contains("[IP_ADDRESS]"))
    }

    @Test("version number not redacted as IP")
    func ipv4Negative() {
        // "1.2.3" has only 2 dots — won't match the 3-dot IPv4 pattern
        let (out, _) = RegexRedactor.redact(text: "version 1.2.3 released")
        #expect(!out.contains("[IP_ADDRESS]"))
    }

    // MARK: - URL with query params

    @Test("redacts URL with query string")
    func urlPositive() {
        let (out, _) = RegexRedactor.redact(text: "see https://example.com/search?q=secret&token=abc123")
        #expect(out.contains("[URL_WITH_PARAMS]"))
    }

    @Test("plain URL without query params is not redacted")
    func urlNegative() {
        let (out, _) = RegexRedactor.redact(text: "visit https://example.com for docs")
        #expect(!out.contains("[URL_WITH_PARAMS]"))
    }

    // MARK: - Hex token

    @Test("redacts long hex string")
    func hexPositive() {
        let (out, _) = RegexRedactor.redact(text: "token: a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4")
        #expect(out.contains("[HEX_TOKEN]"))
    }

    @Test("short hex word is not redacted")
    func hexNegative() {
        let (out, _) = RegexRedactor.redact(text: "color #ff0000 is red")
        #expect(!out.contains("[HEX_TOKEN]"))
    }

    // MARK: - Luhn

    @Test("luhn validation - valid number")
    func luhnValid() {
        #expect(RegexRedactor.luhn("4532015112830366"))
    }

    @Test("luhn validation - invalid number")
    func luhnInvalid() {
        #expect(!RegexRedactor.luhn("1234567890123456"))
    }
}
