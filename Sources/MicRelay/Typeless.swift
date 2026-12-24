import Foundation
import SQLite3

struct Typeless: DictationAdapter {
    let id = "typeless"
    let name = "Typeless"
    let timeout = 30.0
    var db = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Typeless/typeless.db")
    var available: Bool { FileManager.default.isReadableFile(atPath: db.path) }

    enum HistoryError: Error { case unavailable }

    private func last() throws -> (id: Int64, updated: String, status: String, age: Double) {
        var handle: OpaquePointer?
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement); sqlite3_close(handle) }
        let sql = """
            SELECT rowid, coalesce(updated_at,''), coalesce(status,''),
                   (julianday('now')-julianday(updated_at))*86400
            FROM history ORDER BY rowid DESC LIMIT 1
            """
        guard sqlite3_open_v2(db.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK
        else { throw HistoryError.unavailable }
        switch sqlite3_step(statement) {
        case SQLITE_DONE: return (0, "", "", 0)
        case SQLITE_ROW:
            return (sqlite3_column_int64(statement, 0),
                    String(cString: sqlite3_column_text(statement, 1)),
                    String(cString: sqlite3_column_text(statement, 2)),
                    sqlite3_column_double(statement, 3))
        default: throw HistoryError.unavailable
        }
    }

    func snapshot(for bundle: String) throws -> Probe {
        let before = try last()
        return {
            guard let row = try? last(), row.id > before.id ||
                (row.id == before.id && row.updated > before.updated) else { return .waiting }
            if row.status == "transcript" { return .ready }
            if row.status == "dismissed" || (row.status.isEmpty && row.age > 5) { return .cancelled }
            return .waiting
        }
    }
}
