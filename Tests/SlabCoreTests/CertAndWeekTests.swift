import XCTest
@testable import SlabCore

// Made-up certs only.
final class CertCleanerTests: XCTestCase {
    func testCleanCertVectors() {
        XCTAssertEqual(CertCleaner.cleanCert("900012345"), "900012345")
        XCTAssertEqual(CertCleaner.cleanCert(" 900012345 \n"), "900012345")
        XCTAssertEqual(CertCleaner.cleanCert(String(900012345)), "900012345")
        XCTAssertEqual(CertCleaner.cleanCert("'900012345"), "900012345")
        XCTAssertEqual(CertCleaner.cleanCert("https://example.test/cert/900012345"), "900012345")
        XCTAssertEqual(CertCleaner.cleanCert("https://example.test/cert/900012345/psa"), "900012345")
        XCTAssertEqual(CertCleaner.cleanCert("PSA900012345"), "900012345")
        XCTAssertEqual(CertCleaner.cleanCert("12345678"), "12345678")
        XCTAssertEqual(CertCleaner.cleanCert(""), "")
        XCTAssertEqual(CertCleaner.cleanCert(nil), "")
        XCTAssertNil(CertCleaner.cleanCert("hello"))
        XCTAssertNil(CertCleaner.cleanCert("12 34"))
        XCTAssertNil(CertCleaner.cleanCert("1234567890123"))
        XCTAssertNil(CertCleaner.cleanCert("900012345 900012346"))
    }

    func testTheEightToTenDigitRule() {
        XCTAssertEqual(CertCleaner.clean("90000001"), .cert("90000001"))
        XCTAssertEqual(CertCleaner.clean("9000000123"), .cert("9000000123"))
        XCTAssertEqual(CertCleaner.clean("9000001"), .tooShort("9000001"), "7 digits pass cleanCert_ but not the rule")
        XCTAssertEqual(CertCleaner.clean("123"), .tooShort("123"))
        XCTAssertEqual(CertCleaner.clean(""), .empty)
        XCTAssertEqual(CertCleaner.clean("hello"), .rejected("No numbers in it"))
        XCTAssertEqual(CertCleaner.clean("12 34"), .rejected("More than one number in it"))
        XCTAssertEqual(CertCleaner.clean("1234567890123"), .rejected("13 digits is too long"))
        XCTAssertEqual(CertCleaner.clean("https://example.test/cert/90000001"), .cert("90000001"))
    }

    func testOneDigitShortIsOfferedOnlyWhenItMatchesTheList() {
        let known: Set<String> = ["190000007", "90000001"]
        XCTAssertEqual(CertCleaner.suggestion(forShort: "90000007", knownCerts: known), "190000007")
        XCTAssertNil(CertCleaner.suggestion(forShort: "90000008", knownCerts: known), "no match, no offer")
        XCTAssertNil(CertCleaner.suggestion(forShort: "90000001", knownCerts: known), "the read itself is known")
        XCTAssertEqual(CertCleaner.suggestion(forShort: "0000001", knownCerts: ["10000001"]), "10000001")
    }

    func testTheSameCertWithinThreeSecondsIsIgnored() {
        var guardian = RepeatGuard()
        let start = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertTrue(guardian.accept("90000001", at: start))
        XCTAssertFalse(guardian.accept("90000001", at: start.addingTimeInterval(2.9)))
        XCTAssertTrue(guardian.accept("90000002", at: start.addingTimeInterval(3.0)))
        XCTAssertTrue(guardian.accept("90000001", at: start.addingTimeInterval(3.1)))
        XCTAssertTrue(guardian.accept("90000001", at: start.addingTimeInterval(6.2)))
    }
}

final class WeekTests: XCTestCase {
    func testDayTextRoundTrip() {
        XCTAssertEqual(DayDate("2026-11-30")?.text, "2026-11-30")
        XCTAssertNil(DayDate("2026-02-30"))
        XCTAssertNil(DayDate("11/30/2026"))
        XCTAssertEqual(DayDate("2028-02-29")?.text, "2028-02-29")
        XCTAssertEqual(DayDate("1970-01-01")?.dayNumber, 0)
        XCTAssertEqual(DayDate(dayNumber: 20_422).text, "2025-11-30")
    }

    func testWeekdays() {
        XCTAssertEqual(DayDate("2026-11-30")?.weekday, 1, "a Monday")
        XCTAssertEqual(DayDate("2026-12-01")?.weekday, 2, "a Tuesday")
        XCTAssertEqual(DayDate("1970-01-01")?.weekday, 4, "a Thursday")
    }

    func testWeeksRunTuesdayToMonday() throws {
        let monday = try XCTUnwrap(DayDate("2026-11-30"))
        XCTAssertEqual(Week.start(of: monday).text, "2026-11-24")
        XCTAssertEqual(Week.end(of: monday).text, "2026-11-30")
        let tuesday = try XCTUnwrap(DayDate("2026-12-01"))
        XCTAssertEqual(Week.start(of: tuesday).text, "2026-12-01")
        XCTAssertEqual(Week.end(of: tuesday).text, "2026-12-07")
        XCTAssertTrue(Week.contains(try XCTUnwrap(DayDate("2026-11-24")), weekOf: monday))
        XCTAssertFalse(Week.contains(try XCTUnwrap(DayDate("2026-11-23")), weekOf: monday))
        XCTAssertFalse(Week.contains(try XCTUnwrap(DayDate("2026-12-01")), weekOf: monday))
        // across a year end
        let newYear = try XCTUnwrap(DayDate("2027-01-01"))
        XCTAssertEqual(Week.start(of: newYear).text, "2026-12-29")
    }
}
