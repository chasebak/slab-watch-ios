import XCTest
@testable import SlabCore

// LabelParser on MADE-UP label text only (pieces + boxes laid out like a PSA front label, in a whole-slab photo
// or in a label-only photo). No real cert, card or price.
final class LabelParserTests: XCTestCase {
    // A PSA label: left lines at x 0.12, right column at x 0.72-0.84, rows 0.025 apart from `top`;
    // `scale` 1 = a whole-slab photo (label at the top), 6 = a photo of the label alone.
    func psaLabel(left: [String], cardNo: String?, gradeWord: String?, gradeNumber: String?, cert: String?,
                  top: Double = 0.07, scale: Double = 1, mark: Bool = true) -> [TextPiece] {
        let row = 0.025 * scale
        let height = 0.02 * scale
        var pieces: [TextPiece] = []
        var index = 0
        for line in left {
            let width = 0.012 * Double(line.count)
            pieces.append(TextPiece(line, x: 0.12, y: top + Double(index) * row, width: width, height: height))
            index += 1
        }
        if let number = cardNo {
            pieces.append(TextPiece(number, x: 0.78, y: top, width: 0.1, height: height))
        }
        if let word = gradeWord {
            pieces.append(TextPiece(word, x: 0.72, y: top + row, width: 0.16, height: height))
        }
        if let number = gradeNumber {
            pieces.append(TextPiece(number, x: 0.83, y: top + 2 * row, width: 0.045, height: height))
        }
        if mark {
            pieces.append(TextPiece("PSA", x: 0.44, y: top + 3.2 * row, width: 0.09, height: height))
        }
        if let digits = cert {
            pieces.append(TextPiece(digits, x: 0.67, y: top + 3 * row, width: 0.21, height: height))
        }
        // some card text further down the slab (attack names, numbers): must be ignored
        pieces.append(TextPiece("MADE UP ATTACK 120", x: 0.2, y: top + 12 * row, width: 0.5, height: height))
        pieces.append(TextPiece("MINT", x: 0.7, y: top + 14 * row, width: 0.1, height: height))
        return pieces
    }

    func testAnEnglishLabel() {
        let pieces = psaLabel(left: ["2023 POKEMON MADE UP SET EN", "MADE UP PIKACHU ex", "ILLUSTRATION RARE"],
                              cardNo: "#025", gradeWord: "GEM MT", gradeNumber: "10", cert: "90000099")
        let reading = LabelParser.read(pieces)
        XCTAssertEqual(reading.grader, "PSA")
        XCTAssertEqual(reading.cardName, "Made Up Pikachu ex")
        XCTAssertEqual(reading.cardNo, "025", "leading zeros kept")
        XCTAssertEqual(reading.grade, "10")
        XCTAssertEqual(reading.cert, "90000099")
        XCTAssertEqual(reading.setLine, "2023 POKEMON MADE UP SET EN")
        XCTAssertFalse(reading.isJapanese)
    }

    func testAJapaneseLabel() {
        let pieces = psaLabel(left: ["2024 POKEMON MU1 JP", "MADE UP EEVEE", "ART RARE"],
                              cardNo: "#078", gradeWord: "GEM MT", gradeNumber: "10", cert: "90000098")
        XCTAssertEqual(LabelParser.read(pieces).cardName, "Made Up Eevee (JP)")
        let older = psaLabel(left: ["2021 POKEMON JPN.MADEUP", "FA/MADE UP VULPIX V", "MADE UP CLIMAX"],
                             cardNo: "#188", gradeWord: "GEM MT", gradeNumber: "10", cert: "90000097")
        XCTAssertEqual(LabelParser.read(older).cardName, "FA/Made Up Vulpix V (JP)", "FA/ and V kept as printed")
    }

    func testANameReadAsTwoPiecesOnOneLine() {
        var pieces = psaLabel(left: ["2019 POKEMON MADE UP", "", "MADE UP TINS"],
                              cardNo: "#007", gradeWord: "MINT", gradeNumber: "9", cert: "90000096")
        pieces.append(TextPiece("MADE UP &", x: 0.12, y: 0.0952, width: 0.12, height: 0.02))
        pieces.append(TextPiece("CHARZRD.GX", x: 0.26, y: 0.0948, width: 0.14, height: 0.02))
        let reading = LabelParser.read(pieces)
        XCTAssertEqual(reading.cardName, "Made Up & Charzrd.GX", "joined left to right; GX kept after the dot")
        XCTAssertEqual(reading.grade, "9")
    }

