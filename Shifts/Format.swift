import Foundation

enum Format {
    static func round2(_ value: Double) -> Double {
        (value * 100).rounded() / 100
    }

    static func parse(_ text: String) -> Double {
        let cleaned = text
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: " ", with: "")
        return Double(cleaned) ?? 0
    }

    static func number(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value)) ?? "0"
    }

    static func hours(_ value: Double) -> String {
        number(value)
    }

    static func money(_ value: Double, _ currency: String) -> String {
        let text = number(value)
        return currency.isEmpty ? text : text + "\u{00A0}" + currency
    }

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "LLLL yyyy"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMMM, EEEE"
        return formatter
    }()

    private static let monthKeyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM"
        return formatter
    }()

    private static let dayKeyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let shortDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "dd.MM"
        return formatter
    }()

    private static let numericDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter
    }()

    static func dayString(_ date: Date) -> String {
        dayKeyFormatter.string(from: date)
    }

    static func date(fromDay day: String) -> Date? {
        dayKeyFormatter.date(from: day)
    }

    static func today() -> String {
        dayString(Date())
    }

    static func monthTitle(_ date: Date) -> String {
        monthFormatter.string(from: date)
    }

    static func capitalizedMonthTitle(_ date: Date) -> String {
        let text = monthTitle(date)
        return String(text.prefix(1)).uppercased() + String(text.dropFirst())
    }

    static func monthTitle(forKey key: String) -> String {
        let parts = key.split(separator: "-")
        guard parts.count == 2, let year = Int(parts[0]), let month = Int(parts[1]),
              let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: 1)) else {
            return key
        }
        return capitalizedMonthTitle(date)
    }

    static func dayTitle(_ day: String) -> String {
        guard let date = date(fromDay: day) else { return day }
        return dayFormatter.string(from: date)
    }

    static func capitalizedDayTitle(_ day: String) -> String {
        let text = dayTitle(day)
        return String(text.prefix(1)).uppercased() + String(text.dropFirst())
    }

    static func shortDay(_ day: String) -> String {
        guard let date = date(fromDay: day) else { return day }
        return shortDayFormatter.string(from: date)
    }

    static func numericDay(_ day: String) -> String {
        guard let date = date(fromDay: day) else { return day }
        return numericDayFormatter.string(from: date)
    }

    static func monthKey(_ date: Date) -> String {
        monthKeyFormatter.string(from: date)
    }
}
