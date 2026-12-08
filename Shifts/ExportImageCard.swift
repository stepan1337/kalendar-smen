import SwiftUI
import Charts

struct ExportImageCard: View {
    let data: PeriodData
    let options: ExportOptions
    let colorScheme: ColorScheme

    private var theme: PNGTheme { .forScheme(colorScheme) }
    private var currency: String { data.settings.currency }
    private var stats: Store.Stats { data.stats }
    private var rowMap: [String: ExportRow] {
        Dictionary(uniqueKeysWithValues: data.rows.map { ($0.shift.day, $0) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header

            if !metrics.isEmpty {
                summary
            }

            if options.calendar {
                calendarSection
            }

            if options.chart, data.period.kind != .day {
                chartSection
            }

            if options.types {
                typesSection
            }

            if options.notes, !data.notes.isEmpty {
                notesSection
            }

            footer
        }
        .padding(20)
        .frame(width: 360, alignment: .leading)
        .background(theme.background)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Смены")
                    .font(.system(size: 26, weight: .bold))
                Text(data.period.title)
                    .font(.subheadline)
                    .foregroundStyle(theme.hint)
            }
            Spacer(minLength: 12)
            Image(systemName: "calendar")
                .font(.title2.weight(.medium))
                .foregroundStyle(theme.accent)
        }
    }

    // MARK: - Summary

    private var metrics: [(String, String, Bool)] {
        var result: [(String, String, Bool)] = []
        if options.shifts { result.append(("Смен", String(stats.shifts), false)) }
        if options.offs { result.append(("Выходных", String(stats.offs), false)) }
        if options.hours { result.append(("Часов", Format.hours(stats.hours), false)) }
        if options.pay { result.append(("Расчётный", Format.money(stats.pay, currency), false)) }
        if options.tips { result.append(("Чаевые", Format.money(stats.tips, currency), false)) }
        if options.planned { result.append(("Планируемый", Format.money(stats.planned, currency), true)) }
        if options.paid {
            result.append(("Выплаты", stats.paidCount > 0 ? Format.money(stats.paid, currency) : "—", false))
        }
        if options.planned && options.paid && stats.paidCount > 0 {
            result.append(("Осталось", Format.money(max(0, stats.planned - stats.paid), currency), false))
        }
        return result
    }

    private var summary: some View {
        VStack(spacing: 8) {
            ForEach(Array(stride(from: 0, to: metrics.count, by: 2)), id: \.self) { index in
                HStack(spacing: 8) {
                    metricCard(metrics[index])
                    if index + 1 < metrics.count {
                        metricCard(metrics[index + 1])
                    } else {
                        Color.clear
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    private func metricCard(_ metric: (String, String, Bool)) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(metric.0)
                .font(.caption)
                .foregroundStyle(theme.hint)
            Text(metric.1)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(metric.2 ? theme.accent : theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Calendar

    @ViewBuilder
    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Календарь")

            switch data.period.kind {
            case .month:
                monthGrid
            case .day:
                dayCard
            case .range:
                rangeList
            }
        }
    }

    private var monthGrid: some View {
        let slots = CalendarMonth.slots(for: data.period.month)
        let weeks = stride(from: 0, to: slots.count, by: 7).map { Array(slots[$0..<min($0 + 7, slots.count)]) }
        let weekdays = ["пн", "вт", "ср", "чт", "пт", "сб", "вс"]

        return VStack(spacing: 5) {
            HStack(spacing: 4) {
                ForEach(weekdays, id: \.self) { day in
                    Text(day)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(theme.hint)
                        .frame(maxWidth: .infinity)
                }
            }

            ForEach(weeks.indices, id: \.self) { weekIndex in
                HStack(spacing: 4) {
                    ForEach(weeks[weekIndex]) { slot in
                        monthCell(slot)
                    }
                    if weeks[weekIndex].count < 7 {
                        ForEach(0..<(7 - weeks[weekIndex].count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity, minHeight: 52)
                        }
                    }
                }
            }
        }
    }

    private func monthCell(_ slot: CalendarDay) -> some View {
        Group {
            if let day = slot.day, let number = slot.number {
                let row = rowMap[day]
                let type = row?.type
                let isWork = type?.kind == .work
                let tint = type?.color ?? Color.clear

                VStack(spacing: 1) {
                    Text("\(number)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(isWork || type?.kind == .event ? tint : theme.text)

                    if let type {
                        Text(type.name)
                            .font(.system(size: 7.5))
                            .foregroundStyle(type.kind == .off ? theme.hint : tint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }

                    if isWork, let row, options.hours, row.shift.hours > 0 {
                        Text(Format.hours(row.shift.hours) + " ч")
                            .font(.system(size: 7.5))
                            .foregroundStyle(tint.opacity(0.85))
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(type == nil ? Color.clear : tint.opacity(0.18))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(day == Format.today() ? theme.text.opacity(0.5) : Color.clear, lineWidth: 1.2)
                )
            } else {
                Color.clear.frame(maxWidth: .infinity, minHeight: 52)
            }
        }
    }

    private var dayCard: some View {
        let row = data.rows.first
        let type = row?.type

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(type?.color ?? Color.clear)
                    .frame(width: 8, height: 8)
                Text(type?.name ?? "Нет отметки")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(type?.color ?? theme.hint)
            }

            if let row {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 70), spacing: 8)],
                    alignment: .leading,
                    spacing: 8
                ) {
                    if options.hours {
                        valueBlock("Часов", Format.hours(row.shift.hours) + " ч")
                    }
                    if options.pay {
                        valueBlock("Оплата", Format.money(row.pay, currency))
                    }
                    if options.tips {
                        valueBlock("Чаевые", Format.money(row.shift.tips, currency))
                    }
                    if options.paid {
                        valueBlock("Выплата", row.paid.map { Format.money($0, currency) } ?? "—")
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func valueBlock(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(theme.hint)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var rangeList: some View {
        VStack(spacing: 0) {
            if data.rows.isEmpty {
                Text("За выбранный период нет отметок.")
                    .font(.subheadline)
                    .foregroundStyle(theme.hint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                ForEach(data.rows) { row in
                    HStack(alignment: .top, spacing: 8) {
                        Text(Format.shortDay(row.shift.day))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.hint)
                            .frame(width: 38, alignment: .leading)

                        Circle()
                            .fill(row.type?.color ?? Color.clear)
                            .frame(width: 7, height: 7)
                            .padding(.top, 5)

                        Text(row.type?.name ?? "")
                            .font(.subheadline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Spacer(minLength: 8)

                        VStack(alignment: .trailing, spacing: 2) {
                            if options.hours, row.type?.kind == .work {
                                Text(Format.hours(row.shift.hours) + " ч")
                                    .font(.caption)
                                    .foregroundStyle(theme.hint)
                            }
                            if options.pay, row.type?.kind == .work {
                                Text(Format.money(row.pay, currency))
                                    .font(.caption)
                            }
                            if options.tips, row.type?.kind == .work, row.shift.tips > 0 {
                                Text("чаевые " + Format.money(row.shift.tips, currency))
                                    .font(.caption)
                                    .foregroundStyle(theme.hint)
                            }
                            if options.paid, row.type?.kind == .work, let paid = row.paid {
                                Text("выплата " + Format.money(paid, currency))
                                    .font(.caption)
                                    .foregroundStyle(theme.hint)
                            }
                        }
                    }
                    .padding(.vertical, 6)

                    if row.id != data.rows.last?.id {
                        Rectangle().fill(theme.divider).frame(height: 1)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .background(theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Chart

    private func chartValue(_ row: ExportRow) -> Double {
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

    private var chartPoints: [PNGChartPoint] {
        guard options.pay || options.tips || options.planned || options.paid else { return [] }

        func value(for day: String) -> Double {
            guard let row = rowMap[day] else { return 0 }
            return chartValue(row)
        }

        switch data.period.kind {
        case .month:
            let days = CalendarMonth.slots(for: data.period.month).compactMap(\.day)
            return days.enumerated().map { index, day in
                PNGChartPoint(index: index, label: Format.shortDay(day), value: value(for: day))
            }

        case .day:
            return []

        case .range:
            let range = data.period.normalizedRange
            guard let start = Format.date(fromDay: range.start),
                  let end = Format.date(fromDay: range.end) else { return [] }
            let calendar = Calendar(identifier: .gregorian)
            let dayCount = (calendar.dateComponents([.day], from: start, to: end).day ?? 0) + 1

            if dayCount <= 31 {
                var points: [PNGChartPoint] = []
                var date = start
                var index = 0
                while date <= end {
                    let day = Format.dayString(date)
                    points.append(PNGChartPoint(index: index, label: Format.shortDay(day), value: value(for: day)))
                    guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
                    date = next
                    index += 1
                }
                return points
            }

            let grouped = Dictionary(grouping: data.rows.filter { $0.type?.kind == .work }) {
                String($0.shift.day.prefix(7))
            }
            return grouped.keys.sorted().enumerated().map { index, key in
                let total = (grouped[key] ?? []).reduce(0.0) { sum, row in
                    sum + chartValue(row)
                }
                let month = String(key.suffix(2))
                let year = String(key.prefix(4).suffix(2))
                return PNGChartPoint(index: index, label: "\(month).\(year)", value: total)
            }
        }
    }

    @ViewBuilder
    private var chartSection: some View {
        let points = chartPoints
        if points.contains(where: { $0.value > 0 }) {
            VStack(alignment: .leading, spacing: 8) {
                sectionTitle("Заработок")
                PNGChart(points: points, theme: theme)
            }
        }
    }

    // MARK: - Types & Notes

    private var usedTypes: [ShiftType] {
        var seen = Set<Int>()
        var result: [ShiftType] = []
        for row in data.rows {
            guard let type = row.type, !seen.contains(type.id) else { continue }
            seen.insert(type.id)
            result.append(type)
        }
        return result.sorted { $0.id < $1.id }
    }

    @ViewBuilder
    private var typesSection: some View {
        if !usedTypes.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                sectionTitle("Расшифровка цветов")
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(usedTypes) { type in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(type.color)
                                .frame(width: 8, height: 8)
                            Text(type.name)
                                .font(.subheadline)
                        }
                    }
                }
            }
        }
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Заметки")
            VStack(alignment: .leading, spacing: 10) {
                ForEach(data.notes.sorted { $0.key < $1.key }, id: \.key) { day, note in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Format.shortDay(day))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.accent)
                        Text(note)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 4) {
            Rectangle().fill(theme.divider).frame(height: 1)
            Text("Сформировано в «Смены» · \(Format.numericDay(Format.today()))")
                .font(.system(size: 9))
                .foregroundStyle(theme.hint)
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(theme.hint)
    }
}

struct PNGChartPoint: Identifiable {
    let index: Int
    let label: String
    let value: Double

    var id: Int { index }
}

struct PNGChart: View {
    let points: [PNGChartPoint]
    let theme: PNGTheme

    private var axisValues: [Int] {
        guard !points.isEmpty else { return [] }
        let step = max(1, (points.count + 5) / 6)
        var values = Array(stride(from: 0, to: points.count, by: step))
        if let last = points.indices.last, values.last != last {
            values.append(last)
        }
        return values
    }

    var body: some View {
        Chart(points) { point in
            BarMark(
                x: .value("Период", point.index),
                y: .value("Доход", point.value)
            )
            .foregroundStyle(theme.accent)
            .cornerRadius(3)
        }
        .frame(height: 140)
        .chartXScale(domain: -0.5...(Double(max(points.count, 1)) + 0.2))
        .chartXAxis {
            AxisMarks(values: axisValues) { value in
                AxisGridLine().foregroundStyle(theme.hint.opacity(0.25))
                AxisTick().foregroundStyle(theme.hint.opacity(0.25))
                AxisValueLabel {
                    if let index = value.as(Int.self), points.indices.contains(index) {
                        Text(points[index].label)
                            .font(.system(size: 8))
                            .foregroundStyle(theme.hint)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisGridLine().foregroundStyle(theme.hint.opacity(0.25))
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(Format.money(number, ""))
                            .font(.system(size: 8))
                            .foregroundStyle(theme.hint)
                    }
                }
            }
        }
    }
}


struct PNGTheme {
    let background: Color
    let card: Color
    let text: Color
    let hint: Color
    let accent: Color
    let divider: Color

    static func forScheme(_ scheme: ColorScheme) -> PNGTheme {
        if scheme == .dark {
            return PNGTheme(
                background: Color(red: 0, green: 0, blue: 0),
                card: Color(red: 0.11, green: 0.11, blue: 0.12),
                text: .white,
                hint: Color(white: 0.62),
                accent: Color(red: 0.14, green: 0.51, blue: 0.80),
                divider: Color(white: 0.22)
            )
        }

        return PNGTheme(
            background: Color(red: 0.937, green: 0.937, blue: 0.956),
            card: .white,
            text: .black,
            hint: Color(white: 0.55),
            accent: Color(red: 0.14, green: 0.51, blue: 0.80),
            divider: Color(white: 0.88)
        )
    }
}
