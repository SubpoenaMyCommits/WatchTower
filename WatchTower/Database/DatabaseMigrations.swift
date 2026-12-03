import Foundation

enum DatabaseMigrations {

    static func migrate(db: Database) {
        setAsideLegacyRecords(db: db)

        let migrations: [(version: Int, sql: String)] = [
            (1, v1Schema),
            (2, v1Schema + v2Schema),
        ]

        for m in migrations where m.version > db.userVersion {
            // Table rebuilds need foreign keys off, and the pragma is ignored inside a transaction.
            db.exec("PRAGMA foreign_keys=OFF")
            let ok = db.execScript("BEGIN;\n\(m.sql)\nCOMMIT;")
            if !ok { db.exec("ROLLBACK") }
            db.exec("PRAGMA foreign_keys=ON")
            guard ok else {
                print("[DB] Migration to schema v\(m.version) failed")
                return
            }
            db.userVersion = m.version
            print("[DB] Migrated to schema v\(m.version)")
        }
    }

    // The app before the rewrite used the same file with a different records table and the same
    // schema number. Keep that table under another name and build the schema from the start.
    private static func setAsideLegacyRecords(db: Database) {
        let columns = db.query("PRAGMA table_info(records)").compactMap { $0["name"]?.string }
        guard !columns.isEmpty, !columns.contains("workspace") else { return }
        if db.exec("ALTER TABLE records RENAME TO records_legacy") {
            db.userVersion = 0
            print("[DB] Set aside the records table from before the rewrite")
        }
    }

    // MARK: - v1

    private static let v1Schema = """
        CREATE TABLE IF NOT EXISTS records (
            id            INTEGER PRIMARY KEY AUTOINCREMENT,
            module        TEXT    NOT NULL,
            workspace     TEXT    NOT NULL,
            title         TEXT    NOT NULL,
            body          TEXT    NOT NULL DEFAULT '',
            status        TEXT    NOT NULL DEFAULT 'open',
            priority      INTEGER NOT NULL DEFAULT 0,
            created_at    INTEGER NOT NULL,
            updated_at    INTEGER NOT NULL,
            is_verified   INTEGER NOT NULL DEFAULT 0,
            evidence_url  TEXT,
            review_note   TEXT,
            version_tag   TEXT,
            protocol_name TEXT
        );

        CREATE TABLE IF NOT EXISTS evidence (
            id         INTEGER PRIMARY KEY AUTOINCREMENT,
            record_id  INTEGER NOT NULL REFERENCES records(id) ON DELETE CASCADE,
            url        TEXT    NOT NULL,
            label      TEXT    NOT NULL DEFAULT '',
            added_at   INTEGER NOT NULL
        );

        CREATE TABLE IF NOT EXISTS audit_log (
            id         INTEGER PRIMARY KEY AUTOINCREMENT,
            record_id  INTEGER,
            action     TEXT    NOT NULL,
            old_value  TEXT,
            new_value  TEXT,
            actor      TEXT    NOT NULL DEFAULT 'user',
            created_at INTEGER NOT NULL
        );

        CREATE TABLE IF NOT EXISTS repositories (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            owner       TEXT    NOT NULL,
            repo        TEXT    NOT NULL,
            workspace   TEXT    NOT NULL,
            description TEXT    NOT NULL DEFAULT '',
            added_at    INTEGER NOT NULL,
            UNIQUE(owner, repo)
        );

        CREATE TABLE IF NOT EXISTS releases (
            id            INTEGER PRIMARY KEY AUTOINCREMENT,
            repo_id       INTEGER NOT NULL REFERENCES repositories(id) ON DELETE CASCADE,
            tag_name      TEXT    NOT NULL,
            name          TEXT    NOT NULL DEFAULT '',
            body          TEXT    NOT NULL DEFAULT '',
            published_at  TEXT    NOT NULL DEFAULT '',
            html_url      TEXT    NOT NULL DEFAULT '',
            is_prerelease INTEGER NOT NULL DEFAULT 0,
            fetched_at    INTEGER NOT NULL,
            UNIQUE(repo_id, tag_name)
        );

        CREATE TABLE IF NOT EXISTS protocol_gates (
            id            INTEGER PRIMARY KEY AUTOINCREMENT,
            protocol_name TEXT    NOT NULL,
            gate_key      TEXT    NOT NULL,
            gate_state    TEXT    NOT NULL DEFAULT 'pending',
            notes         TEXT    NOT NULL DEFAULT '',
            updated_at    INTEGER NOT NULL,
            UNIQUE(protocol_name, gate_key)
        );

        CREATE TABLE IF NOT EXISTS backups (
            id             INTEGER PRIMARY KEY AUTOINCREMENT,
            path           TEXT    NOT NULL,
            created_at     INTEGER NOT NULL,
            size_bytes     INTEGER NOT NULL DEFAULT 0,
            is_verified    INTEGER NOT NULL DEFAULT 0,
            schema_version INTEGER NOT NULL,
            checksum       TEXT
        );

        CREATE INDEX IF NOT EXISTS idx_records_module    ON records(module);
        CREATE INDEX IF NOT EXISTS idx_records_workspace ON records(workspace);
        CREATE INDEX IF NOT EXISTS idx_records_status    ON records(status);
        CREATE INDEX IF NOT EXISTS idx_audit_record      ON audit_log(record_id);
        CREATE INDEX IF NOT EXISTS idx_releases_repo     ON releases(repo_id);
        CREATE INDEX IF NOT EXISTS idx_gates_protocol    ON protocol_gates(protocol_name);
    """

    // MARK: - v2

    // Runs after a repeat of v1: version 0.5.0 created only the first v1 table, so v2 repairs
    // those installs, then adds the repository host, last fetch time and the commits table.
    private static let v2Schema = """
        CREATE TABLE repositories_new (
            id              INTEGER PRIMARY KEY AUTOINCREMENT,
            host            TEXT    NOT NULL DEFAULT 'github',
            owner           TEXT    NOT NULL,
            repo            TEXT    NOT NULL,
            workspace       TEXT    NOT NULL,
            description     TEXT    NOT NULL DEFAULT '',
            added_at        INTEGER NOT NULL,
            last_fetched_at INTEGER,
            UNIQUE(host, owner, repo)
        );

        INSERT INTO repositories_new (id, owner, repo, workspace, description, added_at)
            SELECT id, owner, repo, workspace, description, added_at FROM repositories;

        DROP TABLE repositories;
        ALTER TABLE repositories_new RENAME TO repositories;

        CREATE TABLE IF NOT EXISTS commits (
            id           INTEGER PRIMARY KEY AUTOINCREMENT,
            repo_id      INTEGER NOT NULL REFERENCES repositories(id) ON DELETE CASCADE,
            sha          TEXT    NOT NULL,
            message      TEXT    NOT NULL DEFAULT '',
            author       TEXT    NOT NULL DEFAULT '',
            committed_at TEXT    NOT NULL DEFAULT '',
            html_url     TEXT    NOT NULL DEFAULT '',
            fetched_at   INTEGER NOT NULL,
            UNIQUE(repo_id, sha)
        );

        CREATE INDEX IF NOT EXISTS idx_commits_repo ON commits(repo_id);
    """
}
