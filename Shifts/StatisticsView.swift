import SwiftUI

struct StatisticsView: View {
    @EnvironmentObject private var store: Store
    @State private var month = StatisticsView.startOfMonth(Date())
    @State private var period: SummaryPeriod = .month

    enum SummaryPeriod: String, CaseIterable {
        case month = "Месяц"
        case all = "Всё время"
    }

    static func startOfMonth(_ date: Date) -> Date {
        let calendar = Calendar(identifier: .gregorian)
        return calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
    }

    private var total: Store.Stats { store.stats() }
    private var monthly: Store.Stats { store.stats(monthPrefix: Format.monthKey(month)) }
    private var currency: String { store.data.settings.currency }
    private var summary: Store.Stats { period == .month ? monthly : total }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                SectionTitle(text: "Сводка")

                Picker("Период", selection: $period) {
                    ForEach(SummaryPeriod.allCases, id: \.self) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                Text(period == .month ? Format.monthTitle(month) : "За всё время")
                    .font(.footnote)
                    .foregroundStyle(Color.appHint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)

                summaryCard

                SectionTitle(text: "Доход")
                    .padding(.top, 8)

                monthNav

                EarningsChartView(monthKey: Format.monthKey(month))
                    .padding(16)
                    .card()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
    }

    private var summaryCard: some View {
        let stats = summary
        return VStack(spacing: 0) {
            statRow("Смен", String(stats.shifts))
            Divider().padding(.leading, 16)
            statRow("Выходных", String(stats.offs))
            Divider().padding(.leading, 16)
            statRow("Часов", Format.hours(stats.hours) + " ч")
            Divider().padding(.leading, 16)
            statRow("По ставке", Format.money(stats.pay, currency))
            Divider().padding(.leading, 16)
            statRow("Чаевые", Format.money(stats.tips, currency))
            Divider().padding(.leading, 16)
            statRow("Всего", Format.money(stats.total, currency), accent: true)
        }
        .card()
    }

    private var monthNav: some View {
        HStack(spacing: 8) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 34, height: 30)
            }
            .buttonStyle(.plain)

            Text(Format.monthTitle(month))
                .font(.headline)
                .frame(maxWidth: .infinity)

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 34, height: 30)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 4)
    }

    private func shiftMonth(_ delta: Int) {
        let calendar = Calendar(identifier: .gregorian)
        if let next = calendar.date(byAdding: .month, value: delta, to: month) {
            month = next
        }
    }

    private func statRow(_ title: String, _ value: String, accent: Bool = false) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(accent ? Color.accentColor : Color.primary)
            Spacer()
            Text(value)
                .foregroundStyle(accent ? Color.accentColor : Color.secondary)
                .monospacedDigit()
        }
        .font(.body)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
