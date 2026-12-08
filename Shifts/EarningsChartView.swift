import SwiftUI
import Charts

struct EarningsChartView: View {
    @EnvironmentObject private var store: Store

    let monthKey: String

    @State private var mode: ChartMode = .months
    @State private var selectedID: Int?

    enum ChartMode: String, CaseIterable {
        case months = "Месяцы"
        case days = "Дни"
    }

    struct Item: Identifiable {
        let id: Int
        let label: String
        let detail: String
        let value: Double
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
                    Picker("Период", selection: $mode) {
                        ForEach(ChartMode.allCases, id: \.self) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(Format.money(total, store.data.settings.currency))
                            .font(.system(.largeTitle, design: .rounded).weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(mode == .months ? "12 месяцев по \(monthTitle)" : "за \(monthTitle)")
                            .font(.footnote)
                            .foregroundStyle(Color.appHint)
                    }

                    if let selected = selectedItem {
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(selected.detail)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text("точная сумма")
                                    .font(.caption)
                                    .foregroundStyle(Color.appHint)
                            }
                            Spacer(minLength: 8)
                            Text(Format.money(selected.value, store.data.settings.currency))
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .padding(12)
                        .background(Color.appField, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else {
                        Text("Нажмите на столбик — покажу точную сумму за период.")
                            .font(.caption)
                            .foregroundStyle(Color.appHint)
                    }

                    if items.allSatisfy({ $0.value == 0 }) {
                        Text("Пока нет данных для графика")
                            .font(.subheadline)
                            .foregroundStyle(Color.appHint)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 50)
                    } else {
                        Chart {
                            ForEach(items) { item in
                                BarMark(
                                    x: .value("Период", item.id),
                                    y: .value("Доход", item.value)
                                )
                                .foregroundStyle(Color.accentColor)
                                .cornerRadius(3)
                            }
                            if let selected = selectedItem {
                                RuleMark(x: .value("Период", selected.id))
                                    .foregroundStyle(Color.secondary.opacity(0.35))
                                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            }
                        }
                        .chartXSelection(value: $selectedID)
                        .frame(height: 250)
                        .chartXScale(domain: -0.5...(Double(max(items.count, 1)) + 0.2))
                        .chartXAxis {
                            AxisMarks(values: axisValues) { value in
                                AxisGridLine()
                                AxisTick()
                                AxisValueLabel {
                                    if let index = value.as(Int.self), items.indices.contains(index) {
                                        Text(items[index].label)
                                            .font(.system(size: mode == .months ? 8 : 10))
                                    }
                                }
                            }
                        }
                        .chartYAxis {
                            AxisMarks(position: .leading) { value in
                                AxisGridLine()
                                AxisValueLabel {
                                    if let number = value.as(Double.self) {
                                        Text(Format.money(number, ""))
                                    }
                                }
                            }
                        }
                    }

                    Text("Столбик — заработок за период: ставка за часы (или фиксированная оплата смены) плюс чаевые. События и выходные не учитываются.")
                        .font(.caption)
                        .foregroundStyle(Color.appHint)
                }
        .onChange(of: mode) { _, _ in
            selectedID = nil
        }
        .onChange(of: monthKey) { _, _ in
            selectedID = nil
        }
    }

    private var items: [Item] {
        mode == .months ? monthItems : dayItems
    }

    private var total: Double {
        Format.round2(items.reduce(0) { $0 + $1.value })
    }

    private var selectedItem: Item? {
        guard let selectedID else { return nil }
        return items.first { $0.id == selectedID }
    }

    private var axisValues: [Int] {
        guard !items.isEmpty else { return [] }
        let step = mode == .months ? 3 : 5
        var values = Array(stride(from: 0, to: items.count, by: step))
        if let last = items.indices.last, values.last != last {
            values.append(last)
        }
        return values
    }

    private var monthDate: Date? {
        let parts = monthKey.split(separator: "-")
        guard parts.count == 2, let year = Int(parts[0]), let month = Int(parts[1]) else { return nil }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: 1))
    }

    private var monthTitle: String {
        guard let monthDate else { return monthKey }
        return Format.monthTitle(monthDate)
    }

    private var monthItems: [Item] {
        let calendar = Calendar(identifier: .gregorian)
        let end = monthDate ?? calendar.date(from: calendar.dateComponents([.year, .month], from: Date())) ?? Date()
        var result: [Item] = []
        var index = 0
        for offset in stride(from: -11, through: 0, by: 1) {
            guard let date = calendar.date(byAdding: .month, value: offset, to: end) else { continue }
            let key = Format.monthKey(date)
            result.append(Item(id: index, label: shortMonth(date), detail: Format.monthTitle(date), value: store.stats(monthPrefix: key).total))
            index += 1
        }
        return result
    }

    private func shortMonth(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "LLL"
        return formatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }

    private var dayItems: [Item] {
        guard let monthDate else { return [] }
        let calendar = Calendar(identifier: .gregorian)
        guard let range = calendar.range(of: .day, in: .month, for: monthDate) else { return [] }
        var result: [Item] = []
        for day in range {
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: monthDate) else { continue }
            let key = Format.dayString(date)
            result.append(Item(id: day - 1, label: String(day), detail: Format.dayTitle(key), value: dayTotal(key)))
        }
        return result
    }

    private func dayTotal(_ day: String) -> Double {
        var total = 0.0
        for shift in store.data.shifts where shift.day == day {
            guard let type = store.type(for: shift.typeID), type.kind == .work else { continue }
            let pay = store.payMode == .day ? store.data.settings.dayRate : shift.hours * store.data.settings.rate
            total += pay + shift.tips
        }
        return Format.round2(total)
    }
}
