import Foundation

// One piece of text read from a photo, with its box in the photo (0...1, y measured from the TOP).
public struct TextPiece: Equatable {
    public let text: String
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init(_ text: String, x: Double, y: Double, width: Double, height: Double) {
        self.text = text
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    var maxX: Double { x + width }
    var maxY: Double { y + height }
    var midY: Double { y + height / 2 }
}

// What a slab's front label says. Every field is either a value or EMPTY: a field that is not clearly read stays
// empty (a wrong value is worse than an empty one). Identity = the label as read; nothing is looked up anywhere.
public struct LabelReading: Equatable {
    public var grader = ""
    public var cardName = ""
    public var cardNo = ""
    public var grade = ""
    public var cert = ""
    public var setLine = ""       // label line 1: year, game, set ("2023 POKEMON SV2a JP")
    public var isJapanese = false
    // the language the set line names (JAPANESE / CHINESE / KOREAN, else English); nil when no set line was read
    public var language: SlabLanguage?

    public init() {}

    public var isEmpty: Bool {
        return grader.isEmpty && cardName.isEmpty && cardNo.isEmpty && grade.isEmpty && cert.isEmpty
    }
}

// Reads a PSA front label from the pieces Apple's text recognition found. The layout (PSA, current labels):
//   left column:  line 1 year + game + set · line 2 the card's name · line 3 the variety (may be missing)
//   right column: "#<card number>" · the grade words ("GEM MT") · the grade number ("10") · the cert
// The rules:
//   name = label line 2 in title case, keeping GX / V / VMAX / VSTAR / V-UNION / BREAK / LV.X / FA as printed;
//   "EX" stays upper case for 2011-2016 cards, else "ex"; " (JP)" for a Japanese label (JP / JPN / JAPANESE),
//   " (CN)" for a Chinese one (CHINESE, S-CHINESE, T-CHINESE, SIMPLIFIED / TRADITIONAL CHINESE), " (KR)" for KOREAN;
//   " 1st Edition" when the variety line says 1ST EDITION / 1ST ED.;
//   card # as printed (leading zeros kept); grade "GEM MT 10" -> "10", "NM-MT 8" -> "8", "NM-MT 8 OC" -> "8 OC".
// BGS / CGC / SGC: only the grader word and a clearly read cert.
public enum LabelParser {
    static let keepAsIs: Set<String> = ["GX", "V", "VMAX", "VSTAR", "V-UNION", "BREAK", "LV.X", "FA", "δ"]
    static let japaneseWords: Set<String> = ["JP", "JPN", "JAPANESE"]
    static let chineseWords: Set<String> = ["CHINESE"]
    static let koreanWords: Set<String> = ["KOREAN"]
    static let qualifiers: Set<String> = ["OC", "ST", "PD", "OF", "MC", "MK"]
    static let otherGraders: [String: String] = ["BGS": "BGS", "BECKETT": "BGS", "CGC": "CGC", "SGC": "SGC"]

    // PSA grade words -> the whole grade they stand for
    static let gradeWords: [String: Double] = [
        "GEM MT": 10, "GEM MINT": 10, "MINT": 9, "NM-MT": 8, "NM MT": 8, "NM": 7, "EX-MT": 6, "EX MT": 6,
        "EX": 5, "VG-EX": 4, "VG EX": 4, "VG": 3, "GOOD": 2, "FAIR": 1.5, "FR": 1.5, "POOR": 1, "PR": 1,
    ]

    public static func read(_ pieces: [TextPiece]) -> LabelReading {
        var cleaned: [TextPiece] = []
        for piece in pieces {
            let text = piece.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                cleaned.append(TextPiece(text, x: piece.x, y: piece.y, width: piece.width, height: piece.height))
            }
        }
        cleaned = splitJoinedGradeWords(cleaned)
        if let psa = readPSA(cleaned) {
            return psa
        }
        return readOtherGrader(cleaned)
    }

    // ---------- PSA ----------

    struct GradeWord {
        let piece: TextPiece
        let base: Double
        let half: Bool
        let qualifier: String
    }

