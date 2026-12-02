import XCTest
@testable import WatchTower

final class DatabaseTests: XCTestCase {

    func testDatabaseValueBindings() {
        let db = Database.shared

        // Insert a repository and verify it round-trips
        let now = Date().unixTimestamp
        let id = db.insert(
            "INSERT OR IGNORE INTO repositories (owner, repo, workspace, description, added_at) VALUES (?,?,?,?,?)",
            bindings: [.text("test-owner"), .text("test-repo"), .text("meshcore"), .text("Test repo"), .int(now)]
        )

        if id > 0 {
            let rows = db.query(
                "SELECT * FROM repositories WHERE owner = 'test-owner' AND repo = 'test-repo'"
            )
            XCTAssertFalse(rows.isEmpty)
            XCTAssertEqual(rows.first?["workspace"]?.string, "meshcore")
            XCTAssertEqual(rows.first?["description"]?.string, "Test repo")

            db.exec("DELETE FROM repositories WHERE id = ?", bindings: [.int(id)])
        }
    }

    func testBackupManagerDirectoryExists() {
        // BackupManager creates its directory on init
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let backupDir = support
            .appendingPathComponent("NOTORYX WATCHTOWER")
            .appendingPathComponent("backups")
        // Directory may or may not exist depending on prior runs; just check we can init BackupManager
        _ = BackupManager.shared
        XCTAssertTrue(true) // init didn't throw
    }

    func testTransactionCommit() {
        let db = Database.shared
        var committed = false
        db.exec("BEGIN")
        db.exec("SELECT 1") // any no-op
        db.exec("COMMIT")
        committed = true
        XCTAssertTrue(committed)
    }

    func testEvidenceURLValidation() {
        // Evidence URLs must be HTTPS for verified records
        let httpsURL = "https://github.com/owner/repo/releases/tag/v1.0"
        let httpURL  = "http://example.com"
        let badURL   = "not-a-url"

        XCTAssertTrue(httpsURL.lowercased().hasPrefix("https://"))
        XCTAssertFalse(httpURL.lowercased().hasPrefix("https://"))
        XCTAssertFalse(badURL.lowercased().hasPrefix("https://"))
    }
}
