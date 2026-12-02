import XCTest
@testable import WatchTower

final class WatchTowerTests: XCTestCase {

    var db: Database!

    override func setUpWithError() throws {
        db = Database.shared
    }

    func testDatabaseOpens() {
        XCTAssertTrue(FileManager.default.fileExists(atPath: db.databaseURL.path))
    }

    func testSchemaVersion() {
        XCTAssertGreaterThan(db.userVersion, 0)
    }

    func testInsertAndQueryRecord() {
        let now = Date().unixTimestamp
        let id = db.insert(
            """
            INSERT INTO records (module, workspace, title, body, status, priority,
              created_at, updated_at, is_verified)
            VALUES ('test_library', 'meshcore', 'Test Record', '', 'open', 0, ?, ?, 0)
            """,
            bindings: [.int(now), .int(now)]
        )
        XCTAssertGreaterThan(id, 0)

        let rows = db.query("SELECT * FROM records WHERE id = ?", bindings: [.int(id)])
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?["title"]?.string, "Test Record")

        db.exec("DELETE FROM records WHERE id = ?", bindings: [.int(id)])
    }

    func testProtocolGateInsert() {
        db.exec(
            "INSERT OR IGNORE INTO protocol_gates (protocol_name, gate_key, gate_state, notes, updated_at) VALUES (?,?,?,?,?)",
            bindings: [.text("meshcore"), .text("test_gate"), .text("pending"), .text(""), .int(Date().unixTimestamp)]
        )
        let rows = db.query(
            "SELECT * FROM protocol_gates WHERE gate_key = 'test_gate' AND protocol_name = 'meshcore'"
        )
        XCTAssertFalse(rows.isEmpty)
        db.exec("DELETE FROM protocol_gates WHERE gate_key = 'test_gate'")
    }

    func testAuditLogInsert() {
        let now = Date().unixTimestamp
        let id = db.insert(
            "INSERT INTO audit_log (record_id, action, actor, created_at) VALUES (NULL, 'created', 'test', ?)",
            bindings: [.int(now)]
        )
        XCTAssertGreaterThan(id, 0)
        db.exec("DELETE FROM audit_log WHERE id = ?", bindings: [.int(id)])
    }
}