    static func readPSA(_ pieces: [TextPiece]) -> LabelReading? {
        guard let word = topGradeWord(pieces) else {
            return nil
        }
        let unit = word.piece.height
        let top = word.piece.y - 2.6 * unit
        let bottom = word.piece.maxY + 3.2 * unit
        let block = piecesBetween(pieces, top: top, bottom: bottom)
        // the right column: pieces starting right of the middle between the label's left edge and the grade words'
        // right end (the lines on the left may run long, but they start at the left edge)
        var leftEdge = word.piece.x
        for piece in block {
            leftEdge = min(leftEdge, piece.x)
        }
        let rightStart = (leftEdge + word.piece.maxX) / 2
        let gradeCenter = word.piece.x + word.piece.width / 2
        let split = splitColumns(block, rightStart: rightStart, joinedFrom: gradeCenter, unit: unit)
        var reading = LabelReading()
        reading.cert = findCert(split.right, below: word.piece, unit: unit)
        reading.cardNo = findCardNo(split.right, above: word.piece, unit: unit)
        reading.grade = findGrade(split.right, word: word, unit: unit)
        let rows = leftRows(split.left, unit: unit)
        if rows.count >= 1 {
            reading.setLine = rows[0]
        }
        let language = languageOf(reading.setLine)
        reading.isJapanese = language == .japanese
        if !reading.setLine.isEmpty {
            reading.language = language
        }
        if rows.count >= 2 {
            let variety = rows.count >= 3 ? rows[2] : ""
            reading.cardName = formatName(rows[1], year: yearOf(reading.setLine), variety: variety,
                                          language: language)
        }
        // the grader: the PSA layout (grade words + cert, or the PSA mark) is clear enough
        let markSeen = sawWord("PSA", in: block)
        if !reading.cert.isEmpty || markSeen {
            reading.grader = "PSA"
        }
        return reading
    }

    // Grade words long enough not to be part of a card's name. Text recognition sometimes joins a label line and
    // the grade words beside it ("BLOODMOON URSALUNA ex GEM MT"): such a line, reaching into the right part of the
    // photo, is split back into the line and the grade words.
    static let joinableGradeWords: [String] = ["GEM MT", "NM-MT+", "NM-MT", "EX-MT+", "EX-MT", "VG-EX+", "VG-EX", "MINT+", "MINT"]

    static func splitJoinedGradeWords(_ pieces: [TextPiece]) -> [TextPiece] {
        var out: [TextPiece] = []
        for piece in pieces {
            let parts = splitGradeTail(piece)
            for part in parts {
                out.append(part)
            }
        }
        return out
    }

    static func splitGradeTail(_ piece: TextPiece) -> [TextPiece] {
        let startsLeft = piece.x < 0.4
        let endsRight = piece.maxX > 0.7
        if !startsLeft || !endsRight {
            return [piece]
        }
        for word in joinableGradeWords {
            let tail = " " + word
            if !piece.text.hasSuffix(tail) {
                continue
            }
            let headText = String(piece.text.dropLast(tail.count))
            if headText.isEmpty {
                return [piece]
            }
            let charWidth = piece.width / Double(max(piece.text.count, 1))
            let wordWidth = charWidth * Double(word.count)
            let wordX = piece.maxX - wordWidth
            if wordX < 0.5 {
                return [piece]
            }
            let head = TextPiece(headText, x: piece.x, y: piece.y, width: piece.width - wordWidth - charWidth,
                                 height: piece.height)
            let gradePiece = TextPiece(word, x: wordX, y: piece.y, width: wordWidth, height: piece.height)
            return [head, gradePiece]
        }
        return [piece]
    }

    // the highest PSA grade word on the right half (the label sits above the card)
    static func topGradeWord(_ pieces: [TextPiece]) -> GradeWord? {
        var best: GradeWord?
        for piece in pieces {
            guard let found = gradeWord(piece) else {
                continue
            }
            if found.piece.x < 0.45 && found.piece.maxX < 0.6 {
                continue
            }
            if let current = best, current.piece.y <= found.piece.y {
                continue
            }
            best = found
        }
        return best
    }

