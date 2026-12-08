import Foundation

enum ExportPeriodKind: String, CaseIterable, Identifiable, Codable {
    case month = "Месяц"
    case day = "День"
    case range = "Период"

    var id: String { rawValue }
}

struct ExportPeriod: Equatable, Codable {
    var kind: ExportPeriodKind
    var month: Date
    var day: String
    var start: String
    var end: String

    init(
        kind: ExportPeriodKind = .month,
        month: Date = ExportPeriod.startOfMonth(Date()),
        day: String = Format.today(),
        start: String? = nil,
        end: String? = nil
    ) {
        self.kind = kind
        self.month = ExportPeriod.startOfMonth(month)
        self.day = day
        let first = ExportPeriod.firstDay(of: month)
        self.start = start ?? first
        self.end = end ?? day
    }

    static func startOfMonth(_ date: Date) -> Date {
        let calendar = Calendar(identifier: .gregorian)
        return calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    static func firstDay(of date: Date) -> String {
        let calendar = Calendar(identifier: .gregorian)
        var components = calendar.dateComponents([.year, .month], from: date)
        components.day = 1
        return Format.dayString(calendar.date(from: components) ?? date)
    }

    static func lastDay(of date: Date) -> String {
        let calendar = Calendar(identifier: .gregorian)
        guard let first = calendar.date(from: calendar.dateComponents([.year, .month], from: date)),
              let range = calendar.range(of: .day, in: .month, for: first) else {
            return Format.dayString(date)
        }
        var components = calendar.dateComponents([.year, .month], from: first)
        components.day = range.count
        return Format.dayString(calendar.date(from: components) ?? date)
    }

    static func currentMonth() -> ExportPeriod {
        let now = Date()
        return ExportPeriod(
            month: now,
            day: Format.today(),
            start: firstDay(of: now),
            end: Format.today()
        )
    }

    var normalizedRange: (start: String, end: String) {
        start <= end ? (start, end) : (end, start)
    }

    var isValidRange: Bool {
        start <= end
    }

    var monthKey: String {
        Format.monthKey(month)
    }

    func contains(_ day: String) -> Bool {
        switch kind {
        case .month:
            return day.hasPrefix(monthKey)
        case .day:
            return day == self.day
        case .range:
            let range = normalizedRange
            return day >= range.start && day <= range.end
        }
    }

    var title: String {
        switch kind {
        case .month:
            return Format.capitalizedMonthTitle(month)
        case .day:
            return Format.capitalizedDayTitle(day)
        case .range:
            let range = normalizedRange
            if range.start == range.end {
                return Format.capitalizedDayTitle(range.start)
            }
            return "\(Format.numericDay(range.start)) — \(Format.numericDay(range.end))"
        }
    }
}
