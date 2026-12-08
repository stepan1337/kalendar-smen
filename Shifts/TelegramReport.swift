import Foundation

struct ExportOptions: Codable, Equatable {
    var shifts: Bool
    var hours: Bool
    var tips: Bool
    var pay: Bool
    var notes: Bool
    var offs: Bool
    var calendar: Bool
    var chart: Bool
    var types: Bool
    var planned: Bool
    var paid: Bool

    init(
        shifts: Bool = true,
        hours: Bool = true,
        tips: Bool = true,
        pay: Bool = true,
        notes: Bool = true,
        offs: Bool = true,
        calendar: Bool = true,
        chart: Bool = true,
        types: Bool = true,
        planned: Bool = true,
        paid: Bool = true
    ) {
        self.shifts = shifts
        self.hours = hours
        self.tips = tips
        self.pay = pay
        self.notes = notes
        self.offs = offs
        self.calendar = calendar
        self.chart = chart
        self.types = types
        self.planned = planned
        self.paid = paid
    }

    private enum CodingKeys: String, CodingKey {
        case shifts, hours, tips, pay, notes, offs, calendar, chart, types, planned, paid
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        shifts = try container.decodeIfPresent(Bool.self, forKey: .shifts) ?? true
        hours = try container.decodeIfPresent(Bool.self, forKey: .hours) ?? true
        tips = try container.decodeIfPresent(Bool.self, forKey: .tips) ?? true
        pay = try container.decodeIfPresent(Bool.self, forKey: .pay) ?? true
        notes = try container.decodeIfPresent(Bool.self, forKey: .notes) ?? true
        offs = try container.decodeIfPresent(Bool.self, forKey: .offs) ?? true
        calendar = try container.decodeIfPresent(Bool.self, forKey: .calendar) ?? true
        chart = try container.decodeIfPresent(Bool.self, forKey: .chart) ?? true
        types = try container.decodeIfPresent(Bool.self, forKey: .types) ?? true
        planned = try container.decodeIfPresent(Bool.self, forKey: .planned) ?? true
        paid = try container.decodeIfPresent(Bool.self, forKey: .paid) ?? true
    }

    var anySelected: Bool {
        shifts || offs || hours || tips || pay || notes || calendar || chart || types || planned || paid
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
            if options.calendar { return true }
            return options.shifts
                || (isWork && (options.hours || options.pay || (options.tips && row.shift.tips > 0)))
                || (options.paid && row.paid != nil)
        }

        let notes = options.notes
            ? periodData.notes.sorted { $0.key < $1.key }
            : []

        guard !periodData.rows.isEmpty || !periodData.notes.isEmpty else {
            return "📊 <b>Смены</b>\n<i>\(escape(period.title))</i>\n\nЗа выбранный период данных нет."
        }

        var blocks: [String] = [
            "📊 <b>Данные «Смены»</b>\n<i>\(escape(period.title))</i>"
        ]

