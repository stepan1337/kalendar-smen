import Foundation

struct ExportOptions {
    var shifts: Bool
    var hours: Bool
    var tips: Bool
    var pay: Bool
    var notes: Bool
    var offs: Bool = true
    var calendar: Bool = true
    var chart: Bool = true
    var types: Bool = true

    var anySelected: Bool {
        shifts || hours || tips || pay || notes
    }
}

enum TelegramReport {
    private struct Column {
        let title: String
        let right: Bool
        var width: Int
    }

    static func build(periodData: PeriodData, options: ExportOptions) -> String {
        let period = periodData.period
        let currency = periodData.settings.currency

        let rowsToShow = periodData.rows.filter { row in
            guard let type = row.type else { return false }
            let isWork = type.kind == .work
            return options.shifts
                || (isWork && (options.hours || options.pay || (options.tips && row.shift.tips > 0)))
        }

        let notes = options.notes
            ? periodData.notes.sorted { $0.key < $1.key }
            : []

        guard !rowsToShow.isEmpty || !notes.isEmpty else {
            return "📊 <b>Смены</b>\n<i>\(escape(period.title))</i>\n\nЗа выбранный период данных нет."
        }

        var blocks: [String] = [
            "📊 <b>Данные «Смены»</b>\n<i>\(escape(period.title))</i>"
        ]

        if !rowsToShow.isEmpty {
            let grouped = Dictionary(grouping: rowsToShow) { String($0.shift.day.prefix(7)) }

            for key in grouped.keys.sorted() {
                let monthRows = (grouped[key] ?? []).sorted { $0.shift.day < $1.shift.day }

                var columns: [Column] = [Column(title: "Дата", right: false, width: 0)]
                if options.shifts { columns.append(Column(title: "Тип", right: false, width: 0)) }
                if options.hours { columns.append(Column(title: "Часы", right: true, width: 0)) }
                if options.pay { columns.append(Column(title: "Оплата", right: true, width: 0)) }
                if options.tips { columns.append(Column(title: "Чаевые", right: true, width: 0)) }

                var rows: [[String]] = []

                for row in monthRows {
                    let isWork = row.type?.kind == .work
                    var values: [String] = [Format.shortDay(row.shift.day)]
                    if options.shifts { values.append(shorten(row.type?.name ?? "", to: 14)) }
                    if options.hours { values.append(isWork ? Format.hours(row.shift.hours) : "") }
                    if options.pay { values.append(isWork ? tableMoney(row.pay, currency) : "") }
                    if options.tips {
                        values.append(isWork && row.shift.tips > 0 ? tableMoney(row.shift.tips, currency) : "")
                    }
                    rows.append(values)
                }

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

                let body = rows.map { values in
                    columns.enumerated()
                        .map { index, column in pad(values[index], column.width, right: column.right) }
                        .joined(separator: "  ")
                        .trimmingCharacters(in: .whitespaces)
                }

                let table = ([header, separator] + body).joined(separator: "\n")
                blocks.append("<b>\(Format.monthTitle(forKey: key))</b>\n<pre>\(escape(table))</pre>")
            }
        }

        if !notes.isEmpty {
            var lines = ["<b>Заметки</b>"]
            for (day, note) in notes {
                let text = escape(note.replacingOccurrences(of: "\n", with: " "))
                lines.append("<b>\(Format.shortDay(day))</b> — \(text)")
            }
            blocks.append(lines.joined(separator: "\n"))
        }

        let stats = periodData.stats
        var totals: [String] = ["Рабочих смен: \(stats.shifts)"]
        if options.hours {
            totals.append("Отработано часов: \(Format.hours(stats.hours))")
        }
        if options.pay {
            totals.append("Оплата: \(tableMoney(stats.pay, currency))")
        }
        if options.tips {
            totals.append("Чаевые: \(tableMoney(stats.tips, currency))")
        }
        if options.pay || options.tips {
            totals.append("Всего: \(tableMoney(stats.total, currency))")
        }
        blocks.append("<b>Итого</b>\n<pre>\(escape(totals.joined(separator: "\n")))</pre>")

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

    private static func escape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}
