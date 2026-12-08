import Foundation
import SQLite3

enum BackupError: LocalizedError {
    case sqlite(String)
    case invalidFile

    var errorDescription: String? {
        switch self {
        case .sqlite(let message): return message
        case .invalidFile: return "Это не файл резервной копии «Смен»."
        }
    }
}

enum BackupManager {
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    static func export(_ data: AppData) throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HH-mm"
        let name = "Смены-\(formatter.string(from: Date())).db"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: url)

        var handle: OpaquePointer?
        guard sqlite3_open(url.path, &handle) == SQLITE_OK, let db = handle else {
            throw BackupError.sqlite("Не удалось создать файл резервной копии.")
        }
        defer { sqlite3_close(db) }

        try exec(db, "CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);")
        try exec(db, "CREATE TABLE types (id INTEGER PRIMARY KEY, name TEXT, kind TEXT, colorHex TEXT);")
        try exec(db, "CREATE TABLE shifts (id INTEGER PRIMARY KEY, day TEXT, typeID INTEGER, hours REAL, tips REAL, updatedAt INTEGER, paid REAL);")
        try exec(db, "CREATE TABLE notes (day TEXT PRIMARY KEY, note TEXT);")
        try exec(db, "CREATE TABLE settings (rate REAL, dayRate REAL, payMode TEXT, currency TEXT, theme TEXT);")

        let typeSQL = "INSERT INTO types (id, name, kind, colorHex) VALUES (?, ?, ?, ?);"
        for type in data.types {
            let stmt = try prepare(db, typeSQL)
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, Int64(type.id))
            bindText(stmt, 2, type.name)
            bindText(stmt, 3, type.kind.rawValue)
            bindText(stmt, 4, type.colorHex)
            try step(db, stmt)
        }

        let shiftSQL = "INSERT INTO shifts (id, day, typeID, hours, tips, updatedAt, paid) VALUES (?, ?, ?, ?, ?, ?, ?);"
        for shift in data.shifts {
            let stmt = try prepare(db, shiftSQL)
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, Int64(shift.id))
            bindText(stmt, 2, shift.day)
            sqlite3_bind_int64(stmt, 3, Int64(shift.typeID))
            sqlite3_bind_double(stmt, 4, shift.hours)
            sqlite3_bind_double(stmt, 5, shift.tips)
            sqlite3_bind_int64(stmt, 6, Int64(shift.updatedAt))
            if let paid = shift.paid {
                sqlite3_bind_double(stmt, 7, paid)
            } else {
                sqlite3_bind_null(stmt, 7)
            }
            try step(db, stmt)
        }

        let noteSQL = "INSERT INTO notes (day, note) VALUES (?, ?);"
        for (day, note) in data.notes ?? [:] {
            let stmt = try prepare(db, noteSQL)
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, day)
            bindText(stmt, 2, note)
            try step(db, stmt)
        }

        let settings = data.settings
        let settingsSQL = "INSERT INTO settings (rate, dayRate, payMode, currency, theme) VALUES (?, ?, ?, ?, ?);"
        let settingsStmt = try prepare(db, settingsSQL)
        defer { sqlite3_finalize(settingsStmt) }
        sqlite3_bind_double(settingsStmt, 1, settings.rate)
        sqlite3_bind_double(settingsStmt, 2, settings.dayRate)
        bindText(settingsStmt, 3, settings.payMode.rawValue)
        bindText(settingsStmt, 4, settings.currency)
        bindText(settingsStmt, 5, settings.theme.rawValue)
        try step(db, settingsStmt)

        let metaSQL = "INSERT INTO meta (key, value) VALUES (?, ?);"
        for (key, value) in [
            ("version", "2"),
            ("nextTypeID", String(data.nextTypeID)),
            ("nextShiftID", String(data.nextShiftID))
        ] {
            let stmt = try prepare(db, metaSQL)
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, 1, key)
            bindText(stmt, 2, value)
            try step(db, stmt)
        }

        return url
    }

    static func load(from url: URL) throws -> AppData {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db = handle else {
            throw BackupError.invalidFile
        }
        defer { sqlite3_close(db) }

        var types: [ShiftType] = []
        let typeStmt = try prepare(db, "SELECT id, name, kind, colorHex FROM types ORDER BY id;")
        defer { sqlite3_finalize(typeStmt) }
        while sqlite3_step(typeStmt) == SQLITE_ROW {
            types.append(ShiftType(
                id: Int(sqlite3_column_int64(typeStmt, 0)),
                name: text(typeStmt, 1) ?? "",
                kind: ShiftKind(rawValue: text(typeStmt, 2) ?? "") ?? .work,
                colorHex: text(typeStmt, 3)
            ))
        }

        var shifts: [Shift] = []
        let hasPaid = hasColumn(db, table: "shifts", column: "paid")
        let shiftColumns = hasPaid
            ? "id, day, typeID, hours, tips, updatedAt, paid"
            : "id, day, typeID, hours, tips, updatedAt, NULL"
        let shiftStmt = try prepare(db, "SELECT \(shiftColumns) FROM shifts ORDER BY id;")
        defer { sqlite3_finalize(shiftStmt) }
        while sqlite3_step(shiftStmt) == SQLITE_ROW {
            let paid: Double? = hasPaid && sqlite3_column_type(shiftStmt, 6) != SQLITE_NULL
                ? sqlite3_column_double(shiftStmt, 6)
                : nil
            shifts.append(Shift(
                id: Int(sqlite3_column_int64(shiftStmt, 0)),
                day: text(shiftStmt, 1) ?? "",
                typeID: Int(sqlite3_column_int64(shiftStmt, 2)),
                hours: sqlite3_column_double(shiftStmt, 3),
                tips: sqlite3_column_double(shiftStmt, 4),
                updatedAt: Int(sqlite3_column_int64(shiftStmt, 5)),
                paid: paid
            ))
        }

        var notes: [String: String] = [:]
        let noteStmt = try prepare(db, "SELECT day, note FROM notes;")
        defer { sqlite3_finalize(noteStmt) }
        while sqlite3_step(noteStmt) == SQLITE_ROW {
            guard let day = text(noteStmt, 0) else { continue }
            notes[day] = text(noteStmt, 1) ?? ""
        }

        var settings = Settings()
        let settingsStmt = try prepare(db, "SELECT rate, dayRate, payMode, currency, theme FROM settings LIMIT 1;")
        defer { sqlite3_finalize(settingsStmt) }
        if sqlite3_step(settingsStmt) == SQLITE_ROW {
            settings.rate = sqlite3_column_double(settingsStmt, 0)
            settings.dayRate = sqlite3_column_double(settingsStmt, 1)
            settings.payMode = PayMode(rawValue: text(settingsStmt, 2) ?? "") ?? .hour
            settings.currency = text(settingsStmt, 3) ?? "₽"
            settings.theme = AppTheme(rawValue: text(settingsStmt, 4) ?? "") ?? .system
        }

        var nextTypeID = (types.map(\.id).max() ?? 0) + 1
        var nextShiftID = (shifts.map(\.id).max() ?? 0) + 1
        let metaStmt = try prepare(db, "SELECT key, value FROM meta;")
        defer { sqlite3_finalize(metaStmt) }
        while sqlite3_step(metaStmt) == SQLITE_ROW {
            guard let key = text(metaStmt, 0), let value = text(metaStmt, 1) else { continue }
            if key == "nextTypeID", let number = Int(value) { nextTypeID = max(nextTypeID, number) }
            if key == "nextShiftID", let number = Int(value) { nextShiftID = max(nextShiftID, number) }
        }

        guard !types.isEmpty || !shifts.isEmpty else { throw BackupError.invalidFile }

        return AppData(
            types: types,
            shifts: shifts,
            settings: settings,
            nextTypeID: nextTypeID,
            nextShiftID: nextShiftID,
            notes: notes
        )
    }

    private static func hasColumn(_ db: OpaquePointer, table: String, column: String) -> Bool {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "PRAGMA table_info(\(table));", -1, &stmt, nil) == SQLITE_OK, let stmt else {
            return false
        }
        defer { sqlite3_finalize(stmt) }
        while sqlite3_step(stmt) == SQLITE_ROW {
            if text(stmt, 1) == column { return true }
        }
        return false
    }

    private static func exec(_ db: OpaquePointer, _ sql: String) throws {
        var error: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &error) != SQLITE_OK {
            let message = error.map { String(cString: $0) } ?? "Ошибка SQLite"
            sqlite3_free(error)
            throw BackupError.sqlite(message)
        }
    }

    private static func prepare(_ db: OpaquePointer, _ sql: String) throws -> OpaquePointer {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
            throw BackupError.invalidFile
        }
        return stmt
    }

    private static func step(_ db: OpaquePointer, _ stmt: OpaquePointer) throws {
        if sqlite3_step(stmt) != SQLITE_DONE {
            throw BackupError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
    }

    private static func bindText(_ stmt: OpaquePointer, _ index: Int32, _ value: String?) {
        if let value {
            sqlite3_bind_text(stmt, index, value, -1, transient)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    private static func text(_ stmt: OpaquePointer, _ index: Int32) -> String? {
        guard let pointer = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: pointer)
    }
}
