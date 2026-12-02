import Foundation
import Combine

@MainActor
final class AppState: ObservableObject {

    // MARK: - Workspace selection (persisted)
    @Published var workspace: Workspace = {
        let raw = UserDefaults.standard.string(forKey: "watchtower.workspace") ?? Workspace.meshcore.rawValue
        return Workspace(rawValue: raw) ?? .meshcore
    }() {
        didSet {
            UserDefaults.standard.set(workspace.rawValue, forKey: "watchtower.workspace")
            loadAll()
        }
    }

    // MARK: - Published state
    @Published var records:      [Record]       = []
    @Published var repositories: [Repository]  = []
    @Published var releases:     [AppRelease]  = []
    @Published var gates:        [ProtocolGate] = []
    @Published var auditLog:     [AuditEntry]  = []
    @Published var backups:      [Backup]      = []

    @Published var isFetchingReleases = false
    @Published var fetchError: String?

    private let db = Database.shared

    // MARK: - Load

    func loadAll() {
        records      = loadRecords()
        repositories = loadRepositories()
        releases     = loadReleases()
        gates        = loadGates()
        auditLog     = loadAuditLog()
        backups      = BackupManager.shared.allBackups()
    }

    // MARK: - Records CRUD

    func loadRecords() -> [Record] {
        db.query(
            "SELECT * FROM records WHERE workspace = ? ORDER BY priority DESC, updated_at DESC",
            bindings: [.text(workspace.rawValue)]
        ).compactMap(mapRecord)
    }

    func createRecord(_ r: Record) throws -> Record {
        let now = Date()
        let id = db.insert(
            """
            INSERT INTO records
              (module, workspace, title, body, status, priority, created_at, updated_at,
               is_verified, evidence_url, review_note, version_tag, protocol_name)
            VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)
            """,
            bindings: [
                .text(r.module.rawValue), .text(workspace.rawValue),
                .text(r.title), .text(r.body), .text(r.status.rawValue), .int(Int64(r.priority)),
                .int(now.unixTimestamp), .int(now.unixTimestamp),
                .bool(r.isVerified), r.evidenceURL.dbValue, r.reviewNote.dbValue,
                r.versionTag.dbValue, r.protocolName.dbValue
            ]
        )
        auditInsert(recordID: id, action: .created, old: nil, new: r.title)
        loadAll()
        return Record(
            id: id, module: r.module, workspace: workspace,
            title: r.title, body: r.body, status: r.status, priority: r.priority,
            createdAt: now, updatedAt: now, isVerified: r.isVerified,
            evidenceURL: r.evidenceURL, reviewNote: r.reviewNote,
            versionTag: r.versionTag, protocolName: r.protocolName
        )
    }

    func updateRecord(_ r: Record) throws {
        // Verified records require HTTPS evidence URL
        if r.isVerified {
            guard let url = r.evidenceURL,
                  url.lowercased().hasPrefix("https://") else {
                throw RecordError.verifiedRequiresHTTPSEvidence
            }
        }

        let now = Date()
        db.exec(
            """
            UPDATE records SET
              title=?, body=?, status=?, priority=?, updated_at=?,
              is_verified=?, evidence_url=?, review_note=?, version_tag=?, protocol_name=?
            WHERE id=?
            """,
            bindings: [
                .text(r.title), .text(r.body), .text(r.status.rawValue), .int(Int64(r.priority)),
                .int(now.unixTimestamp), .bool(r.isVerified),
                r.evidenceURL.dbValue, r.reviewNote.dbValue,
                r.versionTag.dbValue, r.protocolName.dbValue,
                .int(r.id)
            ]
        )
        loadAll()
    }

    func deleteRecord(id: Int64) {
        db.exec("DELETE FROM records WHERE id = ?", bindings: [.int(id)])
        loadAll()
    }

    // MARK: - Repositories

    func loadRepositories() -> [Repository] {
        db.query(
            "SELECT * FROM repositories WHERE workspace = ? ORDER BY owner, repo",
            bindings: [.text(workspace.rawValue)]
        ).compactMap(mapRepository)
    }

