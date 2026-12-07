import Foundation

struct TelegramExportOptions {
    var shifts: Bool
    var hours: Bool
    var tips: Bool
    var pay: Bool

    var anySelected: Bool { shifts || hours || tips || pay }
}

enum TelegramReport {
    private struct Column {
        let title: String
        let right: Bool
        var width: Int
    }

    private static let inputFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let outputFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter
    }()

    private static let shortFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "dd.MM"
        return formatter
    }()

    static func build(data: AppData, options: TelegramExportOptions) -> String {
        let types = Dictionary(uniqueKeysWithValues: data.types.map { ($0.id, $0) })
        let shifts = data.shifts.sorted { $0.day < $1.day }
        let currency = data.settings.currency

        guard !shifts.isEmpty else {
            return "📊 <b>Смены</b>\n\nПока нет данных для выгрузки."
        }

        var blocks: [String] = []
        let first = prettyDay(shifts.first?.day ?? "")
        let last = prettyDay(shifts.last?.day ?? "")
        blocks.append("📊 <b>Данные «Смены»</b>\n<i>\(escape(first)) — \(escape(last))</i>")

        var workShifts = 0
        var totalHours = 0.0
        var totalPay = 0.0
        var totalTips = 0.0

        let grouped = Dictionary(grouping: shifts) { String($0.day.prefix(7)) }
        for key in grouped.keys.sorted() {
            let monthShifts = (grouped[key] ?? []).sorted { $0.day < $1.day }

            var columns: [Column] = [Column(title: "Дата", right: false, width: 0)]
            if options.shifts { columns.append(Column(title: "Тип", right: false, width: 0)) }
            if options.hours { columns.append(Column(title: "Часы", right: true, width: 0)) }
            if options.pay { columns.append(Column(title: "Оплата", right: true, width: 0)) }
            if options.tips { columns.append(Column(title: "Чаевые", right: true, width: 0)) }

            var rows: [[String]] = []

            for shift in monthShifts {
                guard let type = types[shift.typeID] else { continue }
                let isWork = type.kind == .work
                let pay = isWork
                    ? (data.settings.payMode == .day ? data.settings.dayRate : shift.hours * data.settings.rate)
                    : 0

                if isWork {
                    workShifts += 1
                    totalHours += shift.hours
                    totalPay += pay
                    totalTips += shift.tips
                }

                let include = options.shifts || (isWork && (options.hours || options.pay || (options.tips && shift.tips > 0)))
                guard include else { continue }

                var row: [String] = [shortDay(shift.day)]
                if options.shifts { row.append(shorten(type.name, to: 14)) }
                if options.hours { row.append(isWork ? Format.hours(shift.hours) : "") }
                if options.pay { row.append(isWork ? tableMoney(pay, currency) : "") }
                if options.tips { row.append(isWork && shift.tips > 0 ? tableMoney(shift.tips, currency) : "") }
                rows.append(row)
            }

            guard !rows.isEmpty else { continue }

            for index in columns.indices {
                let contentWidth = rows.map { $0[index].count }.max() ?? 0
                columns[index].width = max(columns[index].title.count, contentWidth)
            }

            let header = columns
                .map { pad($0.title, $0.width, right: $0.right) }
                .joined(separator: "  ")
                .trimmingCharacters(in: .whitespaces)
            let separator = columns
                .map { String(repeating: "─", count: $0.width) }
                .joined(separator: "  ")

            let body = rows.map { row in
                columns.enumerated()
                    .map { index, column in pad(row[index], column.width, right: column.right) }
                    .joined(separator: "  ")
                    .trimmingCharacters(in: .whitespaces)
            }

            let table = ([header, separator] + body).joined(separator: "\n")
            blocks.append("<b>\(monthTitle(key))</b>\n<pre>\(escape(table))</pre>")
        }

        var totals: [(String, String)] = [("Смены", String(workShifts))]
        if options.hours { totals.append(("Часы", Format.hours(Format.round2(totalHours)) + " ч")) }
        if options.pay { totals.append(("Оплата", tableMoney(Format.round2(totalPay), currency))) }
        if options.tips { totals.append(("Чаевые", tableMoney(Format.round2(totalTips), currency))) }
        if options.pay || options.tips {
            totals.append(("Всего", tableMoney(Format.round2(totalPay + totalTips), currency)))
        }

        let labelWidth = totals.map { $0.0.count }.max() ?? 0
        let valueWidth = totals.map { $0.1.count }.max() ?? 0
        let totalsTable = totals
            .map { pad($0.0, labelWidth, right: false) + "  " + pad($0.1, valueWidth, right: true) }
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespaces)

        blocks.append("<b>Итого</b>\n<pre>\(escape(totalsTable))</pre>")
        return blocks.joined(separator: "\n\n")
    }

    private static func pad(_ value: String, _ width: Int, right: Bool) -> String {
        let missing = max(0, width - value.count)
        if right {
            return String(repeating: " ", count: missing) + value
        }
        return value + String(repeating: " ", count: missing)
    }

    private static func shorten(_ value: String, to limit: Int) -> String {
        guard value.count > limit else { return value }
        return String(value.prefix(limit - 1)) + "…"
    }

    private static func tableMoney(_ value: Double, _ currency: String) -> String {
        Format.money(value, currency)
            .replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    private static func shortDay(_ day: String) -> String {
        guard let date = inputFormatter.date(from: day) else { return day }
        return shortFormatter.string(from: date)
    }

    private static func prettyDay(_ day: String) -> String {
        guard let date = inputFormatter.date(from: day) else { return day }
        return outputFormatter.string(from: date)
    }

    private static func monthTitle(_ key: String) -> String {
        let parts = key.split(separator: "-")
        guard parts.count == 2, let year = Int(parts[0]), let month = Int(parts[1]) else { return key }
        let calendar = Calendar(identifier: .gregorian)
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else { return key }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "LLLL yyyy"
        let text = formatter.string(from: date)
        return String(text.prefix(1)).uppercased() + String(text.dropFirst())
    }

    private static func escape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}
