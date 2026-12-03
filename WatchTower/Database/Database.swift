import Foundation
import SQLite3

// SQLITE_TRANSIENT Swift bridging
private let SQLITE_TRANSIENT_DESTRUCTOR = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

final class Database {
    static let shared = Database()

    private var db: OpaquePointer?

    var databaseURL: URL {
        let support = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support
            .appendingPathComponent("NOTORYX WATCHTOWER", isDirectory: true)
            .appendingPathComponent("watchtower.sqlite")
    }

    private init() {
        openDatabase()
    }

    private func openDatabase() {
        let dir = databaseURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        guard sqlite3_open(databaseURL.path, &db) == SQLITE_OK else {
            print("[DB] Failed to open: \(String(cString: sqlite3_errmsg(db)))")
            return
        }

        exec("PRAGMA journal_mode=WAL")
        exec("PRAGMA foreign_keys=ON")
        exec("PRAGMA synchronous=NORMAL")

        DatabaseMigrations.migrate(db: self)
    }

    // MARK: - Execute (no return)

    @discardableResult
    func exec(_ sql: String, bindings: [DatabaseValue] = []) -> Bool {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            print("[DB] Prepare error for '\(sql)': \(errorMessage)")
            return false
        }
        defer { sqlite3_finalize(stmt) }
        bind(stmt: stmt!, bindings: bindings)
        let rc = sqlite3_step(stmt)
        if rc != SQLITE_OK && rc != SQLITE_DONE && rc != SQLITE_ROW {
            print("[DB] Step error for '\(sql)': \(errorMessage)")
        }
        return rc == SQLITE_OK || rc == SQLITE_DONE
    }

    // MARK: - Execute a script of several statements

    // exec() prepares only the first statement of a string; schema scripts must go through here.
    @discardableResult
    func execScript(_ sql: String) -> Bool {
        var err: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, sql, nil, nil, &err)
        if rc != SQLITE_OK {
            let message = err.map { String(cString: $0) } ?? errorMessage
            print("[DB] Script error: \(message)")
            sqlite3_free(err)
            return false
        }
        return true
    }

    // MARK: - Insert (returns last row id)

    @discardableResult
    func insert(_ sql: String, bindings: [DatabaseValue] = []) -> Int64 {
        exec(sql, bindings: bindings)
        return sqlite3_last_insert_rowid(db)
    }

    // MARK: - Query (returns rows as [[String: Any]])

    func query(_ sql: String, bindings: [DatabaseValue] = []) -> [[String: DatabaseValue]] {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            print("[DB] Prepare error for '\(sql)': \(errorMessage)")
            return []
        }
        defer { sqlite3_finalize(stmt) }
        bind(stmt: stmt!, bindings: bindings)

        var rows: [[String: DatabaseValue]] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            var row: [String: DatabaseValue] = [:]
            let count = sqlite3_column_count(stmt)
            for i in 0..<count {
                let name = String(cString: sqlite3_column_name(stmt, i))
                row[name] = columnValue(stmt: stmt!, index: i)
            }
            rows.append(row)
        }
        return rows
    }

    // MARK: - Transaction

    func transaction(_ block: () throws -> Void) rethrows {
        exec("BEGIN")
        do {
            try block()
            exec("COMMIT")
        } catch {
            exec("ROLLBACK")
            throw error
        }
    }

    // MARK: - Schema version

    var userVersion: Int {
        get {
            let rows = query("PRAGMA user_version")
            return Int(rows.first?["user_version"]?.int64 ?? 0)
        }
        set { exec("PRAGMA user_version = \(newValue)") }
    }

    // MARK: - Helpers

    private var errorMessage: String {
        String(cString: sqlite3_errmsg(db))
    }

    private func bind(stmt: OpaquePointer, bindings: [DatabaseValue]) {
        for (i, value) in bindings.enumerated() {
            let idx = Int32(i + 1)
            switch value {
            case .null:
                sqlite3_bind_null(stmt, idx)
            case .int(let v):
                sqlite3_bind_int64(stmt, idx, v)
            case .real(let v):
                sqlite3_bind_double(stmt, idx, v)
            case .text(let v):
                sqlite3_bind_text(stmt, idx, v, -1, SQLITE_TRANSIENT_DESTRUCTOR)
            case .bool(let v):
                sqlite3_bind_int64(stmt, idx, v ? 1 : 0)
            }
        }
    }

    private func columnValue(stmt: OpaquePointer, index: Int32) -> DatabaseValue {
        switch sqlite3_column_type(stmt, index) {
        case SQLITE_INTEGER:
            return .int(sqlite3_column_int64(stmt, index))
        case SQLITE_FLOAT:
            return .real(sqlite3_column_double(stmt, index))
        case SQLITE_TEXT:
            if let ptr = sqlite3_column_text(stmt, index) {
                return .text(String(cString: ptr))
            }
            return .null
        default:
            return .null
        }
    }
}

// MARK: - DatabaseValue

enum DatabaseValue: Equatable {
    case null
    case int(Int64)
    case real(Double)
    case text(String)
    case bool(Bool)

    var int64: Int64? {
        if case .int(let v) = self { return v }
        if case .bool(let v) = self { return v ? 1 : 0 }
        return nil
    }

    var string: String? {
        if case .text(let v) = self { return v }
        return nil
    }

    var double: Double? {
        if case .real(let v) = self { return v }
        if case .int(let v) = self { return Double(v) }
        return nil
    }

    var bool: Bool? {
        if case .bool(let v) = self { return v }
        if case .int(let v) = self { return v != 0 }
        return nil
    }
}

// MARK: - Convenience initialisers for bindings

extension DatabaseValue: ExpressibleByNilLiteral {
    init(nilLiteral: ()) { self = .null }
}
extension DatabaseValue: ExpressibleByIntegerLiteral {
    init(integerLiteral value: Int64) { self = .int(value) }
}
extension DatabaseValue: ExpressibleByStringLiteral {
    init(stringLiteral value: String) { self = .text(value) }
}
extension DatabaseValue: ExpressibleByBooleanLiteral {
    init(booleanLiteral value: Bool) { self = .bool(value) }
}
extension DatabaseValue: ExpressibleByFloatLiteral {
    init(floatLiteral value: Double) { self = .real(value) }
}

// MARK: - Convenience conversions

extension Date {
    var unixTimestamp: Int64 { Int64(timeIntervalSince1970) }
    init(unix: Int64) { self.init(timeIntervalSince1970: TimeInterval(unix)) }
}

extension Optional where Wrapped == String {
    var dbValue: DatabaseValue {
        if let v = self { return .text(v) }
        return .null
    }
}
