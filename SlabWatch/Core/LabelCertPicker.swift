import Foundation

// The live camera reads the cert printed on a slab's FRONT label.
// The camera hands over the text of every item it sees as BLOCKS (one block can hold several lines of a label:
// "NM-MT\n8\n900012345"). CertCleaner.clean wants one number and nothing else, so a label block never passed it.
// This rule picks the cert out of label text instead, and says in plain words why there is no read yet.
// CertCleaner.clean is unchanged: the gun, typing and barcodes still go through it.
//
// A read is only a candidate: it still goes the way a printed number always went (the app checks it with a
// second read of a still, or asks "Read 123456789 — right?"). Nothing is ever looked up at a grader.
public enum LabelCertPicker {
    // what one look at the camera's items shows
    public enum Look: Equatable {
        case nothing                 // no label text and no cert-sized number
        case labelNoCert             // label words, but no 8 to 10 digit number yet
        case nearMiss(String)        // a 7 or 11 digit number on a label: CertCleaner's plain words for it
        case twoCerts([String])      // two different cert-sized numbers in view (two slabs)
        case one(String)             // exactly one cert candidate
    }

    // PSA certs are 8 or 9 digits today: a 10-digit number on a PSA label is most likely the grade glued to the
    // cert ("8" + "900012345"), so it is never taken as a cert there
    public static let psaLongestCert = 9

    static let graderWords: Set<String> = ["PSA", "CGC", "BGS", "BECKETT", "SGC", "TAG"]
    // grade words, as whole words or pairs of words ("GEM MT", "NM-MT", "PRISTINE"). Short words that a card
    // prints too ("ex" in "Charizard ex", "Good") are left out: they would make the card's own print look like a label.
    static let gradeWords: Set<String> = ["GEM MT", "GEM MINT", "MINT", "MINT+", "NM-MT", "NM-MT+", "NM MT",
                                          "NM/MINT", "NEAR MINT", "EX-MT", "EX-MT+", "EX MT", "VG-EX", "VG-EX+",
                                          "PRISTINE"]
    static let currencySigns: Set<Character> = ["$", "€", "£", "¥"]
    // a character between two digit groups that makes them one bigger number (a price, a date, a phone number)
    static let numberJoiners: Set<Character> = [".", ",", ":", "/", "-"]

    // One look: the text of every text item on screen now.
    public static func look(_ blocks: [String]) -> Look {
        var strong: [String] = []      // from a block that reads like a label, or a block that is only the number
        var weak: [String] = []        // from any other block (the card's own print, a sign behind the slab)
        var nearMiss = ""
        var sawLabel = false
        for block in blocks {
            let kind = kindOf(block)
            if kind == .label {
                sawLabel = true
            }
            let found = numbersIn(block)
            let isPSA = mentionsPSA(block)
            for run in found {
                let size = run.count
                let certSized = size >= CertCleaner.minDigits && size <= CertCleaner.maxDigits
                if certSized && isPSA && size > psaLongestCert {
                    continue
                }
                if certSized {
                    if kind == .other {
                        appendOnce(run, to: &weak)
                    } else {
                        appendOnce(run, to: &strong)
                    }
                    continue
                }
                let almost = size == CertCleaner.minDigits - 1 || size == CertCleaner.maxDigits + 1
                if almost && kind != .other && nearMiss.isEmpty {
                    let result = CertCleaner.clean(run)
                    nearMiss = CertCleaner.refusalWords(raw: run, result: result) ?? ""
                }
            }
        }
        if strong.count >= 2 {
            return .twoCerts(strong)
        }
        if strong.count == 1 {
            return .one(strong[0])
        }
        if weak.count >= 2 {
            return .twoCerts(weak)
        }
        if weak.count == 1 {
            return .one(weak[0])
        }
        if !nearMiss.isEmpty {
            return .nearMiss(nearMiss)
        }
        if sawLabel {
            return .labelNoCert
        }
        return .nothing
    }

