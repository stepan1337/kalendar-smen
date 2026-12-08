import Foundation
import Combine

@MainActor
final class Store: ObservableObject {
    @Published private(set) var data: AppData
    @Published private(set) var resetVersion = 0

    init() {
        var initial: AppData?

        if let url = Store.storageURL(), let raw = try? Data(contentsOf: url) {
            if let decoded = try? JSONDecoder().decode(AppData.self, from: raw) {
                initial = decoded
            } else {
                let backup = url.deletingLastPathComponent()
                    .appendingPathComponent("data.corrupt-\(Int(Date().timeIntervalSince1970)).json")
                try? raw.write(to: backup)
            }
        }

        if initial == nil,
           let url = Bundle.main.url(forResource: "Seed", withExtension: "json"),
           let raw = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(AppData.self, from: raw) {
            initial = decoded
        }

        var value = initial ?? AppData()
        if value.types.isEmpty {
            value.types = [
                ShiftType(id: 1, name: "Смена", kind: .work),
                ShiftType(id: 2, name: "Выходной", kind: .off)
            ]
            value.nextTypeID = max(value.nextTypeID, 3)
        }
        data = value
        save()
    }

    func replaceAll(_ new: AppData) {
        data = new
        resetVersion += 1
        save()
    }

    func resetAll() {
        var fresh = AppData()
        fresh.types = [
            ShiftType(id: 1, name: "Смена", kind: .work),
            ShiftType(id: 2, name: "Выходной", kind: .off)
        ]
        fresh.nextTypeID = 3
        data = fresh
        resetVersion += 1
        save()
    }

    // MARK: - Storage

    private static func storageURL() -> URL? {
        let manager = FileManager.default
        guard let base = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let folder = base.appendingPathComponent("Shifts", isDirectory: true)
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("data.json")
    }

    func save() {
        guard let url = Store.storageURL() else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let raw = try? encoder.encode(data) else { return }
        try? raw.write(to: url, options: .atomic)
    }

    // MARK: - Dates

    static func dayString(_ date: Date) -> String {
        Format.dayString(date)
    }

    static func date(fromDay day: String) -> Date? {
        Format.date(fromDay: day)
    }

    static func today() -> String {
        Format.today()
    }

    // MARK: - Lookups

    func type(for id: Int?) -> ShiftType? {
        guard let id else { return nil }
        return data.types.first { $0.id == id }
    }

    func shift(on day: String) -> Shift? {
        data.shifts.first { $0.day == day }
    }

    func shifts(of typeID: Int) -> Int {
        data.shifts.filter { $0.typeID == typeID }.count
    }

    func lastHours() -> Double {
        let sorted = data.shifts.sorted { $0.updatedAt > $1.updatedAt }
        for shift in sorted {
            guard let type = type(for: shift.typeID), type.kind == .work, shift.hours > 0 else { continue }
            return shift.hours
        }
        return 8
    }

    var payMode: PayMode { data.settings.payMode }

    func shiftPay(_ shift: Shift) -> Double {
        guard let type = type(for: shift.typeID), type.kind == .work else { return 0 }
        return payMode == .day ? data.settings.dayRate : shift.hours * data.settings.rate
    }

    // MARK: - Stats

    struct Stats {
        var shifts = 0
        var offs = 0
        var hours: Double = 0
        var tips: Double = 0
        var pay: Double = 0
        var paid: Double = 0
        var paidCount = 0

        /// Ожидаемая сумма: расчёт по ставке плюс чаевые.
        var planned: Double { Format.round2(pay + tips) }
        /// Совместимость со старым кодом: «Всего» — это планируемый заработок.
        var total: Double { planned }
    }

    func stats(monthPrefix: String? = nil) -> Stats {
        if let monthPrefix {
            return stats(for: data.shifts.filter { $0.day.hasPrefix(monthPrefix) })
        }
        return stats(for: data.shifts)
    }

    func stats(in period: ExportPeriod) -> Stats {
        stats(for: data.shifts.filter { period.contains($0.day) })
    }