    // "GEM MT", "MINT", "NM-MT+", "NM-MT OC" -> the grade word, else nil
    static func gradeWord(_ piece: TextPiece) -> GradeWord? {
        var words: [String] = []
        for token in piece.text.uppercased().split(separator: " ") {
            words.append(String(token))
        }
        var qualifier = ""
        if let last = words.last, qualifiers.contains(last), words.count > 1 {
            qualifier = last
            words.removeLast()
        }
        var text = words.joined(separator: " ")
        var half = false
        if text.hasSuffix("+") {
            half = true
            text.removeLast()
        }
        guard let base = gradeWords[text] else {
            return nil
        }
        return GradeWord(piece: piece, base: base, half: half, qualifier: qualifier)
    }

    static func piecesBetween(_ pieces: [TextPiece], top: Double, bottom: Double) -> [TextPiece] {
        var kept: [TextPiece] = []
        for piece in pieces {
            if piece.midY >= top && piece.midY <= bottom {
                kept.append(piece)
            }
        }
        return kept
    }

    // left = the text lines starting at the label's left edge; right = the right column. A left piece that runs
    // into the right column and ends in a number (text recognition joined them) gives that number to the right.
    static func splitColumns(_ block: [TextPiece], rightStart: Double, joinedFrom: Double, unit: Double)
        -> (left: [TextPiece], right: [TextPiece]) {
        var right: [TextPiece] = []
        var leftCandidates: [TextPiece] = []
        for piece in block {
            if piece.x >= rightStart {
                right.append(piece)
            } else {
                leftCandidates.append(piece)
            }
        }
        var leftEdge = 1.0
        for piece in leftCandidates {
            leftEdge = min(leftEdge, piece.x)
        }
        var edgePieces: [TextPiece] = []
        for piece in leftCandidates {
            if piece.x <= leftEdge + 2 * unit {
                edgePieces.append(piece)
            }
        }
        var left: [TextPiece] = []
        for piece in leftCandidates {
            // a piece starting well to the right of the left edge is only part of a line when it sits on the same
            // row as a piece at the edge (else it is the PSA mark in the middle, or noise)
            let awayFromEdge = piece.x > leftEdge + 2 * unit
            if awayFromEdge && !sharesRow(piece, with: edgePieces, unit: unit) {
                continue
            }
            let parts = splitJoinedNumber(piece, reachingPast: joinedFrom)
            left.append(parts.left)
            if let number = parts.right {
                right.append(number)
            }
        }
        return (left, right)
    }

    static func sharesRow(_ piece: TextPiece, with others: [TextPiece], unit: Double) -> Bool {
        for other in others {
            if abs(other.midY - piece.midY) < 0.55 * unit {
                return true
            }
        }
        return false
    }

    // a left line that runs under the grade words' middle and ends in a grade number was joined to that number
    static func splitJoinedNumber(_ piece: TextPiece, reachingPast: Double) -> (left: TextPiece, right: TextPiece?) {
        if piece.maxX <= reachingPast {
            return (piece, nil)
        }
        var tokens: [String] = []
        for token in piece.text.split(separator: " ") {
            tokens.append(String(token))
        }
        guard tokens.count >= 2, let last = tokens.last, isGradeNumber(last) else {
            return (piece, nil)
        }
        tokens.removeLast()
        let leftText = tokens.joined(separator: " ")
        let charWidth = piece.width / Double(max(piece.text.count, 1))
        let numberWidth = charWidth * Double(last.count)
        let leftPiece = TextPiece(leftText, x: piece.x, y: piece.y, width: piece.width - numberWidth - charWidth,
                                  height: piece.height)
        let numberPiece = TextPiece(last, x: piece.maxX - numberWidth, y: piece.y, width: numberWidth,
                                    height: piece.height)
        return (leftPiece, numberPiece)
    }

