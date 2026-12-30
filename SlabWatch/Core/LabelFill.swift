import Foundation

// "Read label" on the new-slab form: what the label says goes ONLY into boxes that are still empty (never over
// something typed or prefilled). A label whose cert differs from the scanned cert fills nothing.
public enum LabelFill {
    public struct Boxes: Equatable {
        public var cert: String
        public var grader: String
        public var graderChosen: Bool     // false while the grader is still the form's default (PSA, untouched)
        public var cardName: String
        public var cardNo: String
        public var grade: String

        public init(cert: String, grader: String, graderChosen: Bool, cardName: String, cardNo: String, grade: String) {
            self.cert = cert
            self.grader = grader
            self.graderChosen = graderChosen
            self.cardName = cardName
            self.cardNo = cardNo
            self.grade = grade
        }
    }

    public struct Result: Equatable {
        public var boxes: Boxes
        public var filled: [String]       // "Card name: Made Up Pikachu ex"
        public var keptAsTyped: [String]  // "Card name" (the label said something else; the box was not empty)
        public var problem: String        // the cert mismatch, or "Nothing could be read…"
    }

    public static func apply(_ reading: LabelReading, to boxes: Boxes) -> Result {
        var result = Result(boxes: boxes, filled: [], keptAsTyped: [], problem: "")
        let scanned = digitsOnly(boxes.cert)
        if !reading.cert.isEmpty && !scanned.isEmpty && reading.cert != scanned {
            result.problem = "This label says cert \(reading.cert). You scanned \(scanned)."
            return result
        }
        if reading.isEmpty {
            result.problem = "Nothing could be read from the label. Try again closer, without glare, or type it."
            return result
        }
        if scanned.isEmpty && !reading.cert.isEmpty {
            result.boxes.cert = reading.cert
            result.filled.append("Cert: \(reading.cert)")
        }
        if !reading.grader.isEmpty {
            if !boxes.graderChosen {
                result.boxes.grader = reading.grader
                result.boxes.graderChosen = true
                result.filled.append("Grader: \(reading.grader)")
            } else if boxes.grader != reading.grader {
                result.keptAsTyped.append("Grader")
            }
        }
        result.boxes.cardName = fillText(reading.cardName, label: "Card name", box: boxes.cardName, result: &result)
        result.boxes.cardNo = fillText(reading.cardNo, label: "Card #", box: boxes.cardNo, result: &result)
        result.boxes.grade = fillText(reading.grade, label: "Grade", box: boxes.grade, result: &result)
        if result.filled.isEmpty && result.keptAsTyped.isEmpty {
            result.problem = "Every box was already filled."
        }
        return result
    }

    // the box's new text: the label's value when the box is empty, else the box as it was
    static func fillText(_ value: String, label: String, box: String, result: inout Result) -> String {
        if value.isEmpty {
            return box
        }
        let current = box.trimmingCharacters(in: .whitespaces)
        if current.isEmpty {
            result.filled.append("\(label): \(value)")
            return value
        }
        if current != value {
            result.keptAsTyped.append(label)
        }
        return box
    }

    static func digitsOnly(_ text: String) -> String {
        var out = ""
        for character in text {
            if character.isASCII && character.isNumber {
                out.append(character)
            }
        }
        return out
    }
}