    func testEraRulesForEX() {
        let xyEra = psaLabel(left: ["2014 POKEMON XY MADE UP", "M MADE UP EX", "HOLO"],
                             cardNo: "#013", gradeWord: "GEM MT", gradeNumber: "10", cert: "90000095")
        XCTAssertEqual(LabelParser.read(xyEra).cardName, "M Made Up EX", "2011-2016 prints EX")
        let svEra = psaLabel(left: ["2025 POKEMON MADE UP EN", "MEGA MADE UP X EX", ""],
                             cardNo: "#013", gradeWord: "MINT", gradeNumber: "9", cert: "90000094")
        XCTAssertEqual(LabelParser.read(svEra).cardName, "Mega Made Up X ex")
    }

    func testAVarietyLineAndHyphens() {
        let first = psaLabel(left: ["1999 POKEMON MADE UP", "MADE UP TENTACOOL", "1ST EDITION"],
                             cardNo: "#56", gradeWord: "MINT", gradeNumber: "9", cert: "60000001")
        let reading = LabelParser.read(first)
        XCTAssertEqual(reading.cardName, "Made Up Tentacool 1st Edition")
        XCTAssertEqual(reading.cardNo, "56")
        XCTAssertEqual(reading.cert, "60000001", "an 8-digit cert")
        let holo = psaLabel(left: ["1996 P.M. JAPANESE MADE UP", "MADE UP - HOLO", ""],
                            cardNo: "#SV042", gradeWord: "NM-MT", gradeNumber: "8", cert: "60000002")
        let holoReading = LabelParser.read(holo)
        XCTAssertEqual(holoReading.cardName, "Made Up-Holo (JP)")
        XCTAssertEqual(holoReading.cardNo, "SV042")
        XCTAssertEqual(holoReading.grade, "8")
    }

    func testHalfGradesQualifiersAndChecks() {
        let half = psaLabel(left: ["2020 POKEMON MADE UP", "MADE UP RAIKOU", "MADE UP VOLTAGE"],
                            cardNo: "#050", gradeWord: "NM-MT+", gradeNumber: "8.5", cert: "90000093")
        XCTAssertEqual(LabelParser.read(half).grade, "8.5")
        let qualified = psaLabel(left: ["2020 POKEMON MADE UP", "MADE UP RAIKOU", ""],
                                 cardNo: "#050", gradeWord: "NM-MT OC", gradeNumber: "8", cert: "90000092")
        XCTAssertEqual(LabelParser.read(qualified).grade, "8 OC")
        let clash = psaLabel(left: ["2020 POKEMON MADE UP", "MADE UP RAIKOU", ""],
                             cardNo: "#050", gradeWord: "MINT", gradeNumber: "10", cert: "90000091")
        XCTAssertEqual(LabelParser.read(clash).grade, "", "words and number disagree: left empty")
        let noNumber = psaLabel(left: ["2020 POKEMON MADE UP", "MADE UP RAIKOU", ""],
                                cardNo: "#050", gradeWord: "GEM MT", gradeNumber: nil, cert: "90000090")
        XCTAssertEqual(LabelParser.read(noNumber).grade, "10", "GEM MT is always 10")
        let unsure = psaLabel(left: ["2020 POKEMON MADE UP", "MADE UP RAIKOU", ""],
                              cardNo: "#050", gradeWord: "NM-MT", gradeNumber: nil, cert: "90000089")
        XCTAssertEqual(LabelParser.read(unsure).grade, "", "NM-MT could be 8 or 8.5: left empty")
    }

    func testAGradeNumberJoinedToTheVarietyLine() {
        var pieces = psaLabel(left: ["2025 POKEMON MADE UP EN", "MADE UP GOTHITA"],
                              cardNo: "#211", gradeWord: "GEM MT", gradeNumber: nil, cert: "90000088")
        pieces.append(TextPiece("MADE UP STICKER COLLECTION 10", x: 0.12, y: 0.12, width: 0.76, height: 0.02))
        let reading = LabelParser.read(pieces)
        XCTAssertEqual(reading.grade, "10")
        XCTAssertEqual(reading.cardName, "Made Up Gothita")
    }

    func testAVarietyEndingInANumberIsNotAGrade() {
        var pieces = psaLabel(left: ["2026 POKEMON MADE UP EN", "MADE UP CHARMANDER"],
                              cardNo: "#038", gradeWord: "GEM MT", gradeNumber: nil, cert: "90000087")
        pieces.append(TextPiece("MADE UP PARTNER COLL SER 1", x: 0.12, y: 0.12, width: 0.66, height: 0.02))
        XCTAssertEqual(LabelParser.read(pieces).grade, "10", "the 1 ends before the grade column's middle")
    }