    func addRepository(owner: String, repo: String, description: String) throws {
        let owner = owner.trimmingCharacters(in: .whitespaces)
        let repo  = repo.trimmingCharacters(in: .whitespaces)
        guard !owner.isEmpty, !repo.isEmpty else { throw RepositoryError.emptyName }

        // Duplicate check
        let existing = db.query(
            "SELECT id FROM repositories WHERE owner = ? AND repo = ?",
            bindings: [.text(owner), .text(repo)]
        )
        guard existing.isEmpty else { throw RepositoryError.duplicate("\(owner)/\(repo)") }

        db.insert(
            "INSERT INTO repositories (owner, repo, workspace, description, added_at) VALUES (?,?,?,?,?)",
            bindings: [.text(owner), .text(repo), .text(workspace.rawValue), .text(description), .int(Date().unixTimestamp)]
        )
        auditInsert(recordID: nil, action: .repositoryAdded, old: nil, new: "\(owner)/\(repo)")
        loadAll()
    }

    func removeRepository(_ repo: Repository) {
        db.exec("DELETE FROM repositories WHERE id = ?", bindings: [.int(repo.id)])
        auditInsert(recordID: nil, action: .repositoryRemoved, old: repo.fullName, new: nil)
        loadAll()
    }

    // MARK: - Releases

    func loadReleases() -> [AppRelease] {
        let rows = db.query("""
            SELECT r.*, rep.owner, rep.repo
            FROM releases r
            JOIN repositories rep ON rep.id = r.repo_id
            WHERE rep.workspace = ?
            ORDER BY r.fetched_at DESC, r.published_at DESC
            """,
            bindings: [.text(workspace.rawValue)]
        )
        return rows.compactMap { row -> AppRelease? in
            guard let id     = row["id"]?.int64,
                  let repoID = row["repo_id"]?.int64,
                  let tag    = row["tag_name"]?.string,
                  let ft     = row["fetched_at"]?.int64 else { return nil }
            var rel = AppRelease(
                id: id, repoID: repoID,
                tagName: tag,
                name:         row["name"]?.string        ?? "",
                body:         row["body"]?.string        ?? "",
                publishedAt:  row["published_at"]?.string ?? "",
                htmlURL:      row["html_url"]?.string    ?? "",
                isPrerelease: (row["is_prerelease"]?.int64 ?? 0) != 0,
                fetchedAt:    Date(unix: ft)
            )
            rel.repoFullName = "\(row["owner"]?.string ?? "")/\(row["repo"]?.string ?? "")"
            return rel
        }
    }

    func fetchReleasesForRepository(_ repository: Repository) {
        Task {
            await MainActor.run { isFetchingReleases = true; fetchError = nil }
            do {
                let fetched = try await GitHubService.shared.fetchReleases(
                    owner: repository.owner,
                    repo: repository.repo
                )
                let now = Date().unixTimestamp
                for rel in fetched {
                    db.exec(
                        """
                        INSERT OR REPLACE INTO releases
                          (repo_id, tag_name, name, body, published_at, html_url, is_prerelease, fetched_at)
                        VALUES (?,?,?,?,?,?,?,?)
                        """,
                        bindings: [
                            .int(repository.id),
                            .text(rel.tagName),
                            .text(rel.name ?? ""),
                            .text(rel.body ?? ""),
                            .text(rel.publishedAt ?? ""),
                            .text(rel.htmlUrl),
                            .bool(rel.prerelease),
                            .int(now)
                        ]
                    )
                }
                auditInsert(recordID: nil, action: .releaseFetched, old: nil, new: "\(repository.fullName): \(fetched.count) releases")
                await MainActor.run { loadAll(); isFetchingReleases = false }
            } catch {
                await MainActor.run {
                    fetchError = error.localizedDescription
                    isFetchingReleases = false
                }
            }
        }
    }

    // MARK: - Protocol gates

    func loadGates() -> [ProtocolGate] {
        ensureDefaultGates()
        return db.query(
            "SELECT * FROM protocol_gates WHERE protocol_name = ? ORDER BY gate_key",
            bindings: [.text(workspace.rawValue)]
        ).compactMap(mapGate)
    }

    private func ensureDefaultGates() {
        for (proto, key) in ProtocolGate.defaultGates where proto == workspace.rawValue {
            db.exec(
                "INSERT OR IGNORE INTO protocol_gates (protocol_name, gate_key, gate_state, notes, updated_at) VALUES (?,?,?,?,?)",
                bindings: [.text(proto), .text(key), .text(GateState.pending.rawValue), .text(""), .int(Date().unixTimestamp)]
            )
        }
    }