    static func appendOnce(_ digits: String, to list: inout [String]) {
        if !list.contains(digits) {
            list.append(digits)
        }
    }

    // ---------- what kind of block ----------

    enum Kind: Equatable {
        case label        // grade words, a grade 1 to 10, "#" and a card number, or a grader's name
        case bareNumber   // nothing but digits and spaces
        case other
    }

    static func kindOf(_ block: String) -> Kind {
        let text = block.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            return .other
        }
        if isBareNumber(text) {
            return .bareNumber
        }
        if readsLikeLabel(text) {
            return .label
        }
        return .other
    }

    static func isBareNumber(_ text: String) -> Bool {
        var digits = 0
        for character in text {
            if character.isASCII && character.isNumber {
                digits += 1
            } else if !character.isWhitespace {
                return false
            }
        }
        return digits > 0
    }

    static func readsLikeLabel(_ text: String) -> Bool {
        let words = wordsOf(text)
        var index = 0
        while index < words.count {
            let word = words[index]
            if graderWords.contains(word) || gradeWords.contains(word) {
                return true
            }
            if index + 1 < words.count {
                let pair = word + " " + words[index + 1]
                if gradeWords.contains(pair) {
                    return true
                }
            }
            if isGradeNumber(word) || isCardNumber(word) {
                return true
            }
            index += 1
        }
        return false
    }

    // the block's words in capitals, split on spaces and line breaks (punctuation inside a word is kept: "NM-MT")
    static func wordsOf(_ text: String) -> [String] {
        let pieces = text.uppercased().components(separatedBy: .whitespacesAndNewlines)
        var words: [String] = []
        for piece in pieces {
            let trimmed = piece.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:"))
            if !trimmed.isEmpty {
                words.append(trimmed)
            }
        }
        return words
    }

    // "1" to "10", with a half grade ("8.5", "9.5")
    static func isGradeNumber(_ word: String) -> Bool {
        guard let value = Double(word) else {
            return false
        }
        if word.count > 4 {
            return false
        }
        let doubled = value * 2
        return value >= 1 && value <= 10 && doubled == doubled.rounded()
    }

    // "#180", "#SV111", "#078a"
    static func isCardNumber(_ word: String) -> Bool {
        guard word.hasPrefix("#"), word.count >= 2 else {
            return false
        }
        let rest = word.dropFirst()
        for character in rest {
            if !(character.isLetter || character.isNumber) {
                return false
            }
        }
        return true
    }

    static func mentionsPSA(_ block: String) -> Bool {
        let words = wordsOf(block)
        return words.contains("PSA")
    }

    // ---------- the numbers in a block ----------

    // Every run of digits that stands alone: not part of a price ("$1234567890"), not joined to more digits by a
    // point, comma, colon, slash or dash (a price, a date, a phone number). Letters next to it are allowed.
    static func numbersIn(_ block: String) -> [String] {
        let characters = Array(block)
        var runs: [String] = []
        var index = 0
        while index < characters.count {
            if !isDigit(characters[index]) {
                index += 1
                continue
            }
            let start = index
            var end = index
            while end < characters.count && isDigit(characters[end]) {
                end += 1
            }
            let run = String(characters[start..<end])
            if standsAlone(characters, start: start, end: end) {
                runs.append(run)
            }
            index = end
        }
        return runs
    }

    static func standsAlone(_ characters: [Character], start: Int, end: Int) -> Bool {
        // a price: "$ 123..." or "$123..."
        var before = start - 1
        if before >= 0 && characters[before] == " " {
            before -= 1
        }
        if before >= 0 && currencySigns.contains(characters[before]) {
            return false
        }
        // joined to more digits in front: "12.34567890", "2024-12345678"
        if start >= 2 && numberJoiners.contains(characters[start - 1]) && isDigit(characters[start - 2]) {
            return false
        }
        // joined to more digits after: "12345678.90", "12345678-1"
        if end + 1 < characters.count && numberJoiners.contains(characters[end]) && isDigit(characters[end + 1]) {
            return false
        }
        return true
    }

    static func isDigit(_ character: Character) -> Bool {
        return character.isASCII && character.isNumber
    }
}