    func testALabelOnlyPhoto() {
        let pieces = psaLabel(left: ["2024 POKEMON MU1 JP", "MADE UP PIPLUP", "ART RARE"],
                              cardNo: "# 085", gradeWord: "GEM MT", gradeNumber: "10", cert: "90000086",
                              top: 0.1, scale: 6.5)
        let reading = LabelParser.read(pieces)
        XCTAssertEqual(reading.cardName, "Made Up Piplup (JP)")
        XCTAssertEqual(reading.cardNo, "085")
        XCTAssertEqual(reading.grade, "10")
        XCTAssertEqual(reading.cert, "90000086")
        XCTAssertEqual(reading.grader, "PSA")
    }

    func testABlurryReadLeavesFieldsEmpty() {
        // no name line, no grade number, no cert, no card number, no PSA mark
        let pieces = psaLabel(left: ["2023 POKEMON MADE UP"], cardNo: nil, gradeWord: "NM-MT", gradeNumber: nil,
                              cert: nil, mark: false)
        let reading = LabelParser.read(pieces)
        XCTAssertEqual(reading.cardName, "")
        XCTAssertEqual(reading.cardNo, "")
        XCTAssertEqual(reading.grade, "")
        XCTAssertEqual(reading.cert, "")
        XCTAssertEqual(reading.grader, "", "no cert and no mark: not sure it is PSA")
        let nothing = LabelParser.read([TextPiece("MADE UP SMUDGE", x: 0.1, y: 0.1, width: 0.3, height: 0.02)])
        XCTAssertTrue(nothing.isEmpty)
        let cutCert = psaLabel(left: ["2023 POKEMON MADE UP", "MADE UP MEW", ""], cardNo: "#151",
                               gradeWord: "GEM MT", gradeNumber: "10", cert: "9000")
        XCTAssertEqual(LabelParser.read(cutCert).cert, "", "a cut-off cert is not a cert")
    }

    func testOtherGradersOnlyGiveTheGraderAndTheCert() {
        let cgc = [TextPiece("CGC", x: 0.1, y: 0.05, width: 0.1, height: 0.03),
                   TextPiece("PRISTINE 10", x: 0.6, y: 0.05, width: 0.25, height: 0.03),
                   TextPiece("MADE UP CARD NAME", x: 0.1, y: 0.1, width: 0.4, height: 0.03),
                   TextPiece("4000000001", x: 0.6, y: 0.1, width: 0.25, height: 0.03)]
        let reading = LabelParser.read(cgc)
        XCTAssertEqual(reading.grader, "CGC")
        XCTAssertEqual(reading.cert, "4000000001")
        XCTAssertEqual(reading.cardName, "")
        XCTAssertEqual(reading.grade, "")
        let beckett = [TextPiece("BECKETT", x: 0.1, y: 0.05, width: 0.2, height: 0.03),
                       TextPiece("0001234567", x: 0.6, y: 0.05, width: 0.25, height: 0.03),
                       TextPiece("0001234568", x: 0.6, y: 0.1, width: 0.25, height: 0.03)]
        let unsure = LabelParser.read(beckett)
        XCTAssertEqual(unsure.grader, "BGS")
        XCTAssertEqual(unsure.cert, "", "two different numbers: no cert")
        let both = [TextPiece("CGC", x: 0.1, y: 0.05, width: 0.1, height: 0.03),
                    TextPiece("SGC", x: 0.5, y: 0.05, width: 0.1, height: 0.03)]
        XCTAssertEqual(LabelParser.read(both).grader, "", "two grader words: not clear")
    }

    func testNameWordRules() {
        XCTAssertEqual(LabelParser.formatName("HO-OH", year: 2001, variety: "", japanese: false), "Ho-Oh")
        XCTAssertEqual(LabelParser.formatName("MR. MIME", year: 1999, variety: "", japanese: false), "Mr. Mime")
        XCTAssertEqual(LabelParser.formatName("ETHAN'S MADEUP", year: 2025, variety: "", japanese: false),
                       "Ethan's Madeup")
        XCTAssertEqual(LabelParser.formatName("MADE UP VMAX", year: 2021, variety: "", japanese: false),
                       "Made Up VMAX")
        XCTAssertEqual(LabelParser.formatName("MADE UP VSTAR", year: 2022, variety: "", japanese: true),
                       "Made Up VSTAR (JP)")
        XCTAssertEqual(LabelParser.formatName("MADE UP LV.X", year: 2008, variety: "", japanese: false),
                       "Made Up LV.X")
        XCTAssertEqual(LabelParser.formatName("FLABEBE", year: 2016, variety: "POKEKYUN COLL-1ST ED.",
                                              japanese: true), "Flabebe 1st Edition (JP)")
    }
}

// "Read label" filling the new-slab form: only empty boxes, and nothing on a cert mismatch.
final class LabelFillTests: XCTestCase {
    func madeUpReading(cert: String) -> LabelReading {
        var reading = LabelReading()
        reading.grader = "PSA"
        reading.cardName = "Made Up Pikachu ex"
        reading.cardNo = "025"
        reading.grade = "10"
        reading.cert = cert
        return reading
    }