    func updateGate(_ gate: ProtocolGate) {
        db.exec(
            "UPDATE protocol_gates SET gate_state = ?, notes = ?, updated_at = ? WHERE id = ?",
            bindings: [.text(gate.gateState.rawValue), .text(gate.notes), .int(Date().unixTimestamp), .int(gate.id)]
        )
        auditInsert(recordID: nil, action: .gateUpdated, old: nil, new: "\(gate.gateKey) → \(gate.gateState.rawValue)")
        loadAll()
    }

    // MARK: - Audit log

    func loadAuditLog() -> [AuditEntry] {
        db.query("SELECT * FROM audit_log ORDER BY created_at DESC LIMIT 1000")
            .compactMap(mapAuditEntry)
    }

    // MARK: - Private audit helper

    private func auditInsert(recordID: Int64?, action: AuditAction, old: String?, new: String?) {
        db.exec(
            "INSERT INTO audit_log (record_id, action, old_value, new_value, actor, created_at) VALUES (?,?,?,?,?,?)",
            bindings: [
                recordID.map { DatabaseValue.int($0) } ?? .null,
                .text(action.rawValue),
                old.dbValue, new.dbValue,
                .text("user"),
                .int(Date().unixTimestamp)
            ]
        )
    }

    // MARK: - Mappers

    private func mapRecord(_ row: [String: DatabaseValue]) -> Record? {
        guard let id  = row["id"]?.int64,
              let mod = row["module"]?.string.flatMap(Module.init(rawValue:)),
              let ws  = row["workspace"]?.string.flatMap(Workspace.init(rawValue:)),
              let title = row["title"]?.string,
              let body  = row["body"]?.string,
              let stat  = row["status"]?.string.flatMap(RecordStatus.init(rawValue:)),
              let pri   = row["priority"]?.int64,
              let cAt   = row["created_at"]?.int64,
              let uAt   = row["updated_at"]?.int64 else { return nil }
        return Record(
            id: id, module: mod, workspace: ws, title: title, body: body,
            status: stat, priority: Int(pri),
            createdAt: Date(unix: cAt), updatedAt: Date(unix: uAt),
            isVerified: (row["is_verified"]?.int64 ?? 0) != 0,
            evidenceURL:  row["evidence_url"]?.string,
            reviewNote:   row["review_note"]?.string,
            versionTag:   row["version_tag"]?.string,
            protocolName: row["protocol_name"]?.string
        )
    }

    private func mapRepository(_ row: [String: DatabaseValue]) -> Repository? {
        guard let id    = row["id"]?.int64,
              let owner = row["owner"]?.string,
              let repo  = row["repo"]?.string,
              let ws    = row["workspace"]?.string.flatMap(Workspace.init(rawValue:)),
              let at    = row["added_at"]?.int64 else { return nil }
        return Repository(
            id: id, owner: owner, repo: repo, workspace: ws,
            description: row["description"]?.string ?? "",
            addedAt: Date(unix: at)
        )
    }

    private func mapGate(_ row: [String: DatabaseValue]) -> ProtocolGate? {
        guard let id    = row["id"]?.int64,
              let proto = row["protocol_name"]?.string,
              let key   = row["gate_key"]?.string,
              let state = row["gate_state"]?.string.flatMap(GateState.init(rawValue:)),
              let uAt   = row["updated_at"]?.int64 else { return nil }
        return ProtocolGate(
            id: id, protocolName: proto, gateKey: key, gateState: state,
            notes: row["notes"]?.string ?? "",
            updatedAt: Date(unix: uAt)
        )
    }

    private func mapAuditEntry(_ row: [String: DatabaseValue]) -> AuditEntry? {
        guard let id  = row["id"]?.int64,
              let act = row["action"]?.string.flatMap({ AuditAction(rawValue: $0) }),
              let cAt = row["created_at"]?.int64 else { return nil }
        return AuditEntry(
            id: id,
            recordID:  row["record_id"]?.int64,
            action:    act,
            oldValue:  row["old_value"]?.string,
            newValue:  row["new_value"]?.string,
            actor:     row["actor"]?.string ?? "user",
            createdAt: Date(unix: cAt)
        )
    }
}

// MARK: - Errors

enum RecordError: LocalizedError {
    case verifiedRequiresHTTPSEvidence

    var errorDescription: String? {
        switch self {
        case .verifiedRequiresHTTPSEvidence:
            return "Verified records require an HTTPS evidence URL."
        }
    }
}

enum RepositoryError: LocalizedError {
    case emptyName
    case duplicate(String)

    var errorDescription: String? {
        switch self {
        case .emptyName:         return "Owner and repository name are required."
        case .duplicate(let n):  return "\(n) is already registered."
        }
    }
}
