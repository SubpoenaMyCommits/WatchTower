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

    @Published var commits:      [AppCommit]   = []

    @Published var isFetchingReleases = false
    @Published var fetchError: String?
    @Published var lastSyncDate: Date? = UserDefaults.standard.object(forKey: "watchtower.lastSync") as? Date
    @Published var hasGitLabToken = false

    // MARK: - Preferences (persisted)
    @Published var autoRefreshEnabled: Bool = UserDefaults.standard.object(forKey: "watchtower.autoRefresh") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(autoRefreshEnabled, forKey: "watchtower.autoRefresh")
            startAutoRefresh()
        }
    }
    @Published var autoRefreshMinutes: Int = UserDefaults.standard.object(forKey: "watchtower.autoRefreshMinutes") as? Int ?? 30 {
        didSet {
            UserDefaults.standard.set(autoRefreshMinutes, forKey: "watchtower.autoRefreshMinutes")
            startAutoRefresh()
        }
    }
    @Published var notificationsEnabled: Bool = UserDefaults.standard.object(forKey: "watchtower.notifications") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(notificationsEnabled, forKey: "watchtower.notifications")
            if notificationsEnabled { ReleaseNotifier.requestPermission() }
        }
    }

    private let db = Database.shared
    private var didStart = false
    private var refreshTask: Task<Void, Never>?
    private var activeFetches = 0 {
        didSet { isFetchingReleases = activeFetches > 0 }
    }

    // MARK: - Launch

    func start() {
        guard !didStart else { return }
        didStart = true
        loadAll()
        hasGitLabToken = KeychainService.loadGitLabToken() != nil
        if notificationsEnabled { ReleaseNotifier.requestPermission() }
        startAutoRefresh()
    }

    // MARK: - Load

    func loadAll() {
        records      = loadRecords()
        repositories = loadRepositories()
        releases     = loadReleases()
        commits      = loadCommits()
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

        let previous = records.first { $0.id == r.id }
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
        if let previous {
            if previous.status != r.status {
                auditInsert(recordID: r.id, action: .statusChanged, old: previous.status.label, new: r.status.label)
            }
            if previous.isVerified != r.isVerified {
                auditInsert(recordID: r.id, action: r.isVerified ? .verifiedSet : .verifiedCleared, old: nil, new: r.title)
            }
        }
        loadAll()
    }

    func deleteRecord(_ record: Record) {
        db.exec("DELETE FROM records WHERE id = ?", bindings: [.int(record.id)])
        auditInsert(recordID: record.id, action: .deleted, old: record.title, new: nil)
        loadAll()
    }

    // MARK: - Repositories

    func loadRepositories() -> [Repository] {
        db.query(
            "SELECT * FROM repositories WHERE workspace = ? ORDER BY owner, repo",
            bindings: [.text(workspace.rawValue)]
        ).compactMap(mapRepository)
    }

    // Every repository in both workspaces, for background refreshes.
    private func loadEveryRepository() -> [Repository] {
        db.query("SELECT * FROM repositories ORDER BY owner, repo").compactMap(mapRepository)
    }

    @discardableResult
    func addRepository(host: RepositoryHost, owner: String, repo: String, description: String) throws -> Repository {
        let slashes = CharacterSet(charactersIn: "/").union(.whitespacesAndNewlines)
        let owner = owner.trimmingCharacters(in: slashes)
        let repo  = repo.trimmingCharacters(in: slashes)
        guard !owner.isEmpty, !repo.isEmpty else { throw RepositoryError.emptyName }

        // Duplicate check
        let existing = db.query(
            "SELECT id FROM repositories WHERE host = ? AND owner = ? AND repo = ?",
            bindings: [.text(host.rawValue), .text(owner), .text(repo)]
        )
        guard existing.isEmpty else { throw RepositoryError.duplicate("\(owner)/\(repo)") }

        let now = Date()
        let id = db.insert(
            "INSERT INTO repositories (host, owner, repo, workspace, description, added_at) VALUES (?,?,?,?,?,?)",
            bindings: [
                .text(host.rawValue), .text(owner), .text(repo),
                .text(workspace.rawValue), .text(description), .int(now.unixTimestamp)
            ]
        )
        auditInsert(recordID: nil, action: .repositoryAdded, old: nil, new: "\(owner)/\(repo)")
        loadAll()

        let added = Repository(
            id: id, host: host, owner: owner, repo: repo, workspace: workspace,
            description: description, addedAt: now, lastFetchedAt: nil
        )
        fetchReleasesForRepository(added)
        return added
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
            ORDER BY r.published_at DESC, r.id DESC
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

    // MARK: - Commits

    func loadCommits() -> [AppCommit] {
        let rows = db.query("""
            SELECT c.*, rep.owner, rep.repo
            FROM commits c
            JOIN repositories rep ON rep.id = c.repo_id
            WHERE rep.workspace = ?
            ORDER BY c.committed_at DESC, c.id DESC
            LIMIT 500
            """,
            bindings: [.text(workspace.rawValue)]
        )
        return rows.compactMap { row -> AppCommit? in
            guard let id     = row["id"]?.int64,
                  let repoID = row["repo_id"]?.int64,
                  let sha    = row["sha"]?.string else { return nil }
            var commit = AppCommit(
                id: id, repoID: repoID, sha: sha,
                message:     row["message"]?.string      ?? "",
                author:      row["author"]?.string       ?? "",
                committedAt: row["committed_at"]?.string ?? "",
                htmlURL:     row["html_url"]?.string     ?? ""
            )
            commit.repoFullName = "\(row["owner"]?.string ?? "")/\(row["repo"]?.string ?? "")"
            return commit
        }
    }

    // MARK: - Refresh from GitHub and GitLab

    func fetchReleasesForRepository(_ repository: Repository) {
        Task { await refresh([repository], silent: false) }
    }

    func refreshAll() {
        Task { await refresh(loadEveryRepository(), silent: false) }
    }

    // A silent refresh is the background one: it reports new releases but not errors.
    private func refresh(_ repos: [Repository], silent: Bool) async {
        guard !repos.isEmpty else { return }
        activeFetches += 1
        if !silent { fetchError = nil }

        let token = KeychainService.loadGitLabToken()
        var errors: [String] = []
        var notices: [NewReleaseNotice] = []

        for repo in repos {
            do {
                let fetched = try await RepositoryService.fetchReleases(for: repo, gitLabToken: token)
                let newTags = storeReleases(fetched, for: repo)
                notices += newTags.map { NewReleaseNotice(repo: repo.fullName, tag: $0) }
            } catch {
                errors.append(error.localizedDescription)
                continue
            }
            do {
                let fetched = try await RepositoryService.fetchCommits(for: repo, gitLabToken: token)
                storeCommits(fetched, for: repo)
            } catch {
                // Release pages often live in projects with no code, so a missing history is not an error.
            }
            db.exec(
                "UPDATE repositories SET last_fetched_at = ? WHERE id = ?",
                bindings: [.int(Date().unixTimestamp), .int(repo.id)]
            )
        }

        for notice in notices {
            auditInsert(recordID: nil, action: .newRelease, old: nil, new: "\(notice.repo) \(notice.tag)")
        }
        if !silent {
            let label = repos.count == 1 ? repos[0].fullName : "\(repos.count) repositories"
            auditInsert(recordID: nil, action: .releaseFetched, old: nil, new: label)
            if !errors.isEmpty {
                fetchError = errors.prefix(3).joined(separator: "\n")
            }
        }
        if !notices.isEmpty && notificationsEnabled {
            ReleaseNotifier.notify(notices)
        }
        if errors.count < repos.count {
            lastSyncDate = Date()
            UserDefaults.standard.set(lastSyncDate, forKey: "watchtower.lastSync")
        }

        loadAll()
        activeFetches -= 1
    }

    // Returns the tags that were not known before. A first fetch only sets the baseline.
    private func storeReleases(_ fetched: [RemoteRelease], for repo: Repository) -> [String] {
        let known = Set(
            db.query("SELECT tag_name FROM releases WHERE repo_id = ?", bindings: [.int(repo.id)])
                .compactMap { $0["tag_name"]?.string }
        )
        let fetchedBefore = db.query(
            "SELECT last_fetched_at FROM repositories WHERE id = ?", bindings: [.int(repo.id)]
        ).first?["last_fetched_at"]?.int64 != nil

        let now = Date().unixTimestamp
        for rel in fetched {
            db.exec(
                """
                INSERT INTO releases
                  (repo_id, tag_name, name, body, published_at, html_url, is_prerelease, fetched_at)
                VALUES (?,?,?,?,?,?,?,?)
                ON CONFLICT(repo_id, tag_name) DO UPDATE SET
                  name = excluded.name, body = excluded.body, published_at = excluded.published_at,
                  html_url = excluded.html_url, is_prerelease = excluded.is_prerelease,
                  fetched_at = excluded.fetched_at
                """,
                bindings: [
                    .int(repo.id), .text(rel.tagName), .text(rel.name), .text(rel.body),
                    .text(rel.publishedAt), .text(rel.htmlURL), .bool(rel.isPrerelease), .int(now)
                ]
            )
        }
        guard fetchedBefore else { return [] }
        return fetched.map(\.tagName).filter { !known.contains($0) }
    }

    private func storeCommits(_ fetched: [RemoteCommit], for repo: Repository) {
        let now = Date().unixTimestamp
        for commit in fetched {
            db.exec(
                """
                INSERT INTO commits (repo_id, sha, message, author, committed_at, html_url, fetched_at)
                VALUES (?,?,?,?,?,?,?)
                ON CONFLICT(repo_id, sha) DO UPDATE SET fetched_at = excluded.fetched_at
                """,
                bindings: [
                    .int(repo.id), .text(commit.sha), .text(commit.message), .text(commit.author),
                    .text(commit.committedAt), .text(commit.htmlURL), .int(now)
                ]
            )
        }
        db.exec(
            """
            DELETE FROM commits WHERE repo_id = ? AND id NOT IN
              (SELECT id FROM commits WHERE repo_id = ? ORDER BY committed_at DESC, id DESC LIMIT 200)
            """,
            bindings: [.int(repo.id), .int(repo.id)]
        )
    }

    // MARK: - Automatic refresh

    private var isSyncStale: Bool {
        guard let last = lastSyncDate else { return true }
        return Date().timeIntervalSince(last) >= TimeInterval(autoRefreshMinutes * 60)
    }

    func startAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = nil
        guard didStart, autoRefreshEnabled else { return }

        let minutes = max(5, autoRefreshMinutes)
        refreshTask = Task { [weak self] in
            if let self, self.isSyncStale {
                await self.refresh(self.loadEveryRepository(), silent: true)
            }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(minutes) * 60 * 1_000_000_000)
                guard !Task.isCancelled, let self else { return }
                await self.refresh(self.loadEveryRepository(), silent: true)
            }
        }
    }

    // MARK: - GitLab token

    func setGitLabToken(_ token: String) -> Bool {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, KeychainService.saveGitLabToken(trimmed) else { return false }
        hasGitLabToken = true
        return true
    }

    func clearGitLabToken() {
        KeychainService.deleteGitLabToken()
        hasGitLabToken = false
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
            id: id,
            host: row["host"]?.string.flatMap(RepositoryHost.init(rawValue:)) ?? .github,
            owner: owner, repo: repo, workspace: ws,
            description: row["description"]?.string ?? "",
            addedAt: Date(unix: at),
            lastFetchedAt: row["last_fetched_at"]?.int64.map { Date(unix: $0) }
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
