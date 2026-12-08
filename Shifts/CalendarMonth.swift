import Foundation

struct CalendarDay: Identifiable {
    let id: Int
    let day: String?
    let number: Int?
}

enum CalendarMonth {
    static func startOfMonth(_ date: Date) -> Date {
        let calendar = Calendar(identifier: .gregorian)
        return calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    static func slots(for month: Date) -> [CalendarDay] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2

        guard let first = calendar.date(from: calendar.dateComponents([.year, .month], from: month)),
              let range = calendar.range(of: .day, in: .month, for: first) else {
            return []
        }

        let weekday = calendar.component(.weekday, from: first)
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        var result: [CalendarDay] = []

        for index in 0..<offset {
            result.append(CalendarDay(id: index, day: nil, number: nil))
        }

        for number in range {
            guard let date = calendar.date(byAdding: .day, value: number - 1, to: first) else { continue }
            result.append(CalendarDay(
                id: offset + number - 1,
                day: Format.dayString(date),
                number: number
            ))
        }

        return result
    }
}