        if options.calendar, !rowsToShow.isEmpty {
            let grouped = Dictionary(grouping: rowsToShow) { String($0.shift.day.prefix(7)) }

            for key in grouped.keys.sorted() {
                let monthRows = (grouped[key] ?? []).sorted { $0.shift.day < $1.shift.day }

                var columns: [Column] = [Column(title: "Дата", right: false, width: 0)]
                if options.shifts { columns.append(Column(title: "Тип", right: false, width: 0)) }
                if options.hours { columns.append(Column(title: "Часы", right: true, width: 0)) }
                if options.pay { columns.append(Column(title: "Оплата", right: true, width: 0)) }
                if options.tips { columns.append(Column(title: "Чаевые", right: true, width: 0)) }
                if options.paid { columns.append(Column(title: "Выплата", right: true, width: 0)) }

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
                    if options.paid {
                        values.append(isWork ? row.paid.map { tableMoney($0, currency) } ?? "" : "")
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

        if let chart = chartBlock(periodData, options: options, currency: currency) {
            blocks.append(chart)
        }

        if let legend = legendBlock(periodData, options: options) {
            blocks.append(legend)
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
        var totals: [String] = []
        if options.shifts {
            totals.append("Рабочих смен: \(stats.shifts)")
        }
        if options.offs {
            totals.append("Выходных: \(stats.offs)")
        }
        if options.hours {
            totals.append("Отработано часов: \(Format.hours(stats.hours))")
        }
        if options.pay {
            totals.append("Расчётный заработок: \(tableMoney(stats.pay, currency))")
        }
        if options.tips {
            totals.append("Чаевые: \(tableMoney(stats.tips, currency))")
        }
        if options.planned {
            totals.append("Планируемый заработок: \(tableMoney(stats.planned, currency))")
        }
        if options.paid {
            totals.append("Фактические выплаты: \(stats.paidCount > 0 ? tableMoney(stats.paid, currency) : "не отмечены")")
        }
        if options.planned && options.paid && stats.paidCount > 0 {
            totals.append("Осталось получить: \(tableMoney(max(0, stats.planned - stats.paid), currency))")
        }
        if !totals.isEmpty {
            blocks.append("<b>Итого</b>\n<pre>\(escape(totals.joined(separator: "\n")))</pre>")
        }

        return blocks.joined(separator: "\n\n")
    }

    private struct TextChartPoint {
        let label: String
        let value: Double
    }

    private static func chartBlock(_ data: PeriodData, options: ExportOptions, currency: String) -> String? {
        guard options.chart else { return nil }
        let points = chartPoints(data, options: options)
        guard let maxValue = points.map(\.value).max(), maxValue > 0 else { return nil }

        let labelWidth = points.map { $0.label.count }.max() ?? 0
        let lines = points.map { point -> String in
            let length = max(1, Int(round(point.value / maxValue * 10)))
            let bar = String(repeating: "█", count: length)
            return pad(point.label, labelWidth, right: false)
                + "  " + bar
                + "  " + tableMoney(point.value, currency)
        }

        return "<b>График</b>\n<pre>\(escape(lines.joined(separator: "\n")))</pre>"
    }

    private static func chartPoints(_ data: PeriodData, options: ExportOptions) -> [TextChartPoint] {
        guard options.pay || options.tips || options.planned || options.paid else { return [] }

        func value(for row: ExportRow) -> Double {
            guard row.type?.kind == .work else { return 0 }
            if options.pay || options.tips {
                return (options.pay ? row.pay : 0) + (options.tips ? row.shift.tips : 0)
            }
            if options.planned {
                return row.pay + row.shift.tips
            }
            if options.paid {
                return row.paid ?? 0
            }
            return 0
        }

        let workRows = data.rows.filter { $0.type?.kind == .work }

        switch data.period.kind {
        case .month:
            let grouped = Dictionary(grouping: workRows) { $0.shift.day }
            return grouped.keys.sorted().compactMap { day in
                let value = (grouped[day] ?? []).reduce(0.0) { $0 + value(for: $1) }
                guard value > 0 else { return nil }
                return TextChartPoint(label: Format.shortDay(day), value: value)
            }

        case .day:
            let value = workRows.reduce(0.0) { $0 + value(for: $1) }
            guard value > 0, let day = workRows.first?.shift.day else { return [] }
            return [TextChartPoint(label: Format.shortDay(day), value: value)]

        case .range:
            let range = data.period.normalizedRange
            guard let start = Format.date(fromDay: range.start),
                  let end = Format.date(fromDay: range.end) else { return [] }
            let calendar = Calendar(identifier: .gregorian)
            let dayCount = (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1

            if dayCount <= 31 {
                let grouped = Dictionary(grouping: workRows) { $0.shift.day }
                return grouped.keys.sorted().compactMap { day in
                    let value = (grouped[day] ?? []).reduce(0.0) { $0 + value(for: $1) }
                    guard value > 0 else { return nil }
                    return TextChartPoint(label: Format.shortDay(day), value: value)
                }
            }

            let grouped = Dictionary(grouping: workRows) { String($0.shift.day.prefix(7)) }
            return grouped.keys.sorted().compactMap { key in
                let value = (grouped[key] ?? []).reduce(0.0) { $0 + value(for: $1) }
                guard value > 0 else { return nil }
                let label = String(key.suffix(2)) + "." + String(key.prefix(4).suffix(2))
                return TextChartPoint(label: label, value: value)
            }
        }
    }

    private static func legendBlock(_ data: PeriodData, options: ExportOptions) -> String? {
        guard options.types else { return nil }

        var seen = Set<Int>()
        var types: [ShiftType] = []
        for row in data.rows {
            guard let type = row.type, !seen.contains(type.id) else { continue }
            seen.insert(type.id)
            types.append(type)
        }

        guard !types.isEmpty else { return nil }

        let lines = types.sorted { $0.id < $1.id }.map { type in
            "\(colorEmoji(type)) \(escape(type.name)) — \(type.kind.title)"
        }
        return "<b>Расшифровка цветов</b>\n" + lines.joined(separator: "\n")
    }

    private static func colorEmoji(_ type: ShiftType) -> String {
        let hex = type.colorHex ?? defaultHex(for: type.kind)
        guard let rgb = parseHex(hex) else { return "⚪️" }
        let (red, green, blue) = rgb
        let brightness = 0.299 * red + 0.587 * green + 0.114 * blue

        if brightness < 0.15 { return "⚫️" }
        if max(red, green, blue) - min(red, green, blue) < 0.08 {
            return brightness < 0.35 ? "⚫️" : "⚪️"
        }

        if red > green && red > blue {
            if green > 0.55 && blue < 0.35 { return "🟠" }
            if green > 0.7 && blue < 0.5 { return "🟡" }
            if blue > 0.5 { return "🟣" }
            return "🔴"
        }
        if green > red && green > blue { return "🟢" }
        if blue > red && blue > green {
            return red > 0.4 ? "🟣" : "🔵"
        }
        return "⚪️"
    }

    private static func defaultHex(for kind: ShiftKind) -> String {
        switch kind {
        case .work: return "#2481CC"
        case .off: return "#8E8E93"
        case .event: return "#AF52DE"
        }
    }

    private static func parseHex(_ hex: String) -> (Double, Double, Double)? {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = UInt64(value, radix: 16) else { return nil }
        return (
            Double((number >> 16) & 0xFF) / 255,
            Double((number >> 8) & 0xFF) / 255,
            Double(number & 0xFF) / 255
        )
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