    // the left pieces as text lines, top to bottom (pieces on the same row are joined left to right)
    static func leftRows(_ left: [TextPiece], unit: Double) -> [String] {
        let sorted = left.sorted { first, second in
            return first.midY < second.midY
        }
        var rows: [[TextPiece]] = []
        for piece in sorted {
            if let lastRow = rows.last, let first = lastRow.first, abs(first.midY - piece.midY) < 0.55 * unit {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        var lines: [String] = []
        for row in rows {
            let ordered = row.sorted { first, second in
                return first.x < second.x
            }
            var texts: [String] = []
            for piece in ordered {
                texts.append(piece.text)
            }
            lines.append(texts.joined(separator: " "))
        }
        return lines
    }

    // the cert: the lowest all-digit piece of 8-10 digits in the right column, below the grade words
    static func findCert(_ right: [TextPiece], below word: TextPiece, unit: Double) -> String {
        var found: [String] = []
        for piece in right {
            if piece.midY <= word.midY {
                continue
            }
            let digits = piece.text.replacingOccurrences(of: " ", with: "")
            if digits.count >= CertCleaner.minDigits && digits.count <= CertCleaner.maxDigits && Money.allDigits(digits) {
                found.append(digits)
            }
        }
        if found.count == 1 {
            return found[0]
        }
        return ""
    }

    // "#225", "# 195a", "#SV111" above the grade words -> "225", "195a", "SV111"
    static func findCardNo(_ right: [TextPiece], above word: TextPiece, unit: Double) -> String {
        var found: [String] = []
        for piece in right {
            if piece.midY >= word.midY {
                continue
            }
            let text = piece.text.trimmingCharacters(in: .whitespaces)
            if !text.hasPrefix("#") {
                continue
            }
            let number = zerosForOs(text.dropFirst().replacingOccurrences(of: " ", with: ""))
            if number.isEmpty || number.count > 12 || !looksLikeCardNumber(number) {
                continue
            }
            found.append(number)
        }
        if found.count == 1 {
            return found[0]
        }
        return ""
    }

    // A number read with the letter O for a zero ("O38") when every other character is a digit -> "038"
    static func zerosForOs(_ text: String) -> String {
        var others = 0
        var digits = 0
        for character in text {
            if character == "O" || character == "o" {
                continue
            }
            if character.isASCII && character.isNumber {
                digits += 1
            } else {
                others += 1
            }
        }
        if others > 0 || digits == 0 {
            return text
        }
        var out = ""
        for character in text {
            if character == "O" || character == "o" {
                out.append("0")
            } else {
                out.append(character)
            }
        }
        return out
    }

    // letters and digits with at least one digit ("225", "195a", "SV111", "TG12")
    static func looksLikeCardNumber(_ text: String) -> Bool {
        var digits = 0
        for character in text {
            if !character.isASCII {
                return false
            }
            if character.isNumber {
                digits += 1
            } else if !character.isLetter && character != "-" && character != "/" {
                return false
            }
        }
        return digits > 0
    }

    // the grade: the number under the grade words, checked against them ("GEM MT" + "10" -> "10");
    // with no number read, only a grade word with no half grade (GEM MT, MINT) stands on its own
    static func findGrade(_ right: [TextPiece], word: GradeWord, unit: Double) -> String {
        var numbers: [String] = []
        for piece in right {
            let below = piece.midY > word.piece.midY && piece.midY < word.piece.maxY + 2.2 * unit
            let text = piece.text.trimmingCharacters(in: .whitespaces)
            if below && isGradeNumber(text) {
                numbers.append(text)
            }
        }
        var value = ""
        if numbers.count == 1 {
            let number = Double(numbers[0]) ?? -1
            let whole = number.rounded(.down)
            let wordWhole = word.base.rounded(.down)
            let halfWithoutHalfNumber = word.half && number == whole
            let fitsWord = whole == wordWhole && !halfWithoutHalfNumber
            if !fitsWord {
                return ""
            }
            value = numbers[0]
        } else if numbers.isEmpty {
            let standsAlone = word.base == 10 || word.base == 9
            if !standsAlone || word.half {
                return ""
            }
            value = String(Int(word.base))
        } else {
            return ""
        }
        if !word.qualifier.isEmpty {
            value += " " + word.qualifier
        }
        return value
    }

    // "10", "9", "8.5", "1.5"
    static func isGradeNumber(_ text: String) -> Bool {
        guard let number = Double(text) else {
            return false
        }
        if number < 1 || number > 10 {
            return false
        }
        let doubled = number * 2
        return doubled == doubled.rounded() && text.count <= 4
    }

    static func sawWord(_ wanted: String, in pieces: [TextPiece]) -> Bool {
        for piece in pieces {
            let words = piece.text.uppercased().split(separator: " ")
            for word in words {
                if word == wanted {
                    return true
                }
            }
        }
        return false
    }

    // ---------- the name ----------

    static func yearOf(_ setLine: String) -> Int {
        guard let first = setLine.split(separator: " ").first, first.count == 4, let year = Int(first) else {
            return 0
        }
        if year < 1990 || year > 2040 {
            return 0
        }
        return year
    }

    static func mentionsJapanese(_ setLine: String) -> Bool {
        return languageOf(setLine) == .japanese
    }

    // the language the set line names: JAPANESE / JP / JPN, CHINESE (also S-CHINESE, T-CHINESE, SIMPLIFIED CHINESE,
    // TRADITIONAL CHINESE), KOREAN; English when it names none
    public static func languageOf(_ setLine: String) -> SlabLanguage {
        let separators = CharacterSet(charactersIn: " .-")
        let tokens = setLine.uppercased().components(separatedBy: separators)
        for token in tokens {
            if japaneseWords.contains(token) {
                return .japanese
            }
            if chineseWords.contains(token) {
                return .chinese
            }
            if koreanWords.contains(token) {
                return .korean
            }
        }
        return .english
    }

    static func formatName(_ line: String, year: Int, variety: String, japanese: Bool) -> String {
        let language: SlabLanguage = japanese ? .japanese : .english
        return formatName(line, year: year, variety: variety, language: language)
    }

    // label line 2 -> the list's style: "BLOODMOON URSALUNA ex" -> "Bloodmoon Ursaluna ex (JP)"
    static func formatName(_ line: String, year: Int, variety: String, language: SlabLanguage) -> String {
        var text = line.replacingOccurrences(of: " - ", with: "-")
        text = text.trimmingCharacters(in: .whitespaces)
        if text.isEmpty {
            return ""
        }
        var words: [String] = []
        for word in text.split(separator: " ") {
            words.append(formatWord(String(word), year: year))
        }
        var name = words.joined(separator: " ")
        let varietyUpper = variety.uppercased()
        if varietyUpper.contains("1ST EDITION") || varietyUpper.contains("1ST ED") {
            name += " 1st Edition"
        }
        if !language.tag.isEmpty {
            name += " " + language.tag
        }
        return name
    }

    static func formatWord(_ word: String, year: Int) -> String {
        let upper = word.uppercased()
        if keepAsIs.contains(upper) {
            return upper
        }
        // split on - / . and keep them: HO-OH -> Ho-Oh, FA/CHARIZARD -> FA/Charizard, CHARZRD.GX -> Charzrd.GX
        var out = ""
        var piece = ""
        for character in word {
            if character == "-" || character == "/" || character == "." {
                out += formatPiece(piece, year: year)
                out.append(character)
                piece = ""
            } else {
                piece.append(character)
            }
        }
        out += formatPiece(piece, year: year)
        return out
    }

    static func formatPiece(_ piece: String, year: Int) -> String {
        if piece.isEmpty {
            return piece
        }
        let upper = piece.uppercased()
        if upper == "EX" {
            // Black & White / XY era (2011-2016) prints "EX"; the ex-series and Scarlet & Violet print "ex"
            let upperEra = year >= 2011 && year <= 2016
            return upperEra ? "EX" : "ex"
        }
        if keepAsIs.contains(upper) {
            return upper
        }
        guard let first = piece.first, first.isLetter else {
            return piece
        }
        return String(first).uppercased() + piece.dropFirst().lowercased()
    }

    // ---------- BGS / CGC / SGC: the grader word and a clear cert only ----------

    static func readOtherGrader(_ pieces: [TextPiece]) -> LabelReading {
        var reading = LabelReading()
        var graders = Set<String>()
        for piece in pieces {
            let separators = CharacterSet(charactersIn: " .-:")
            let tokens = piece.text.uppercased().components(separatedBy: separators)
            for token in tokens {
                if let grader = otherGraders[token] {
                    graders.insert(grader)
                }
            }
        }
        if graders.count != 1 {
            return reading
        }
        reading.grader = graders.first ?? ""
        var certs = Set<String>()
        for piece in pieces {
            let digits = piece.text.replacingOccurrences(of: " ", with: "")
            if digits.count >= 7 && digits.count <= 10 && Money.allDigits(digits) {
                certs.insert(digits)
            }
        }
        if certs.count == 1 {
            reading.cert = certs.first ?? ""
        }
        return reading
    }
}
