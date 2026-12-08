import Foundation

struct ExportRow: Identifiable {
    let shift: Shift
    let type: ShiftType?
    let pay: Double

    var id: Int { shift.id }
    var paid: Double? { shift.paid }
}

struct PeriodData {
    let period: ExportPeriod
    let rows: [ExportRow]
    let stats: Store.Stats
    let types: [Int: ShiftType]
    let notes: [String: String]
    let settings: Settings

    var hasRows: Bool { !rows.isEmpty }
    var hasNotes: Bool { !notes.isEmpty }
}
