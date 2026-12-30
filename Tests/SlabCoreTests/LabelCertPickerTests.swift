import XCTest
@testable import SlabCore

// Picking the cert out of the label text the live camera sees. Every block below is MADE UP, in the shapes
// Apple's scanner returns (a block is one item's text; lines inside it are joined by line breaks).
final class LabelCertPickerTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_000_000)

    // ---------- one look ----------

    func testTheWholeLabelInOneBlock() {
        let block = "2024 POKEMON MADE UP JPN.\n#180\nMADE UP EEVEE\nNM-MT\nART RARE\n8\n900012345"
        XCTAssertEqual(LabelCertPicker.look([block]), .one("900012345"))
        // the old rule refused this very block: the reason the camera was silent
        XCTAssertEqual(CertCleaner.clean(block), .rejected("More than one number in it"))
    }

    func testTheLabelSplitInTwoOrThree() {
        let left = "2024 POKEMON MADE UP JPN.\nMADE UP EEVEE\nART RARE"
        let right = "#180\nNM-MT\n8"
        let cert = "900012345"
        XCTAssertEqual(LabelCertPicker.look([left, right, cert]), .one("900012345"))
        XCTAssertEqual(LabelCertPicker.look([left, right + "\n" + cert]), .one("900012345"))
    }

    func testTheCertGluedToTheGradeBySpaceOrLineBreak() {
        XCTAssertEqual(LabelCertPicker.look(["MADE UP PREM.COLL. 8 900012345"]), .one("900012345"))
        XCTAssertEqual(LabelCertPicker.look(["GEM MT\n10\n90001234"]), .one("90001234"))
        XCTAssertEqual(LabelCertPicker.look(["GEM MT 10 90001234"]), .one("90001234"))
    }

    func testAGradeGluedWithNoSpaceOnAPSALabelIsNeverACert() {
        // "8" + a 9-digit cert read as one 10-digit number: PSA certs are 9 digits at most, so no read
        XCTAssertEqual(LabelCertPicker.look(["PSA NM-MT 8900012345"]), .labelNoCert)
        // a 10-digit cert on a label that does not say PSA is a candidate (CGC / BGS certs are 10 digits)
        XCTAssertEqual(LabelCertPicker.look(["CGC\nGEM MINT 10\n9000012345"]), .one("9000012345"))
    }

    func testACardNumberLineAndYearsAreNeverCandidates() {
        XCTAssertEqual(LabelCertPicker.look(["#180"]), .labelNoCert)
        XCTAssertEqual(LabelCertPicker.look(["2024 POKEMON MADE UP\n#180 NM-MT 8"]), .labelNoCert)
    }

    func testTheCardsOwnPrintIsNotALabel() {
        let card = ["HP 120", "Fire Fang 30", "Made Up Charizard ex", "Illus. Made Up 001/165"]
        XCTAssertEqual(LabelCertPicker.look(card), .nothing)
        // the card's print next to a label: the label's cert is the read
        var withLabel = card
        withLabel.append("NM-MT\n8\n900012345")
        XCTAssertEqual(LabelCertPicker.look(withLabel), .one("900012345"))
    }

    func testPricesDatesAndLongerNumbersAreNotCandidates() {
        XCTAssertEqual(LabelCertPicker.look(["$123456789"]), .nothing)
        XCTAssertEqual(LabelCertPicker.look(["$ 123456789"]), .nothing)
        XCTAssertEqual(LabelCertPicker.look(["1234567.89"]), .nothing)
        XCTAssertEqual(LabelCertPicker.look(["2024-12345678"]), .nothing)
        XCTAssertEqual(LabelCertPicker.look(["900012345678901"]), .nothing)
        XCTAssertEqual(LabelCertPicker.look(["GEM MT 10\n1234567890123"]), .labelNoCert)
    }

    func testTwoLabelsInViewGiveNoRead() {
        let first = "GEM MT\n10\n900012345"
        let second = "NM-MT\n8\n900054321"
        XCTAssertEqual(LabelCertPicker.look([first, second]), .twoCerts(["900012345", "900054321"]))
        // the same cert in two blocks (the scanner saw it twice) is still one
        XCTAssertEqual(LabelCertPicker.look([first, "900012345"]), .one("900012345"))
    }

    func testSevenAndElevenDigitsSayWhy() {
        XCTAssertEqual(LabelCertPicker.look(["NM-MT\n8\n9000123"]),
                       .nearMiss("Read 9000123: 7 digits. A cert has 8 to 10."))
        XCTAssertEqual(LabelCertPicker.look(["90001234567"]),
                       .nearMiss("Read 90001234567: 11 digits is too long. A cert has 8 to 10 digits."))
        // on the card's own print a 7-digit number says nothing
        XCTAssertEqual(LabelCertPicker.look(["Made Up Pokemon 9000123"]), .nothing)
    }

    func testANumberOnTheCardIsTakenOnlyWhenNothingOnALabelIs() {
        // a lone number inside other text, no label words: a candidate (it still has to pass the confirmation)
        XCTAssertEqual(LabelCertPicker.look(["Made Up Promo 900012345"]), .one("900012345"))
        // a label's cert wins over a number in the card's print
        XCTAssertEqual(LabelCertPicker.look(["Made Up Promo 900099999", "MINT 9 900012345"]), .one("900012345"))
    }

    // ---------- looks in a row ----------

    func testThreeLooksInARowMakeARead() {
        var steady = CertSteadiness()
        let look = LabelCertPicker.Look.one("900012345")
        XCTAssertEqual(steady.add(look, at: now), .holdSteady)
        XCTAssertEqual(steady.add(look, at: now.addingTimeInterval(0.1)), .holdSteady)
        XCTAssertEqual(steady.add(look, at: now.addingTimeInterval(0.2)), .read("900012345"))
        // still in view: not read again
        XCTAssertEqual(steady.add(look, at: now.addingTimeInterval(0.3)), .holdSteady)
        XCTAssertEqual(steady.add(look, at: now.addingTimeInterval(0.9)), .holdSteady)
    }

    func testDigitsChangingBetweenLooksStartTheCountAgain() {
        var steady = CertSteadiness()
        XCTAssertEqual(steady.add(.one("900012345"), at: now), .holdSteady)
        XCTAssertEqual(steady.add(.one("900012345"), at: now), .holdSteady)
        XCTAssertEqual(steady.add(.one("900012346"), at: now), .holdSteady, "one digit read differently")
        XCTAssertEqual(steady.add(.one("900012345"), at: now), .holdSteady)
        XCTAssertEqual(steady.add(.one("900012345"), at: now), .holdSteady)
        XCTAssertEqual(steady.add(.one("900012345"), at: now), .read("900012345"))
    }

    func testAnyOtherLookBreaksTheRow() {
        var steady = CertSteadiness()
        _ = steady.add(.one("900012345"), at: now)
        _ = steady.add(.one("900012345"), at: now)
        XCTAssertEqual(steady.add(.labelNoCert, at: now), .labelNoCert)
        XCTAssertEqual(steady.add(.one("900012345"), at: now), .holdSteady)
        XCTAssertEqual(steady.add(.twoCerts(["900012345", "900054321"]), at: now), .twoCerts)
        XCTAssertEqual(steady.add(.nothing, at: now), .hint)
        XCTAssertEqual(steady.add(.nearMiss("x"), at: now), .refusal("x"))
    }

    func testTheSameCertIsReadAgainOnlyAfterItWasOutOfView() {
        var steady = CertSteadiness()
        let look = LabelCertPicker.Look.one("900012345")
        _ = steady.add(look, at: now)
        _ = steady.add(look, at: now)
        XCTAssertEqual(steady.add(look, at: now), .read("900012345"))
        _ = steady.add(.nothing, at: now.addingTimeInterval(0.5))
        // back after only a moment (the scanner lost it for a frame): not again
        XCTAssertEqual(steady.add(look, at: now.addingTimeInterval(0.6)), .holdSteady)
        // out of view for 2 s, then shown again: three new looks read it again
        _ = steady.add(.nothing, at: now.addingTimeInterval(1.0))
        XCTAssertEqual(steady.add(look, at: now.addingTimeInterval(3.0)), .holdSteady)
        XCTAssertEqual(steady.add(look, at: now.addingTimeInterval(3.1)), .holdSteady)
        XCTAssertEqual(steady.add(look, at: now.addingTimeInterval(3.2)), .read("900012345"))
    }

    func testTheLineIsNeverSilent() {
        let hint = "Point the camera at a slab"
        XCTAssertEqual(LabelCertPicker.words(.hint, hint: hint), hint)
        XCTAssertEqual(LabelCertPicker.words(.labelNoCert, hint: hint),
                       "I can see the label but not the cert number yet. Hold steady, a hand's length away.")
        XCTAssertEqual(LabelCertPicker.words(.twoCerts, hint: hint), "Two cert numbers in view: show one slab")
        XCTAssertEqual(LabelCertPicker.words(.refusal("Read 9000123: 7 digits. A cert has 8 to 10."), hint: hint),
                       "Read 9000123: 7 digits. A cert has 8 to 10.")
        XCTAssertFalse(LabelCertPicker.words(.holdSteady, hint: hint).isEmpty)
    }

    // ---------- the line changes at most twice a second ----------

    func testTheLineDoesNotFlicker() {
        var pacer = StatusPacer(shown: "hint")
        XCTAssertEqual(pacer.offer("label", at: now), "label")
        XCTAssertEqual(pacer.offer("two", at: now.addingTimeInterval(0.2)), "label", "too soon: waits")
        XCTAssertEqual(pacer.waiting, "two")
        XCTAssertEqual(pacer.flush(at: now.addingTimeInterval(0.3)), "label")
        XCTAssertEqual(pacer.flush(at: now.addingTimeInterval(0.55)), "two")
        XCTAssertEqual(pacer.waiting, "")
        XCTAssertEqual(pacer.offer("two", at: now.addingTimeInterval(0.6)), "two")
        XCTAssertEqual(pacer.offer("label", at: now.addingTimeInterval(1.1)), "label")
    }
}