// The same cert in at least 3 looks in a row is a read. Any other look starts the count again.
// A cert that was read is not read again while it stays in view; it is read again once it has been out of view
// for a moment (another try after "No", or the same slab shown again).
public struct CertSteadiness {
    public static let looksNeeded = 3
    public static let outOfViewSeconds: Double = 1.0

    // what the line under the camera says, and whether this look made a read
    public enum Status: Equatable {
        case hint                    // nothing readable yet
        case labelNoCert
        case refusal(String)
        case twoCerts
        case holdSteady              // one cert, not yet in enough looks (or already read and still in view)
        case read(String)            // hand this cert on (onPrintedNumber)
    }

    var current = ""
    var count = 0
    var lastRead = ""
    var lastReadSeenAt = Date.distantPast

    public init() {}

    public mutating func add(_ look: LabelCertPicker.Look, at now: Date) -> Status {
        guard case .one(let cert) = look else {
            current = ""
            count = 0
            return LabelCertPicker.status(of: look)
        }
        if cert == current {
            count += 1
        } else {
            current = cert
            count = 1
        }
        if cert == lastRead {
            let away = now.timeIntervalSince(lastReadSeenAt)
            lastReadSeenAt = now
            if away < CertSteadiness.outOfViewSeconds {
                return .holdSteady
            }
            lastRead = ""
            count = 1
        }
        if count < CertSteadiness.looksNeeded {
            return .holdSteady
        }
        lastRead = cert
        lastReadSeenAt = now
        return .read(cert)
    }
}

extension LabelCertPicker {
    public static let labelNoCertWords = "I can see the label but not the cert number yet. Hold steady, a hand's length away."
    public static let twoCertsWords = "Two cert numbers in view: show one slab"
    public static let holdSteadyWords = "Reading the cert number. Hold steady."

    static func status(of look: Look) -> CertSteadiness.Status {
        switch look {
        case .nothing:
            return .hint
        case .labelNoCert:
            return .labelNoCert
        case .nearMiss(let words):
            return .refusal(words)
        case .twoCerts:
            return .twoCerts
        case .one:
            return .holdSteady
        }
    }

    // the words of the line under the camera; `hint` is today's line (ScanRules.prompt)
    public static func words(_ status: CertSteadiness.Status, hint: String) -> String {
        switch status {
        case .hint:
            return hint
        case .labelNoCert:
            return labelNoCertWords
        case .refusal(let words):
            return words
        case .twoCerts:
            return twoCertsWords
        case .holdSteady, .read:
            return holdSteadyWords
        }
    }
}

// The line under the camera changes at most about twice a second (no flicker). New words that come too soon wait
// as `waiting` and are shown by the next offer (or by `flush` when the screen asks again a moment later).
public struct StatusPacer {
    public static let minimumGapSeconds: Double = 0.5

    public private(set) var shown: String
    public private(set) var waiting = ""
    var changedAt = Date.distantPast

    public init(shown: String) {
        self.shown = shown
    }

    // returns the words to show now
    public mutating func offer(_ words: String, at now: Date) -> String {
        if words == shown {
            waiting = ""
            return shown
        }
        let gap = now.timeIntervalSince(changedAt)
        if gap >= StatusPacer.minimumGapSeconds {
            shown = words
            waiting = ""
            changedAt = now
        } else {
            waiting = words
        }
        return shown
    }

    // shows the words that waited, once their time has come
    public mutating func flush(at now: Date) -> String {
        if waiting.isEmpty {
            return shown
        }
        let words = waiting
        return offer(words, at: now)
    }
}
