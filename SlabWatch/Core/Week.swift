import Foundation

// A calendar day ("2026-11-30"), never shifted by time zone. Used for date in, date out and the sales week.
public struct DayDate: Equatable, Comparable, Hashable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    // "YYYY-MM-DD" -> a day; nil for anything else (or a day that does not exist)
    public init?(_ text: String) {
        let pieces = text.split(separator: "-", omittingEmptySubsequences: false)
        if pieces.count != 3 || pieces[0].count != 4 || pieces[1].count != 2 || pieces[2].count != 2 {
            return nil
        }
        guard let year = Int(pieces[0]), let month = Int(pieces[1]), let day = Int(pieces[2]) else {
            return nil
        }
        if month < 1 || month > 12 || day < 1 || day > DayDate.daysIn(month: month, year: year) {
            return nil
        }
        self.year = year
        self.month = month
        self.day = day
    }

    // today on this phone's own calendar
    public static func today(_ now: Date = Date(), calendar: Calendar = .current) -> DayDate {
        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        return DayDate(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    public var text: String {
        let monthText = month < 10 ? "0\(month)" : "\(month)"
        let dayText = day < 10 ? "0\(day)" : "\(day)"
        return "\(year)-\(monthText)-\(dayText)"
    }

    // "11/30" for short labels
    public var shortText: String {
        return "\(month)/\(day)"
    }

    static func isLeap(_ year: Int) -> Bool {
        return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
    }

    static func daysIn(month: Int, year: Int) -> Int {
        let lengths = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        if month == 2 && isLeap(year) {
            return 29
        }
        return lengths[month - 1]
    }

    // days since 1970-01-01 (the civil-from-days rule, no time zones involved)
    public var dayNumber: Int {
        let shiftedYear = month <= 2 ? year - 1 : year
        let era = (shiftedYear >= 0 ? shiftedYear : shiftedYear - 399) / 400
        let yearOfEra = shiftedYear - era * 400
        let shiftedMonth = month > 2 ? month - 3 : month + 9
        let dayOfYear = (153 * shiftedMonth + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }

    public init(dayNumber: Int) {
        let shifted = dayNumber + 719_468
        let era = (shifted >= 0 ? shifted : shifted - 146_096) / 146_097
        let dayOfEra = shifted - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let shiftedMonth = (5 * dayOfYear + 2) / 153
        let day = dayOfYear - (153 * shiftedMonth + 2) / 5 + 1
        let month = shiftedMonth < 10 ? shiftedMonth + 3 : shiftedMonth - 9
        let year = yearOfEra + era * 400 + (month <= 2 ? 1 : 0)
        self.init(year: year, month: month, day: day)
    }

    public func adding(days: Int) -> DayDate {
        return DayDate(dayNumber: dayNumber + days)
    }

    // 0 = Sunday ... 6 = Saturday (1970-01-01 was a Thursday)
    public var weekday: Int {
        let shifted = (dayNumber + 4) % 7
        return shifted < 0 ? shifted + 7 : shifted
    }

    public static func < (left: DayDate, right: DayDate) -> Bool {
        return left.dayNumber < right.dayNumber
    }
}

// The routine's sales week runs Tuesday to Monday.
public enum Week {
    static let tuesday = 2

    // the Tuesday that starts the week holding this day
    public static func start(of day: DayDate) -> DayDate {
        let back = (day.weekday - tuesday + 7) % 7
        return day.adding(days: -back)
    }

    // the Monday that ends it
    public static func end(of day: DayDate) -> DayDate {
        return start(of: day).adding(days: 6)
    }

    public static func contains(_ day: DayDate, weekOf reference: DayDate) -> Bool {
        let first = start(of: reference)
        let last = end(of: reference)
        return day >= first && day <= last
    }
}
