import SwiftUI

struct ExportPeriodPicker: View {
    @Binding var period: ExportPeriod

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Тип периода", selection: $period.kind) {
                ForEach(ExportPeriodKind.allCases) { kind in
                    Text(kind.rawValue).tag(kind)
                }
            }
            .pickerStyle(.segmented)

            switch period.kind {
            case .month:
                monthControls
            case .day:
                DatePicker("День", selection: dayBinding, displayedComponents: .date)
            case .range:
                rangeControls
            }

            quickButton
        }
        .environment(\.locale, Locale(identifier: "ru_RU"))
    }

    private var monthControls: some View {
        HStack(spacing: 8) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 34, height: 30)
            }
            .buttonStyle(.plain)

            DatePicker("", selection: monthBinding, displayedComponents: .date)
                .labelsHidden()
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
    }

    private var rangeControls: some View {
        VStack(spacing: 8) {
            DatePicker("С", selection: startBinding, displayedComponents: .date)
            DatePicker("По", selection: endBinding, displayedComponents: .date)

            if !period.isValidRange {
                Text("Начальная дата позже конечной — при экспорте даты будут поменяны местами.")
                    .font(.caption)
                    .foregroundStyle(Color.red)
            }
        }
    }

    @ViewBuilder
    private var quickButton: some View {
        switch period.kind {
        case .month:
            Button("Текущий месяц") { period = ExportPeriod.currentMonth() }
                .font(.caption)
        case .day:
            Button("Сегодня") {
                period = ExportPeriod(kind: .day, day: Format.today())
            }
            .font(.caption)
        case .range:
            Button("Этот месяц") {
                let now = Date()
                period = ExportPeriod(
                    kind: .range,
                    month: now,
                    day: Format.today(),
                    start: ExportPeriod.firstDay(of: now),
                    end: ExportPeriod.lastDay(of: now)
                )
            }
            .font(.caption)
        }
    }

    private var monthBinding: Binding<Date> {
        Binding(
            get: { period.month },
            set: { period.month = ExportPeriod.startOfMonth($0) }
        )
    }

    private var dayBinding: Binding<Date> {
        Binding(
            get: { Format.date(fromDay: period.day) ?? Date() },
            set: { period.day = Format.dayString($0) }
        )
    }

    private var startBinding: Binding<Date> {
        Binding(
            get: { Format.date(fromDay: period.start) ?? Date() },
            set: { period.start = Format.dayString($0) }
        )
    }

    private var endBinding: Binding<Date> {
        Binding(
            get: { Format.date(fromDay: period.end) ?? Date() },
            set: { period.end = Format.dayString($0) }
        )
    }

    private func shiftMonth(_ delta: Int) {
        guard let next = calendar.date(byAdding: .month, value: delta, to: period.month) else { return }
        period.month = ExportPeriod.startOfMonth(next)
    }
}