    func periodData(for period: ExportPeriod) -> PeriodData {
        let shifts = data.shifts
            .filter { period.contains($0.day) }
            .sorted { $0.day < $1.day }
        let typeMap = Dictionary(uniqueKeysWithValues: data.types.map { ($0.id, $0) })
        let rows = shifts.compactMap { shift -> ExportRow? in
            guard let type = typeMap[shift.typeID] else { return nil }
            return ExportRow(shift: shift, type: type, pay: shiftPay(shift))
        }
        let notes = (data.notes ?? [:]).filter {
            period.contains($0.key) && !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return PeriodData(
            period: period,
            rows: rows,
            stats: stats(for: shifts),
            types: typeMap,
            notes: notes,
            settings: data.settings
        )
    }

    func exportData(for period: ExportPeriod) -> AppData {
        let shifts = data.shifts.filter { period.contains($0.day) }
        let notes = (data.notes ?? [:]).filter {
            period.contains($0.key) && !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        let nextShiftID = (shifts.map(\.id).max() ?? 0) + 1
        let nextTypeID = max(data.nextTypeID, (data.types.map(\.id).max() ?? 0) + 1)
        return AppData(
            types: data.types,
            shifts: shifts,
            settings: data.settings,
            nextTypeID: nextTypeID,
            nextShiftID: nextShiftID,
            notes: notes
        )
    }

    private func stats(for shifts: [Shift]) -> Stats {
        var result = Stats()
        for shift in shifts {
            guard let type = type(for: shift.typeID) else { continue }
            if type.kind == .work {
                result.shifts += 1
                result.hours += shift.hours
                result.tips += shift.tips
                result.pay += payMode == .day ? data.settings.dayRate : shift.hours * data.settings.rate
                if let paid = shift.paid {
                    result.paid += paid
                    result.paidCount += 1
                }
            } else if type.kind == .off {
                result.offs += 1
            }
        }
        result.hours = Format.round2(result.hours)
        result.pay = Format.round2(result.pay)
        result.tips = Format.round2(result.tips)
        result.paid = Format.round2(result.paid)
        return result
    }

    // MARK: - Mutations

    func setShift(day: String, typeID: Int, hours: Double, tips: Double, paid: Double? = nil) {
        let stamp = Int(Date().timeIntervalSince1970)
        if let index = data.shifts.firstIndex(where: { $0.day == day }) {
            data.shifts[index].typeID = typeID
            data.shifts[index].hours = hours
            data.shifts[index].tips = tips
            data.shifts[index].paid = paid
            data.shifts[index].updatedAt = stamp
        } else {
            data.shifts.append(Shift(id: data.nextShiftID, day: day, typeID: typeID, hours: hours, tips: tips, updatedAt: stamp, paid: paid))
            data.nextShiftID += 1
        }
        save()
    }

    func clearShift(day: String) {
        data.shifts.removeAll { $0.day == day }
        save()
    }

    func updateHours(day: String, hours: Double) {
        guard let index = data.shifts.firstIndex(where: { $0.day == day }) else { return }
        data.shifts[index].hours = hours
        data.shifts[index].updatedAt = Int(Date().timeIntervalSince1970)
        save()
    }

    func updateTips(day: String, tips: Double) {
        guard let index = data.shifts.firstIndex(where: { $0.day == day }) else { return }
        data.shifts[index].tips = tips
        data.shifts[index].updatedAt = Int(Date().timeIntervalSince1970)
        save()
    }

    @discardableResult
    func addType(name: String, kind: ShiftKind, colorHex: String? = nil) -> ShiftType {
        let type = ShiftType(id: data.nextTypeID, name: name, kind: kind, colorHex: colorHex)
        data.nextTypeID += 1
        data.types.append(type)
        save()
        return type
    }

    func updateType(id: Int, name: String, kind: ShiftKind, colorHex: String? = nil) {
        guard let index = data.types.firstIndex(where: { $0.id == id }) else { return }
        data.types[index].name = name
        data.types[index].kind = kind
        data.types[index].colorHex = colorHex
        save()
    }

    func deleteType(id: Int) {
        guard shifts(of: id) == 0 else { return }
        data.types.removeAll { $0.id == id }
        save()
    }

    func note(for day: String) -> String {
        data.notes?[day] ?? ""
    }

    func setNote(day: String, note: String) {
        var notes = data.notes ?? [:]
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            notes.removeValue(forKey: day)
        } else {
            notes[day] = note
        }
        data.notes = notes
        save()
    }

    func updateSettings(_ mutate: (inout Settings) -> Void) {
        mutate(&data.settings)
        save()
    }
}
