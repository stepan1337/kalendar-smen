import SwiftUI
#if os(iOS)
import UIKit
#endif

private struct DayDraft: Equatable {
    var typeID: Int?
    var hours: String
    var tips: String
    var paid: String
    var note: String
}

struct ScheduleView: View {
    @EnvironmentObject private var store: Store

    @State private var month: Date = ScheduleView.startOfMonth(Date())
    @State private var selectedDay: String = Store.today()
    @State private var draft = DayDraft(typeID: nil, hours: "", tips: "", paid: "", note: "")
    @State private var pendingDay: String?
    @State private var showLeaveDialog = false
    @State private var showDeleteDialog = false
    @State private var keyboardVisible = false
    @State private var noteHeight: CGFloat = 86
    @State private var noteFocused = false

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
    private let weekdays = ["пн", "вт", "ср", "чт", "пт", "сб", "вс"]

    static func startOfMonth(_ date: Date) -> Date {
        CalendarMonth.startOfMonth(date)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    calendarCard
                    dayCard.id("dayCard")
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
            .safeAreaInset(edge: .bottom) {
                if keyboardVisible {
                    keyboardBar
                } else if isDirty {
                    saveBar
                }
            }
            .scrollDismissesKeyboard(noteFocused ? .never : .interactively)
            .onAppear {
                loadDraft()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                keyboardVisible = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardVisible = false
            }
            .onChange(of: selectedDay) { _, _ in
                loadDraft()
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo("dayCard", anchor: .top)
                }
            }
            .onChange(of: noteFocused) { _, focused in
                guard focused else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        proxy.scrollTo("noteEditor", anchor: .center)
                    }
                }
            }
            .onChange(of: store.resetVersion) { _, _ in
                pendingDay = nil
                showLeaveDialog = false
                loadDraft()
            }
        }
    }

    // MARK: - Calendar

    private var slots: [CalendarDay] {
        CalendarMonth.slots(for: month)
    }

    private var calendarCard: some View {
        VStack(spacing: 8) {
            HStack {
                Button {
                    shiftMonth(-1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 36, height: 32)
                }

                Button {
                    month = ScheduleView.startOfMonth(Date())
                    selectDay(Store.today())
                } label: {
                    Text(Format.monthTitle(month))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }

                Button {
                    shiftMonth(1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 36, height: 32)
                }
            }
            .buttonStyle(.plain)

            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { name in
                    Text(name)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Color.appHint)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(slots) { slot in
                    dayCell(slot)
                }
            }
        }
        .padding(12)
        .card()
        .confirmationDialog("Несохранённые изменения", isPresented: $showLeaveDialog, titleVisibility: .visible) {
            Button("Сохранить") {
                saveDraft()
                if let day = pendingDay { selectedDay = day }
                pendingDay = nil
            }
            Button("Не сохранять", role: .destructive) {
                if let day = pendingDay { selectedDay = day }
                pendingDay = nil
            }
            Button("Отмена", role: .cancel) { pendingDay = nil }
        } message: {
            Text("Изменения за \(Format.dayTitle(selectedDay)) не сохранены.")
        }
    }

    @ViewBuilder
    private func dayCell(_ slot: CalendarDay) -> some View {
        if let day = slot.day, let number = slot.number {
            let shift = store.shift(on: day)
            let type = store.type(for: shift?.typeID)
            let isWork = type?.kind == .work
            let isOff = type?.kind == .off
            let isEvent = type?.kind == .event
            let tint = type?.color
            let isSelected = day == selectedDay
            let isToday = day == Store.today()

            Button {
                selectDay(day)
            } label: {
                VStack(spacing: 2) {
                    Text("\(number)")
                        .font(.subheadline.weight(isSelected || isToday ? .semibold : .regular))
                        .foregroundStyle(isWork || isEvent ? (tint ?? Color.primary) : Color.primary)
                    if let type {
                        Text(type.name)
                            .font(.system(size: 8.5))
                            .foregroundStyle(isOff ? Color.secondary : (tint ?? Color.secondary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                            .allowsTightening(true)
                            .padding(.horizontal, 1)
                    }
                    if isWork, let shift, shift.hours > 0 {
                        Text(Format.hours(shift.hours) + " ч")
                            .font(.system(size: 8.5))
                            .foregroundStyle((tint ?? Color.accentColor).opacity(0.85))
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(type == nil ? Color.clear : (tint ?? Color.appField).opacity(isOff ? 0.14 : 0.18))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(
                            isSelected ? Color.accentColor : (isToday ? Color.primary.opacity(0.55) : Color.clear),
                            lineWidth: isSelected ? 2 : (isToday ? 1.5 : 1)
                        )
                )
                .overlay(alignment: .topTrailing) {
                    if !store.note(for: day).isEmpty {
                        Circle()
                            .fill(Color.secondary.opacity(0.75))
                            .frame(width: 4, height: 4)
                            .padding(5)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            Color.clear.frame(height: 54)
        }
    }

    private func shiftMonth(_ delta: Int) {
        if let next = calendar.date(byAdding: .month, value: delta, to: month) {
            month = next
        }
    }

    // MARK: - Day card

    private var dayCard: some View {
        let draftType = store.type(for: draft.typeID)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text(Format.dayTitle(selectedDay).uppercased())
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.appHint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 8)
                if isDirty {
                    Text("не сохранено")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Color.orange)
                }
                if draftType?.kind == .work {
                    Text(Format.money(draftTotal, store.data.settings.currency))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 104), spacing: 8)],
                alignment: .leading,
                spacing: 8
            ) {
                ForEach(store.data.types) { type in
                    chip(title: type.name, active: draft.typeID == type.id, color: type.color) {
                        pick(type)
                    }
                }
            }
            .padding(.vertical, 1)

            if let draftType {
                Button {
                    hideKeyboard()
                    draft.typeID = nil
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash")
                        Text(deleteTitle(for: draftType))
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.red)
                    .padding(.vertical, 2)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if draftType?.kind == .work {
                HStack(spacing: 0) {
                    field(label: "Часов", text: $draft.hours)
                    Divider().frame(height: 34)
                    field(label: "Чаевые", text: $draft.tips)
                        .padding(.leading, 12)
                    Divider().frame(height: 34)
                    field(label: "Выплата", text: $draft.paid)
                        .padding(.leading, 12)
                }
                .padding(12)
                .background(Color.appField, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            earnings

            VStack(alignment: .leading, spacing: 6) {
                Text("Заметка на день")
                    .font(.caption)
                    .foregroundStyle(Color.appHint)
                ZStack(alignment: .topLeading) {
                    if draft.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("Дела, комментарии, напоминания…")
                            .font(.subheadline)
                            .foregroundStyle(Color.appHint.opacity(0.7))
                            .padding(.top, 6)
                    }
#if os(iOS)
                    NoteEditor(
                        text: $draft.note,
                        height: $noteHeight,
                        onFocusChanged: { noteFocused = $0 }
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: noteHeight)
#else
                    TextEditor(text: $draft.note)
                        .font(.subheadline)
                        .frame(minHeight: 72, maxHeight: 110)
                        .scrollContentBackground(.hidden)
                        .padding(2)
#endif
                }
                .padding(8)
                .background(Color.appField, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id("noteEditor")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .alert("Удалить смену за \(Format.dayTitle(selectedDay))?", isPresented: $showDeleteDialog) {
            Button("Удалить", role: .destructive) {
                store.clearShift(day: selectedDay)
                loadDraft()
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Отметка, часы, чаевые и фактическая выплата будут удалены. Заметка за этот день сохранится.")
        }
    }

    private func deleteTitle(for type: ShiftType) -> String {
        switch type.kind {
        case .work: return "Удалить смену"
        case .off: return "Удалить выходной"
        case .event: return "Удалить событие"
        }
    }

    private func chip(title: String, active: Bool, color: Color?, action: @escaping () -> Void) -> some View {
        Button {
            hideKeyboard()
            action()
        } label: {
            HStack(spacing: 6) {
                if let color {
                    Circle()
                        .fill(active ? Color.white.opacity(0.9) : color)
                        .frame(width: 7, height: 7)
                }
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(active ? (color ?? Color.accentColor) : Color.appField)
            )
            .foregroundStyle(active ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func field(label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.appHint)
#if os(iOS)
            NumericField(text: text)
                .frame(height: 24)
#else
            TextField("0", text: text)
                .font(.body)
#endif
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var draftTotal: Double {
        guard let type = store.type(for: draft.typeID), type.kind == .work else { return 0 }
        let hours = Format.parse(draft.hours)
        let pay = store.payMode == .day ? store.data.settings.dayRate : hours * store.data.settings.rate
        return pay + Format.parse(draft.tips)
    }

    @ViewBuilder
    private var earnings: some View {
        if let type = store.type(for: draft.typeID) {
            if type.kind == .work {
                let hours = Format.parse(draft.hours)
                let tips = Format.parse(draft.tips)
                let paid = Format.parse(draft.paid)
                let currency = store.data.settings.currency
                let dayMode = store.payMode == .day
                let pay = dayMode ? store.data.settings.dayRate : hours * store.data.settings.rate
                let planned = pay + tips
                let detail = dayMode
                    ? "1 смена × " + Format.money(store.data.settings.dayRate, currency)
                    : Format.hours(hours) + " ч × " + Format.money(store.data.settings.rate, currency)

                VStack(spacing: 0) {
                    moneyRow(
                        title: dayMode ? "Оплата смены" : "Отработано часов",
                        detail: detail,
                        value: pay,
                        currency: currency
                    )
                    Divider().padding(.leading, 12)
                    moneyRow(title: "Чаевые", detail: nil, value: tips, currency: currency)
                    Divider().padding(.leading, 12)
                    moneyRow(title: "Планируемый заработок", detail: "оплата + чаевые", value: planned, currency: currency, accent: true)
                    if paid > 0 {
                        Divider().padding(.leading, 12)
                        moneyRow(title: "Фактическая выплата", detail: nil, value: paid, currency: currency)
                        if planned - paid > 0 {
                            Divider().padding(.leading, 12)
                            moneyRow(title: "Осталось получить", detail: nil, value: planned - paid, currency: currency)
                        }
                    }
                }
                .background(Color.appField, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else if type.kind == .event {
                Text("Событие")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(type.color)
            } else {
                Text("Выходной день")
                    .font(.footnote)
                    .foregroundStyle(Color.appHint)
            }
        } else {
            Text("Нажми на тип, чтобы отметить день.")
                .font(.footnote)
                .foregroundStyle(Color.appHint)
        }
    }

    private func moneyRow(title: String, detail: String?, value: Double, currency: String, accent: Bool = false) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(accent ? .subheadline.weight(.semibold) : .subheadline)
                    .foregroundStyle(accent ? Color.accentColor : Color.primary)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(Color.appHint)
                }
            }
            Spacer(minLength: 8)
            Text(Format.money(value, currency))
                .font(accent ? .headline.weight(.semibold) : .subheadline.weight(.medium))
                .foregroundStyle(accent ? Color.accentColor : Color.primary)
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, accent ? 10 : 8)
    }

    private var isDirty: Bool {
        let shift = store.shift(on: selectedDay)
        if shift?.typeID != draft.typeID { return true }
        let savedNote = store.note(for: selectedDay).trimmingCharacters(in: .whitespacesAndNewlines)
        let draftNote = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        if savedNote != draftNote { return true }
        guard let type = store.type(for: draft.typeID), type.kind == .work else { return false }
        if Format.round2(Format.parse(draft.hours)) != Format.round2(shift?.hours ?? 0) { return true }
        if Format.round2(Format.parse(draft.tips)) != Format.round2(shift?.tips ?? 0) { return true }
        let paidText = draft.paid.trimmingCharacters(in: .whitespacesAndNewlines)
        let draftPaid = paidText.isEmpty ? nil : Format.round2(Format.parse(paidText))
        let savedPaid = shift?.paid.map { Format.round2($0) }
        if draftPaid != savedPaid { return true }
        return false
    }

    private func selectDay(_ day: String) {
        hideKeyboard()
        guard day != selectedDay else { return }
        if isDirty {
            pendingDay = day
            showLeaveDialog = true
        } else {
            selectedDay = day
        }
    }

    private func requestSave() {
        hideKeyboard()
        if draft.typeID == nil, store.shift(on: selectedDay) != nil {
            showDeleteDialog = true
            return
        }
        saveDraft()
    }

    private func saveDraft() {
        store.setNote(day: selectedDay, note: draft.note)
        guard let type = store.type(for: draft.typeID) else {
            store.clearShift(day: selectedDay)
            loadDraft()
            return
        }
        let existing = store.shift(on: selectedDay)
        let hours = type.kind == .work ? Format.parse(draft.hours) : (existing?.hours ?? 0)
        let tips = type.kind == .work ? Format.parse(draft.tips) : (existing?.tips ?? 0)
        let paidText = draft.paid.trimmingCharacters(in: .whitespacesAndNewlines)
        let paid = type.kind == .work && !paidText.isEmpty ? Format.parse(paidText) : nil
        store.setShift(day: selectedDay, typeID: type.id, hours: hours, tips: tips, paid: paid)
        loadDraft()
    }

    private func pick(_ type: ShiftType?) {
        guard let type else {
            draft.typeID = nil
            return
        }
        draft.typeID = type.id
        guard type.kind == .work else { return }
        let existing = store.shift(on: selectedDay)
        if draft.hours.trimmingCharacters(in: .whitespaces).isEmpty {
            if let hours = existing?.hours, hours > 0 {
                draft.hours = Format.hours(hours)
            } else {
                draft.hours = Format.hours(store.lastHours())
            }
        }
        if draft.tips.trimmingCharacters(in: .whitespaces).isEmpty, let tips = existing?.tips, tips > 0 {
            draft.tips = Format.hours(tips)
        }
    }

    private func loadDraft() {
        let shift = store.shift(on: selectedDay)
        draft = DayDraft(
            typeID: shift?.typeID,
            hours: shift.map { $0.hours > 0 ? Format.hours($0.hours) : "" } ?? "",
            tips: shift.map { $0.tips > 0 ? Format.hours($0.tips) : "" } ?? "",
            paid: shift.flatMap { $0.paid }.map { Format.hours($0) } ?? "",
            note: store.note(for: selectedDay)
        )
    }

    // MARK: - Stats

    private var isDeleting: Bool {
        draft.typeID == nil && store.shift(on: selectedDay) != nil
    }

    private var keyboardBar: some View {
        HStack(spacing: 8) {
            if isDirty {
                Button("Готово") { hideKeyboard() }
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                Spacer(minLength: 4)

                Button("Отменить") {
                    hideKeyboard()
                    loadDraft()
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                if isDeleting, let shift = store.shift(on: selectedDay), let type = store.type(for: shift.typeID) {
                    Button {
                        hideKeyboard()
                        requestSave()
                    } label: {
                        Text(deleteTitle(for: type))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .controlSize(.large)
                } else {
                    Button {
                        hideKeyboard()
                        requestSave()
                    } label: {
                        Text("Сохранить")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            } else {
                Spacer()
                Button("Готово") { hideKeyboard() }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial)
    }

    private var saveBar: some View {
        HStack(spacing: 10) {
            Button("Отменить") {
                hideKeyboard()
                loadDraft()
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            if isDeleting, let shift = store.shift(on: selectedDay), let type = store.type(for: shift.typeID) {
                Button {
                    hideKeyboard()
                    requestSave()
                } label: {
                    Text(deleteTitle(for: type))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .controlSize(.large)
            } else {
                Button {
                    hideKeyboard()
                    requestSave()
                } label: {
                    Text("Сохранить")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial)
    }

}