    func testOnlyEmptyBoxesAreFilled() {
        let boxes = LabelFill.Boxes(cert: "90000099", grader: "PSA", graderChosen: false, cardName: "Typed Name",
                                    cardNo: "", grade: "")
        let result = LabelFill.apply(madeUpReading(cert: "90000099"), to: boxes)
        XCTAssertEqual(result.problem, "")
        XCTAssertEqual(result.boxes.cardName, "Typed Name", "a typed box is never overwritten")
        XCTAssertEqual(result.boxes.cardNo, "025")
        XCTAssertEqual(result.boxes.grade, "10")
        XCTAssertEqual(result.filled, ["Grader: PSA", "Card #: 025", "Grade: 10"])
        XCTAssertEqual(result.keptAsTyped, ["Card name"])
    }

    func testACertMismatchFillsNothing() {
        let boxes = LabelFill.Boxes(cert: "90000096", grader: "PSA", graderChosen: false, cardName: "",
                                    cardNo: "", grade: "")
        let result = LabelFill.apply(madeUpReading(cert: "90000097"), to: boxes)
        XCTAssertEqual(result.problem, "This label says cert 90000097. You scanned 90000096.")
        XCTAssertEqual(result.boxes, boxes)
        XCTAssertTrue(result.filled.isEmpty)
    }

    func testAChosenGraderStaysAndAnEmptyCertIsFilled() {
        let boxes = LabelFill.Boxes(cert: "", grader: "CGC", graderChosen: true, cardName: "", cardNo: "", grade: "")
        let result = LabelFill.apply(madeUpReading(cert: "90000097"), to: boxes)
        XCTAssertEqual(result.boxes.grader, "CGC")
        XCTAssertEqual(result.boxes.cert, "90000097")
        XCTAssertEqual(result.keptAsTyped, ["Grader"])
    }

    func testNothingReadSaysSo() {
        let boxes = LabelFill.Boxes(cert: "90000099", grader: "PSA", graderChosen: false, cardName: "",
                                    cardNo: "", grade: "")
        let result = LabelFill.apply(LabelReading(), to: boxes)
        XCTAssertTrue(result.problem.hasPrefix("Nothing could be read"))
        XCTAssertEqual(result.boxes, boxes)
    }
}

// Text recognition joins and misreads that the parser undoes (made-up text).
final class LabelReadQuirksTests: XCTestCase {
    func testANameJoinedToTheGradeWords() {
        let pieces = [TextPiece("2024 POKEMON MU1 JP", x: 0.12, y: 0.30, width: 0.47, height: 0.08),
                      TextPiece("MADE UP URSALUNA ex GEM MT", x: 0.12, y: 0.40, width: 0.76, height: 0.09),
                      TextPiece("SPECIAL ART RARE", x: 0.12, y: 0.50, width: 0.38, height: 0.09),
                      TextPiece("#225", x: 0.78, y: 0.30, width: 0.10, height: 0.10),
                      TextPiece("10", x: 0.84, y: 0.52, width: 0.04, height: 0.07),
                      TextPiece("90000085", x: 0.68, y: 0.61, width: 0.20, height: 0.07)]
        let reading = LabelParser.read(pieces)
        XCTAssertEqual(reading.cardName, "Made Up Ursaluna ex (JP)")
        XCTAssertEqual(reading.grade, "10")
        XCTAssertEqual(reading.cert, "90000085")
        XCTAssertEqual(reading.cardNo, "225")
    }

    func testAnOReadForAZeroInTheCardNumber() {
        XCTAssertEqual(LabelParser.zerosForOs("O38"), "038")
        XCTAssertEqual(LabelParser.zerosForOs("SV42"), "SV42", "real letters stay")
        XCTAssertEqual(LabelParser.zerosForOs("TGO1"), "TGO1", "other letters: left as read")
    }

    func testAnExInANameIsNotSplitOff() {
        let pieces = [TextPiece("2025 POKEMON MADE UP EN", x: 0.12, y: 0.07, width: 0.47, height: 0.02),
                      TextPiece("MADE UP LONG NAME ex", x: 0.12, y: 0.10, width: 0.66, height: 0.02),
                      TextPiece("#163", x: 0.79, y: 0.07, width: 0.1, height: 0.02),
                      TextPiece("GEM MT", x: 0.72, y: 0.10, width: 0.16, height: 0.02),
                      TextPiece("10", x: 0.84, y: 0.125, width: 0.045, height: 0.02),
                      TextPiece("90000084", x: 0.67, y: 0.15, width: 0.21, height: 0.02)]
        XCTAssertEqual(LabelParser.read(pieces).cardName, "Made Up Long Name ex")
    }
}
