import Foundation

// Turns what a barcode, a scanner gun or a keyboard gave into a cert number.
// PSA certs are 8 or 9 digits; CGC and BGS certs are 10.
public enum CertCleaner {
    public static let minDigits = 8
    public static let maxDigits = 10
    public static let repeatGuardSeconds: Double = 3

    public enum Result: Equatable {
        case empty                  // nothing was read
        case cert(String)           // a usable cert
        case tooShort(String)       // digits, but too few (maybe one digit short: see suggestion)
        case rejected(String)       // why it can't be a cert, in plain words

        // too short or rejected: not taken as a cert by the scan rule
        public var isRefused: Bool {
            switch self {
            case .tooShort, .rejected:
                return true
            case .empty, .cert:
                return false
            }
        }
    }

    // "" for nothing, the digits for one clear number, nil when it is not one cert
    public static func cleanCert(_ raw: String?) -> String? {
        guard let raw = raw else {
            return ""
        }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            return ""
        }
        if let fromLink = certFromLink(text) {
            return fromLink
        }
        let runs = digitRuns(text)
        if runs.isEmpty {
            return nil
        }
        var hits: [String] = []
        for run in runs {
            if run.count >= 7 && run.count <= 10 {
                hits.append(run)
            }
        }
        let others = nonDigitCount(text)
        if hits.count == 1 && others == 0 {
            return hits[0]
        }
        if hits.count == 1 && runs.count == 1 {
            return hits[0]
        }
        return nil
    }

    // the whole rule: one clear number, then 8-10 digits
    public static func clean(_ raw: String) -> Result {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            return .empty
        }
        let cleaned = cleanCert(text)
        if let cert = cleaned {
            if cert.isEmpty {
                return .empty
            }
            if cert.count < minDigits {
                return .tooShort(cert)
            }
            if cert.count > maxDigits {
                return .rejected("\(cert.count) digits is too long")
            }
            return .cert(cert)
        }
        let runs = digitRuns(text)
        if runs.isEmpty {
            return .rejected("No numbers in it")
        }
        if runs.count == 1 {
            let only = runs[0]
            if only.count < 7 {
                return .tooShort(only)
            }
            return .rejected("\(only.count) digits is too long")
        }
        return .rejected("More than one number in it")
    }

    // What was read and why it is not a cert, in plain words: "Read 9000001: 7 digits. A cert has 8 to 10."
    // nil for a usable cert or an empty read.
    public static let shownReadLimit = 30

    public static func refusalWords(raw: String, result: Result) -> String? {
        switch result {
        case .empty, .cert:
            return nil
        case .tooShort(let digits):
            let size = digits.count
            return "Read \(digits): \(size) \(size == 1 ? "digit" : "digits"). A cert has 8 to 10."
        case .rejected(let reason):
            return "Read \(shownRead(raw)): \(reason.lowercased()). A cert has 8 to 10 digits."
        }
    }

    // the read as it arrived, cut to a short length
    static func shownRead(_ raw: String) -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count <= shownReadLimit {
            return text
        }
        return String(text.prefix(shownReadLimit)) + "…"
    }

    // A cert one digit short (a 9-digit PSA cert read without its leading 1, or a 7-digit read of an 8-digit
    // cert): offered with a leading 1 only when that matches a slab on the list and the read itself does not.
    // A read with leading zeros in front of a cert on the list ("0" + 900000051) offers that cert.
    public static func suggestion(forShort digits: String, knownCerts: Set<String>) -> String? {
        if knownCerts.contains(digits) {
            return nil
        }
        let withoutZeros = String(digits.drop(while: { $0 == "0" }))
        if !withoutZeros.isEmpty && withoutZeros != digits && knownCerts.contains(withoutZeros) {
            return withoutZeros
        }
        let withOne = "1" + digits
        if withOne.count < minDigits || withOne.count > maxDigits {
            return nil
        }
        if knownCerts.contains(withOne) {
            return withOne
        }
        return nil
    }

    // A read that is exactly a cert on the list is taken whatever its length (the form takes
    // 5 to 12 digits; the scan rule above only 8 to 10). The cert, or nil when the read is not one on the list.
    public static func listedCert(raw: String, result: Result, knownCerts: Set<String>) -> String? {
        switch result {
        case .empty, .cert:
            return nil
        case .tooShort(let digits):
            if knownCerts.contains(digits) {
                return digits
            }
            return nil
        case .rejected:
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let runs = digitRuns(text)
            if runs.count != 1 {
                return nil
            }
            let only = runs[0]
            if knownCerts.contains(only) {
                return only
            }
            return nil
        }
    }

    // ".../cert/<7-10 digits>" (not followed by more digits)
    static func certFromLink(_ text: String) -> String? {
        let lower = text.lowercased()
        guard let range = lower.range(of: "/cert/") else {
            return nil
        }
        let after = lower[range.upperBound...]
        var digits = ""
        for character in after {
            if character.isASCII && character.isNumber {
                digits.append(character)
            } else {
                break
            }
        }
        if digits.count >= 7 && digits.count <= 10 {
            return digits
        }
        return nil
    }

    // every run of ASCII digits, in order
    static func digitRuns(_ text: String) -> [String] {
        var runs: [String] = []
        var current = ""
        for character in text {
            if character.isASCII && character.isNumber {
                current.append(character)
            } else if !current.isEmpty {
                runs.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            runs.append(current)
        }
        return runs
    }

    // characters that are not a digit, a space or an apostrophe
    static func nonDigitCount(_ text: String) -> Int {
        var count = 0
        for character in text {
            let isDigit = character.isASCII && character.isNumber
            let isSkipped = isDigit || character.isWhitespace || character == "'"
            if !isSkipped {
                count += 1
            }
        }
        return count
    }
}

// The same cert read again within 3 seconds is the gun or the camera reading twice: ignore it.
public struct RepeatGuard {
    var lastCert = ""
    var lastAt = Date.distantPast
    let windowSeconds: Double

    public init(windowSeconds: Double = CertCleaner.repeatGuardSeconds) {
        self.windowSeconds = windowSeconds
    }

    // true when this read should be used; false when it repeats the last one too soon
    public mutating func accept(_ cert: String, at now: Date) -> Bool {
        let gap = now.timeIntervalSince(lastAt)
        let isRepeat = cert == lastCert && gap >= 0 && gap < windowSeconds
        if isRepeat {
            return false
        }
        lastCert = cert
        lastAt = now
        return true
    }
}
